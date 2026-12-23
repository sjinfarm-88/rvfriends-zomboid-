require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Settings"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
if UI.XPFeed then return end

local XP = {}
UI.XPFeed = XP
local sz = Float.sizer(function() return XP.settings end)

local POLL_MS = 250
local SHOW_MS = 6000
local DROP_MS = 2200
local LEVEL_MS = 4000
local STAGGER_MS = 200
local RISE = 46
local W = 280
local BADGE_W = 150
local PAD = 8
local FILE = "RVFUI_xp.txt"
local GENES = "rvf_genes"
local BOOST_RATE = { [1] = "+75%", [2] = "+100%", [3] = "+125%" }
local GLOW_MS = 3000
local RECENT = 3
local SKILL_ITEMS = {
    Cooking = "Base.Pan", Fitness = "Base.DumbBell", Strength = "Base.BarBell", Blunt = "Base.BaseballBat", Axe = "Base.Axe",
    Lightfoot = "Base.Shoes_TrainerTINT", Nimble = "Base.Shoes_TrainerTINT", Sprinting = "Base.Shoes_TrainerTINT",
    Woodwork = "Base.Hammer", Aiming = "Base.Pistol", Reloading = "Base.Bullets9mm", Farming = "Base.HandShovel",
    Fishing = "Base.FishingRod", Trapping = "Base.TrapCage", PlantScavenging = "Base.BerryBlack", Doctor = "Base.Bandage",
    Electricity = "Base.Screwdriver", Blacksmith = "Base.ClubHammer", MetalWelding = "Base.BlowTorch", Mechanics = "Base.Wrench",
    Spear = "Base.SpearShort", Maintenance = "Base.DuctTape", SmallBlade = "Base.KitchenKnife", LongBlade = "Base.Machete",
    SmallBlunt = "Base.Hammer", Tailoring = "Base.Needle", Tracking = "Base.Glasses", Husbandry = "Base.Rope",
    FlintKnapping = "Base.FlintKnife", Masonry = "Base.ClayBrick", Pottery = "Base.Clay", Carving = "Base.Saw",
    Butchering = "Base.MeatCleaver", Sneak = "Base.Hat_BalaclavaFull", Glassmaking = "Base.GlassBlowingPipe",
    Mining = "Base.PickAxe", Computing = "Base.Calculator",
}
-- For a skill whose thing has no picture of its own: The Only Cure+'s, Fletcher's and the game's
local SKILL_PICTURES = { Reloading = "Item_BerettaClip", Archery = "Item_FletcherArrow", Side_L = "Item_HookArm", Side_R = "Item_HookArm", ProstFamiliarity = "Item_BaseMed", [GENES] = "media/ui/RVFUI/rvf_genes.png" }
local CATEGORY_COLOURS = {
    Combat = { r = 0.86, g = 0.36, b = 0.30 }, Firearm = { r = 0.90, g = 0.66, b = 0.25 },
    Crafting = { r = 0.42, g = 0.62, b = 0.90 }, Survivalist = { r = 0.45, g = 0.78, b = 0.42 },
    PhysicalCategory = { r = 0.70, g = 0.55, b = 0.92 }, FarmingCategory = { r = 0.62, g = 0.80, b = 0.30 },
    Genetics = { r = 0.55, g = 0.85, b = 0.80 },
}

local function clamp(v) return math.max(0, math.min(1, v)) end

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or nil
end

local SETTINGS_VERSION = 2

function XP.defaults()
    return Float.lookDefaults({ x = -1, y = -1, autoHide = false, collapsed = false, off = {}, last = nil }, true)
end

XP.settings = XP.defaults()

