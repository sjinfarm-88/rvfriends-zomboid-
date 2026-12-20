require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
if UI.XPFeed then return end

local XP = {}
UI.XPFeed = XP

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

local function clamp(v) return math.max(0, math.min(1, v)) end

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or nil
end

function XP.defaults()
    return { x = -1, y = -1, autoHide = true, collapsed = false, off = {} }
end

XP.settings = XP.defaults()

function XP.encode(s)
    local off = {}
    for id in pairs(s.off) do off[#off + 1] = id end
    table.sort(off)
    return {
        "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "autoHide=" .. (s.autoHide and "1" or "0"),
        "collapsed=" .. (s.collapsed and "1" or "0"), "off=" .. table.concat(off, ","),
    }
end

function XP.decode(lines)
    local s = XP.defaults()
    local kv = Float.pairsOf(lines)
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    if kv.autoHide then s.autoHide = kv.autoHide == "1" end
    s.collapsed = kv.collapsed == "1"
    for id in (kv.off or ""):gmatch("[^,]+") do s.off[id] = true end
    return s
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
            list[#list + 1] = { id = tostring(perk:getType()), name = perk:getName(), category = parent:getName(), perk = perk }
        end
    end
    if #list > 0 then XP.list = list end
    return list
end

function XP.progress(player, perk)
    local level = player:getPerkLevel(perk)
    if level >= 10 then return level, 1, 1, 1 end
    local total = num(function() return player:getXp():getXP(perk) end) or 0
    local base = level > 0 and (num(function() return perk:getTotalXpForLevel(level) end) or 0) or 0
    local need = num(function() return perk:getXpForLevel(level + 1) end) or 1
    local cur = math.max(0, total - base)
    return level, cur, need, clamp(cur / math.max(need, 1))
end

function XP.boostText(player, perk)
    local parts = {}
    local xp = player:getXp()
    local mult = num(function() return xp:getMultiplier(perk:getType()) end) or 0
    if mult > 0 then parts[#parts + 1] = string.format("book x%g", mult) end
    local boost = num(function() return xp:getPerkBoost(perk:getType()) end) or 0
    if BOOST_RATE[boost] then parts[#parts + 1] = BOOST_RATE[boost] .. " from traits" end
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

function XP.dropText(e)
    if e.levelUp then return e.name .. " level " .. e.levelUp .. "!" end
    local amount = e.amount >= 10 and string.format("%d", math.floor(e.amount + 0.5)) or string.format("%.1f", e.amount)
    return "+" .. amount .. " " .. e.name
end

local Panel = ISUIElement:derive("RVFUIXPFeed")
XP.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, W, 60)
    o.pn = pn
    o.state = { xp = {}, level = {} }
    o.drops = {}
    o.nextPoll = 0
    o.lastGain = -SHOW_MS
    o.fontH = Theme.fontHeight(UIFont.Small)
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
            self.current = e.id
            self.lastGain = now
        end
    end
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

function Panel:shown(now)
    if not self.current then return false end
    return not XP.settings.autoHide or now - self.lastGain < SHOW_MS or #self.drops > 0 or self.moving ~= nil
end

function Panel:canMove()
    return self:shown(getTimestampMs())
end

function Panel:bodyHeight()
    if XP.settings.collapsed then return self.fontH + 10 end
    return PAD * 2 + self.fontH * 2 + 14
end

function Panel:place()
    self:setWidth(XP.settings.collapsed and BADGE_W or W)
    self:setHeight(self:bodyHeight())
    local s = XP.settings
    local x = s.x >= 0 and s.x or getCore():getScreenWidth() - W - 20
    local y = s.y >= 0 and s.y or math.floor(getCore():getScreenHeight() * 0.55)
    x, y = Float.clampToScreen(self, x, y)
    self:setX(x)
    self:setY(y)
end

function Panel:tick(now)
    if now >= self.nextPoll then
        self.nextPoll = now + POLL_MS
        self:poll(now)
        if not self.moving then self:place() end
    end
    local shown = self:shown(now)
    if shown ~= self:getIsVisible() then self:setVisible(shown) end
end

function Panel:prerender()
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.92)
end

function Panel:currentInfo()
    local player = getSpecificPlayer(self.pn)
    if not player then return nil end
    if self.current == GENES then
        local g = XP.genes(player)
        if not g then return nil end
        return { name = "Genetics", level = g.level, cur = g.xp, need = g.need, fill = clamp(g.xp / g.need), extra = "" }
    end
    for _, s in ipairs(XP.skills()) do
        if s.id == self.current then
            local level, cur, need, fill = XP.progress(player, s.perk)
            return { name = s.name, level = level, cur = cur, need = need, fill = fill, extra = XP.boostText(player, s.perk) }
        end
    end
end

function Panel:drawDrops(now)
    for i, d in ipairs(self.drops) do
        local age = now - d.born
        if age >= 0 then
            local life = d.levelUp and LEVEL_MS or DROP_MS
            local t = age / life
            local y = -self.fontH - 4 - t * RISE - (i - 1) % 2 * 4
            local c = d.levelUp and C.accent or C.good
            local text = XP.dropText(d)
            self:drawText(text, self.width - PAD - Theme.textWidth(text), y, c.r, c.g, c.b, 1 - t * t, UIFont.Small)
        end
    end
end

function Panel:render()
    self:drawDrops(getTimestampMs())
    local info = self:currentInfo()
    if not info then return end
    if XP.settings.collapsed then
        Theme.text(self, Theme.fit(info.name .. "  " .. info.level, BADGE_W - 16), PAD, 5, C.text)
        return
    end
    Theme.text(self, info.name, PAD, PAD, C.text)
    Theme.textRight(self, info.level >= 10 and "Level 10 (max)" or ("Level " .. info.level), self.width - PAD, PAD, C.accent)
    local by = PAD + self.fontH + 4
    local bw = self.width - PAD * 2
    local bh = self.fontH + 2
    self:drawRect(PAD, by, bw, bh, 0.9, 0.17, 0.16, 0.14)
    self:drawRect(PAD, by, math.floor(bw * info.fill + 0.5), bh, 0.85, C.good.r * 0.7, C.good.g * 0.7, C.good.b * 0.7)
    local nums = info.level >= 10 and "max" or string.format("%d / %d", math.floor(info.cur), math.floor(info.need))
    Theme.text(self, nums, PAD + (bw - Theme.textWidth(nums)) / 2, by + 1, C.text)
    if info.extra ~= "" then Theme.textRight(self, info.extra, self.width - PAD, by + bh + 1, C.dim) end
end

function XP.change(apply)
    apply(XP.settings)
    XP.save()
    if XP.panel then XP.panel.nextPoll = 0 end
end

function XP.fillMenu(menu)
    local s = XP.settings
    menu:addOption(s.collapsed and "Show the full bar" or "Shrink to a badge", nil,
        function() XP.change(function(t) t.collapsed = not t.collapsed end) end)
    menu:addOption(Float.toggleLabel(s.autoHide, "Hide when no XP comes in"), nil,
        function() XP.change(function(t) t.autoHide = not t.autoHide end) end)
    local byCat, order = {}, {}
    for _, sk in ipairs(XP.skills()) do
        if not byCat[sk.category] then
            byCat[sk.category] = {}
            order[#order + 1] = sk.category
        end
        table.insert(byCat[sk.category], sk)
    end
    local skillsMenu = menu:getNew(menu)
    for _, cat in ipairs(order) do
        local catMenu = skillsMenu:getNew(skillsMenu)
        for _, sk in ipairs(byCat[cat]) do
            catMenu:addOption(Float.toggleLabel(not s.off[sk.id], sk.name), nil,
                function() XP.change(function(t) t.off[sk.id] = not t.off[sk.id] or nil end) end)
        end
        skillsMenu:addSubMenu(skillsMenu:addOption(cat), catMenu)
    end
    menu:addSubMenu(menu:addOption("Skills"), skillsMenu)
    menu:addOption("Reset position", nil, function() XP.change(function(t) t.x, t.y = -1, -1 end) end)
end

Float.movable(Panel, function(_, x, y)
    XP.settings.x, XP.settings.y = x, y
    XP.save()
end)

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