function XP.encode(s)
    local off = {}
    for id in pairs(s.off) do off[#off + 1] = id end
    table.sort(off)
    return Float.encodeLook(s, {
        "v=" .. SETTINGS_VERSION, "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "autoHide=" .. (s.autoHide and "1" or "0"),
        "collapsed=" .. (s.collapsed and "1" or "0"), "off=" .. table.concat(off, ","),
        "locked=" .. (s.locked and "1" or "0"), "last=" .. (s.last or ""),
    })
end

function XP.decode(lines)
    local s = XP.defaults()
    local kv = Float.pairsOf(lines)
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    local version = tonumber(kv.v) or (kv.opacity and SETTINGS_VERSION or 1)
    if kv.autoHide and version >= SETTINGS_VERSION then s.autoHide = kv.autoHide == "1" end
    s.collapsed = kv.collapsed == "1"
    s.locked = kv.locked == "1"
    if kv.last and kv.last ~= "" then s.last = kv.last end
    for id in (kv.off or ""):gmatch("[^,]+") do s.off[id] = true end
    return Float.decodeLook(kv, s)
end

function XP.save() Float.writeLines(FILE, XP.encode(XP.settings)) end

function XP.load()
    local lines = Float.readLines(FILE)
    if lines then XP.settings = XP.decode(lines) end
end

function XP.skills()
    if XP.list then return XP.list end
    local list = {}
    local count = num(function() return Perks.getMaxIndex() end) or 0
    for i = 0, count - 1 do
        local ok, perk = pcall(function() return PerkFactory.getPerk(Perks.fromIndex(i)) end)
        local parent = ok and perk and perk:getParent()
        if parent and parent ~= Perks.None then
            list[#list + 1] = { id = tostring(perk:getType()), name = perk:getName(), category = parent:getName(),
                categoryId = tostring(parent), perk = perk }
        end
    end
    if #list > 0 then XP.list = list end
    return list
end

function XP.levelBase(perk, level)
    local base = 0
    for i = 1, math.min(level, 10) do
        base = base + (num(function() return perk["getXp" .. i](perk) end) or 0)
    end
    return base
end

function XP.progress(player, perk)
    local level = player:getPerkLevel(perk)
    if level >= 10 then return level, 1, 1, 1 end
    local total = num(function() return player:getXp():getXP(perk) end) or 0
    local base = XP.levelBase(perk, level)
    local need = num(function() return perk:getXpForLevel(level + 1) end) or 1
    local cur = math.max(0, total - base)
    return level, cur, need, clamp(cur / math.max(need, 1))
end

function XP.boosts(player, perk)
    local xp = player:getXp()
    local mult = num(function() return xp:getMultiplier(perk:getType()) end) or 0
    local boost = num(function() return xp:getPerkBoost(perk:getType()) end) or 0
    return math.floor(mult * 100 + 0.5) / 100, BOOST_RATE[boost]
end

function XP.boostText(player, perk)
    local parts = {}
    local mult, rate = XP.boosts(player, perk)
    if mult > 0 then parts[#parts + 1] = string.format("XP x%g", mult) end
    if rate then parts[#parts + 1] = rate .. " from traits" end
    return table.concat(parts, "   ")
end

function XP.genes(player)
    local B = RVFBody
    if not B or not B.Client or not B.levelNeed or not B.heritages then return nil end
    local ok, rec = pcall(B.Client.get, player)
    local h = ok and rec and B.heritages[rec.heritage]
    if not h or not h.maxLevel or not rec.genes then return nil end
    local need = rec.genes.level >= h.maxLevel and 1 or B.levelNeed(rec.genes.level)
    return { level = rec.genes.level, xp = rec.genes.xp or 0, need = need, max = h.maxLevel }
end

function XP.poll(state, player)
    local events = {}
    for _, s in ipairs(XP.skills()) do
        local total = num(function() return player:getXp():getXP(s.perk) end)
        local level = num(function() return player:getPerkLevel(s.perk) end)
        if total then
            local prev, prevLevel = state.xp[s.id], state.level[s.id]
            state.xp[s.id], state.level[s.id] = total, level
            if prev and total > prev + 0.001 then
                events[#events + 1] = { id = s.id, name = s.name, amount = total - prev }
            end
            if prevLevel and level and level > prevLevel then
                events[#events + 1] = { id = s.id, name = s.name, levelUp = level }
            end
        end
    end
    local g = XP.genes(player)
    if g then
        local prev = state.genes
        state.genes = g
        if prev and g.level > prev.level then
            events[#events + 1] = { id = GENES, name = "Genetics", levelUp = g.level }
        elseif prev and g.xp > prev.xp + 0.001 then
            events[#events + 1] = { id = GENES, name = "Genetics", amount = g.xp - prev.xp }
        end
    end
    return events
end

function XP.groupDigits(n)
    local s = tostring(math.floor(n + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

local iconCache = {}
function XP.icon(id)
    if iconCache[id] ~= nil then return iconCache[id] or nil end
    local tex = false
    local fullType = SKILL_ITEMS[id]
    if fullType then
        local ok, t = pcall(function()
            local item = getScriptManager():FindItem(fullType)
            local icon = item and item:getIcon()
            local list = item and item:getIconsForTexture()
            if list and not list:isEmpty() then icon = list:get(0) end
            return icon and getTexture("Item_" .. icon)
        end)
        tex = ok and t or false
    end
    local name = not tex and SKILL_PICTURES[id]
    if name then tex = Theme.texture(name) or Theme.texture("media/textures/" .. name .. ".png") or false end
    iconCache[id] = tex
    return tex or nil
end

function XP.colour(categoryId)
    return CATEGORY_COLOURS[categoryId] or C.good
end

function XP.dropText(e)
    if e.levelUp then return e.name .. " level " .. e.levelUp .. "!" end
    local amount = e.amount >= 10 and string.format("%d", math.floor(e.amount + 0.5)) or string.format("%.1f", e.amount)
    return "+" .. amount .. " " .. e.name
end

local Panel = ISUIElement:derive("RVFUIXPFeed")
XP.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, sz(W), 60)
    o.pn = pn
    o.state = { xp = {}, level = {} }
    o.drops = {}
    o.nextPoll = 0
    o.lastGain = -SHOW_MS
    o.levelUpAt = -GLOW_MS
    o.recent = {}
    o.gain = {}
    o.current = XP.settings.last
    if o.current and XP.settings.off[o.current] then o.current = nil end
    o.fontH = Theme.fontHeight()
    return o
end

function Panel:add(events, now)
    local off = XP.settings.off
    local slot = now
    for _, last in ipairs(self.drops) do slot = math.max(slot, last.born + STAGGER_MS) end
    for _, e in ipairs(events) do
        if not off[e.id] then
            e.born = slot
            slot = slot + STAGGER_MS
            table.insert(self.drops, e)
            if e.levelUp then self.levelUpAt = now end
            if e.amount then self.gain[e.id] = { amount = e.amount, at = now } end
            if self.current and self.current ~= e.id then self:remember(self.current) end
            self.current = e.id
            self.lastGain = now
            if XP.settings.last ~= e.id then
                XP.settings.last = e.id
                XP.save()
            end
        end
    end
end

function Panel:remember(id)
    local kept = { id }
    for _, r in ipairs(self.recent) do
        if r ~= id and #kept < RECENT then kept[#kept + 1] = r end
    end
    self.recent = kept
end

function Panel:recentOthers()
    local out = {}
    for _, r in ipairs(self.recent) do
        if r ~= self.current and not XP.settings.off[r] and #out < RECENT - 1 then out[#out + 1] = r end
    end
    return out
end

function Panel:poll(now)
    local player = getSpecificPlayer(self.pn)
    if not player or player:isDead() then return end
    self:add(XP.poll(self.state, player), now)
    local kept = {}
    for _, d in ipairs(self.drops) do
        if now - d.born < (d.levelUp and LEVEL_MS or DROP_MS) then kept[#kept + 1] = d end
    end
    self.drops = kept
end

function XP.previewing() return UI.Settings.showing("xp") end

function Panel:shownId()
    if self.current or not XP.previewing() then return self.current end
    for _, sk in ipairs(XP.skills()) do
        if not XP.settings.off[sk.id] then return sk.id end
    end
end

function Panel:dropHidden()
    if self.current and XP.settings.off[self.current] then self.current = self:recentOthers()[1] end
end

function Panel:shown(now)
    if not self:shownId() or (UI.screenCovered and UI.screenCovered()) then return false end
    return XP.previewing() or not XP.settings.autoHide or now - self.lastGain < SHOW_MS or #self.drops > 0 or self.moving ~= nil
end

function Panel:canMove()
    return self:shown(getTimestampMs())
end

function Panel:bodyHeight()
    if XP.settings.collapsed then return self.fontH + 10 end
    local head = math.max(self.fontH, sz(22))
    return PAD * 2 + head + 4 + self.fontH + 4 + self.fontH + #self:recentOthers() * (self.fontH + 6)
end

function Panel:place()
    self:setWidth(XP.settings.collapsed and sz(BADGE_W) or sz(W))
    self:setHeight(self:bodyHeight())
    local s = XP.settings
    local x = s.x >= 0 and s.x or getCore():getScreenWidth() - sz(W) - 20
    local y = s.y >= 0 and s.y or math.floor(getCore():getScreenHeight() * 0.55)
    x, y = Float.clampToScreen(self, x, y)
    self:setX(x)
    self:setY(y)
end

function Panel:tick(now)
    Float.updateFade(self, XP.settings, now)
    Float.noteContent(self, self.lastGain, now)
    self.fontH = Theme.fontHeight(self.rvfFont)
    if now >= self.nextPoll then
        self.nextPoll = now + POLL_MS
        self:poll(now)
        if not self.moving then self:place() end
    end
    local shown = self:shown(now)
    if shown ~= self:getIsVisible() then self:setVisible(shown) end
end

function Panel:prerender()
    self.gearShown = self:isMouseOver() == true
    if not self:currentInfo() then return end
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.92)
end

function Panel:gear()
    if XP.settings.collapsed then
        local r = math.floor((self.height - 6) / 2)
        return { cx = self.width - 4 - r, cy = self.height / 2, r = r }
    end
    local head = math.max(self.fontH, sz(22))
    return { cx = self.width - PAD - head / 2, cy = PAD + head / 2, r = math.floor(head / 2) }
end

Float.fadeable(Panel)

function Panel:info(id)
    local player = getSpecificPlayer(self.pn)
    if not player or not id then return nil end
    if id == GENES then
        local g = XP.genes(player)
        if not g then return nil end
        return { id = id, name = "Genetics", level = g.level, max = g.max, cur = g.xp, need = g.need, fill = clamp(g.xp / g.need),
            extra = "", colour = XP.colour("Genetics") }
    end
    for _, s in ipairs(XP.skills()) do
        if s.id == id then
            local level, cur, need, fill = XP.progress(player, s.perk)
            return { id = id, name = s.name, level = level, max = 10, cur = cur, need = need, fill = fill,
                extra = XP.boostText(player, s.perk), colour = XP.colour(s.categoryId) }
        end
    end
end

function Panel:currentInfo()
    return self:info(self:shownId())
end

function Panel:drawDrops(now)
    for i, d in ipairs(self.drops) do
        local age = now - d.born
        if age >= 0 then
            local life = d.levelUp and LEVEL_MS or DROP_MS
            local t = age / life
            local y = -self.fontH - 4 - t * RISE - UI.floorMod(i - 1, 2) * 4
            local c = d.levelUp and C.accent or C.good
            local text = XP.dropText(d)
            self:drawText(text, self.width - PAD - Theme.textWidth(text, self.rvfFont), y, c.r, c.g, c.b, 1 - t * t, self.rvfFont)
        end
    end
end

function Panel:drawIcon(info, x, y, size)
    local tex = XP.icon(info.id)
    self:drawRect(x, y, size, size, 0.35, info.colour.r, info.colour.g, info.colour.b)
    if tex then
        self:drawTextureScaledAspect(tex, x + 2, y + 2, size - 4, size - 4, 1, 1, 1, 1)
    else
        local letter = info.name:sub(1, 1)
        Theme.text(self, letter, x + (size - Theme.textWidth(letter, self.rvfFont)) / 2, y + (size - self.fontH) / 2, C.text)
    end
end

function Panel:drawBar(info, x, y, w, h, now)
    local c = info.colour
    self:drawRect(x, y, w, h, 0.9, 0.13, 0.12, 0.11)
    local fw = math.floor(w * info.fill + 0.5)
    self:drawRect(x, y, fw, h, 0.9, c.r * 0.75, c.g * 0.75, c.b * 0.75)
    self:drawRect(x, y, fw, math.max(2, math.floor(h / 3)), 0.5, c.r, c.g, c.b)
    local g = self.gain[info.id]
    if g and now - g.at < SHOW_MS and info.need > 0 then
        local gw = math.min(fw, math.max(2, math.floor(w * g.amount / info.need + 0.5)))
        self:drawRect(x + fw - gw, y, gw, h, 0.8 * (1 - (now - g.at) / SHOW_MS), 1, 1, 1)
    end
    self:drawRectBorder(x, y, w, h, 0.6, c.r, c.g, c.b)
end

function Panel:render()
    local now = getTimestampMs()
    self:drawDrops(now)
    local info = self:currentInfo()
    if not info then return end
    local glow = now - self.levelUpAt < GLOW_MS
    if glow then
        local a = 0.5 + 0.5 * math.abs(math.sin(now / 160))
        self:drawRectBorder(-2, -2, self.width + 4, self.height + 4, a, C.accent.r, C.accent.g, C.accent.b)
        self:drawRectBorder(-1, -1, self.width + 2, self.height + 2, a, C.accent.r, C.accent.g, C.accent.b)
    end
    local gearW = self.gearShown and (self:gear().r * 2 + 6) or 0
    if XP.settings.collapsed then
        local size = self.fontH + 2
        self:drawIcon(info, 4, 4, size)
        Theme.text(self, Theme.fit(info.name .. "  " .. info.level, sz(BADGE_W) - size - 14 - gearW, self.rvfFont), size + 10, 5, C.text)
        self:drawGearIfShown()
        return
    end
    local head = math.max(self.fontH, sz(22))
    self:drawIcon(info, PAD, PAD, head)
    local tx = PAD + head + 6
    Theme.text(self, info.name, tx, PAD + (head - self.fontH) / 2, C.text)
    local lvl = info.level >= info.max and ("Level " .. info.max .. " (max)") or ("Level " .. info.level)
    Theme.textRight(self, lvl, self.width - PAD - gearW, PAD + (head - self.fontH) / 2, glow and C.accent or info.colour)
    local by = PAD + head + 4
    local bw = self.width - PAD * 2
    local bh = self.fontH + 4
    self:drawBar(info, PAD, by, bw, bh, now)
    local nums = info.level >= info.max and "max"
        or string.format("%s / %s  (%d%%)", XP.groupDigits(info.cur), XP.groupDigits(info.need), math.floor(info.fill * 100))
    Theme.text(self, nums, PAD + (bw - Theme.textWidth(nums, self.rvfFont)) / 2, by + 2, C.text)
    local y = by + bh + 2
    if info.extra ~= "" then Theme.textRight(self, info.extra, self.width - PAD, y, C.dim) end
    y = y + self.fontH + 4
    for _, id in ipairs(self:recentOthers()) do
        local r = self:info(id)
        if r then
            Theme.text(self, Theme.fit(r.name, bw * 0.45, self.rvfFont), PAD, y, C.dim)
            local rx, rw = PAD + math.floor(bw * 0.48), math.floor(bw * 0.38)
            self:drawBar(r, rx, y + math.floor(self.fontH / 2) - 2, rw, 5, now)
            Theme.textRight(self, tostring(r.level), self.width - PAD, y, r.colour)
            y = y + self.fontH + 6
        end
    end
    self:drawGearIfShown()
end

function Panel:drawGearIfShown()
    if not self.gearShown then return end
    local g = self:gear()
    Float.drawGear(self, g, Float.inGear(g, self:getMouseX(), self:getMouseY()))
end

function XP.changed(soon)
    if soon then Float.saveSoon(XP.save) else XP.save() end
    if XP.panel then
        XP.panel.nextPoll = 0
        XP.panel:dropHidden()
    end
end

function XP.change(apply, soon)
    apply(XP.settings)
    XP.changed(soon)
end

function XP.fillMenu(menu)
    local s = XP.settings
    menu:addOption("Settings...", nil, function() UI.Settings.open("xp") end)
    menu:addOption(s.collapsed and "Show the full bar" or "Shrink to a badge", nil,
        function() XP.change(function(t) t.collapsed = not t.collapsed end) end)
    menu:addOption(Float.toggleLabel(s.autoHide, "Hide when no XP comes in"), nil,
        function() XP.change(function(t) t.autoHide = not t.autoHide end) end)
    local info = XP.panel and XP.panel:currentInfo()
    if info and info.id ~= GENES then
        menu:addOption("Hide " .. info.name .. " from the feed", nil, function() XP.change(function(t) t.off[info.id] = true end) end)
    end
    Float.lockOption(menu, s, XP.changed)
    menu:addOption("Reset position", nil, function() XP.change(function(t) t.x, t.y = -1, -1 end) end)
end

function XP.skillSection()
    local list = XP.skills()
    if XP.sectionFor == list then return XP.section end
    local rows, byCategory = {}, {}
    for _, sk in ipairs(list) do
        local row = byCategory[sk.category]
        if not row then
            row = { kind = "chips", label = sk.category, choices = {},
                isOn = function(id) return not XP.settings.off[id] end,
                toggle = function(id) XP.change(function(t) t.off[id] = not t.off[id] or nil end, true) end }
            byCategory[sk.category] = row
            rows[#rows + 1] = row
        end
        row.choices[#row.choices + 1] = { sk.id, sk.name }
    end
    if rows[1] then rows[1].tip = "Lit skills show in the feed. Click one to switch it off or on." end
    XP.sectionFor, XP.section = list, { title = "Skills in the feed", rows = rows }
    return XP.section
end

local feedSection = { title = "Feed", rows = {
    { kind = "choice", label = "Show", tip = "The full bar shows the XP into the level, boosts and your last skills. The badge is the skill and its level.",
        choices = { { "bar", "Full bar" }, { "badge", "Badge" } },
        get = function() return XP.settings.collapsed and "badge" or "bar" end,
        set = function(v) XP.change(function(t) t.collapsed = v == "badge" end, true) end },
    { kind = "tick", label = "Hide when no XP comes in", tip = "It shows for 6 seconds after XP comes in, then hides.",
        get = function() return XP.settings.autoHide == true end,
        set = function(v) XP.change(function(t) t.autoHide = v end, true) end },
} }
local lookSection = { title = "Look", rows = Float.lookRows(function() return XP.settings end, function() XP.changed(true) end,
    "Fades to a third 8 seconds after the last XP. Pointing at it brings it back.") }

XP.PAGE = { id = "xp", title = "XP feed", order = 30, resetLabel = "Reset the XP feed",
    note = "The feed shows while this page is open.", why = "The RVF XP feed is off in Mod Options.",
    enabled = function() return XP.panel ~= nil end,
    reset = function()
        local last = XP.settings.last
        XP.settings = XP.defaults()
        XP.settings.last = last
        XP.changed()
    end,
    sections = function()
        local skills = XP.skillSection()
        if not XP.sections or XP.sections[3] ~= skills then XP.sections = { feedSection, lookSection, skills } end
        return XP.sections
    end }
UI.Settings.addPage(XP.PAGE)

Float.movable(Panel, function(_, x, y)
    XP.settings.x, XP.settings.y = x, y
    XP.save()
end, function() return XP.settings end)

local drag = Panel.onMouseDown
function Panel:onMouseDown(x, y)
    if self.gearShown and Float.inGear(self:gear(), x, y) then
        UI.Settings.open("xp")
        return true
    end
    return drag(self, x, y)
end

function Panel:onRightMouseUp()
    if not self:canMove() then return false end
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if menu then XP.fillMenu(menu) end
    return true
end

function XP.ensure()
    if not getSpecificPlayer(0) then return end
    if UI.options.hudXP and not XP.panel then
        XP.load()
        XP.panel = Panel:new(0)
        XP.panel:initialise()
        XP.panel:instantiate()
        XP.panel:addToUIManager()
    elseif not UI.options.hudXP and XP.panel then
        XP.panel:removeFromUIManager()
        XP.panel = nil
    end
end

function XP.onTick()
    if XP.panel then XP.panel:tick(getTimestampMs()) end
end

Events.OnTick.Add(XP.onTick)
table.insert(UI.onOptionsApplied, XP.ensure)

return XP
