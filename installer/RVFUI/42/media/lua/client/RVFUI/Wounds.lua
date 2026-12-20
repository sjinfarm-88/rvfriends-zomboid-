require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
if UI.Wounds then return end

local Wounds = {}
UI.Wounds = Wounds
local sz = Float.sizer(function() return Wounds.settings end)

local READ_MS = 300
local FILE = "RVFUI_wounds.txt"
local BODY_W, BODY_H = 123, 302
local BODY_SCALE = 0.7
local PAD = 8
local LIST_W = 230
local PART_FILES = {
    [0] = "left-hand", "right-hand", "lower-left-arm", "lower-right-arm", "upper-left-arm", "upper-right-arm",
    "chest", "abdomen", "head", "neck", "groin", "left-thigh", "right-thigh", "left-calf", "right-calf",
    "left-foot", "right-foot",
}

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or 0
end

local function yes(f)
    local ok, v = pcall(f)
    return ok and v == true
end

function Wounds.doctorLevel(player)
    return num(function() return player:getPerkLevel(Perks.Doctor) end)
end

function Wounds.infectedShown(bp, doctor)
    if not yes(function() return bp:isInfectedWound() end) or yes(function() return bp:bandaged() end) then return false end
    return doctor > 8 or num(function() return bp:getWoundInfectionLevel() end) * 10 >= 2.5 - doctor
end

function Wounds.partWounds(bp, doctor)
    local out = {}
    local bandaged = yes(function() return bp:bandaged() end)
    local function add(text, weight, treated) out[#out + 1] = { text = text, weight = weight, care = not treated } end
    if yes(function() return bp:bleeding() end) then add("bleeding", 1.0, bandaged) end
    if yes(function() return bp:bitten() end) then add("bitten", 1.0, bandaged) end
    if Wounds.infectedShown(bp, doctor or 0) then add("infected", 0.9, false) end
    if yes(function() return bp:haveBullet() end) then add("bullet inside", 0.9, false) end
    if yes(function() return bp:haveGlass() end) then add("glass inside", 0.8, false) end
    if yes(function() return bp:deepWounded() end) then
        add("deep wound", 0.9, bandaged or yes(function() return bp:stitched() end))
    end
    local fracture = num(function() return bp:getFractureTime() end)
    if fracture > 0 then add("fracture", 0.8, num(function() return bp:getSplintFactor() end) > 0) end
    if num(function() return bp:getBurnTime() end) > 0 then add("burn", 0.6, bandaged) end
    if yes(function() return bp:isCut() end) then add("cut", 0.6, bandaged) end
    if yes(function() return bp:scratched() end) then add("scratch", 0.5, bandaged) end
    if bandaged and num(function() return bp:getBandageLife() end) <= 0 then add("change the bandage", 0.5, false) end
    return out
end

function Wounds.organs(player)
    local B = RVFBody
    if not B or not B.Client or not B.ORGANS then return {} end
    local ok, rec = pcall(B.Client.get, player)
    local out = {}
    if ok and rec and rec.organs then
        for organ in pairs(B.ORGANS) do
            local dmg = rec.organs[organ]
            if type(dmg) == "number" and dmg > 0 and not (rec.slots and rec.slots[organ]) then
                out[#out + 1] = { name = getText("UI_rvfbody_slot_" .. organ), text = string.format("bruised %d%%", math.floor(dmg + 0.5)),
                    weight = math.min(1, 0.4 + dmg / 100), care = true }
            end
        end
        if rec.concussion and rec.concussion > num(function() return getGameTime():getWorldAgeHours() end) then
            out[#out + 1] = { name = "Head", text = "concussion", weight = 0.7, care = true }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function Wounds.read(player)
    local parts, lines, care = {}, {}, false
    local list = player:getBodyDamage():getBodyParts()
    local doctor = Wounds.doctorLevel(player)
    for i = 0, list:size() - 1 do
        local bp = list:get(i)
        local wounds = Wounds.partWounds(bp, doctor)
        if #wounds > 0 then
            local worst, open = 0, false
            local texts = {}
            for _, w in ipairs(wounds) do
                if w.care then
                    open = true
                    worst = math.max(worst, w.weight)
                end
                texts[#texts + 1] = w.text
            end
            parts[i] = { worst = worst, open = open }
            care = care or open
            local okN, name = pcall(function() return BodyPartType.getDisplayName(bp:getType()) end)
            lines[#lines + 1] = { name = okN and name or ("part " .. i), text = table.concat(texts, ", "), open = open, worst = worst }
        end
    end
    for _, o in ipairs(Wounds.organs(player)) do
        lines[#lines + 1] = { name = o.name, text = o.text, open = true, worst = o.weight }
        care = true
    end
    table.sort(lines, function(a, b)
        if a.open ~= b.open then return a.open end
        return a.worst > b.worst
    end)
    return { parts = parts, lines = lines, care = care }
end

function Wounds.defaults()
    local s = Float.lookDefaults({ x = -1, y = -1, always = false, figure = true }, false)
    s.opacity = 85
    return s
end
Wounds.settings = Wounds.defaults()

function Wounds.save()
    local s = Wounds.settings
    Float.writeLines(FILE, Float.encodeLook(s, { "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "always=" .. (s.always and "1" or "0"),
        "locked=" .. (s.locked and "1" or "0"), "figure=" .. (s.figure and "1" or "0") }))
end

function Wounds.load()
    local kv = Float.pairsOf(Float.readLines(FILE))
    local s = Wounds.defaults()
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    s.always = kv.always == "1"
    s.locked = kv.locked == "1"
    if kv.figure then s.figure = kv.figure == "1" end
    Wounds.settings = Float.decodeLook(kv, s)
end

local Panel = ISUIElement:derive("RVFUIWounds")
Wounds.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, sz(LIST_W) + PAD * 2, sz(BODY_H * BODY_SCALE) + PAD * 2)
    o.pn = pn
    o.data = { parts = {}, lines = {}, care = false }
    o.nextRead = 0
    o.fontH = Theme.fontHeight()
    return o
end

function Panel:textures(female)
    if self.tex and self.texFemale == female then return self.tex end
    local sex = female and "female" or "male"
    local t = {
        base = Theme.texture("media/ui/BodyParts/" .. sex .. "_base_white"),
        outline = Theme.texture("media/ui/BodyParts/bps_" .. sex .. "_outlines"),
        parts = {},
    }
    for i = 0, #PART_FILES do t.parts[i] = Theme.texture("media/ui/BodyParts/bps_" .. sex .. "_" .. PART_FILES[i]) end
    self.tex, self.texFemale = t, female
    return t
end

function Panel:bodySize()
    if not Wounds.settings.figure then return 0, 0 end
    return sz(BODY_W * BODY_SCALE), sz(BODY_H * BODY_SCALE)
end

function Panel:tick(now)
    Float.updateFade(self, Wounds.settings, now)
    self.fontH = Theme.fontHeight(self.rvfFont)
    if now < self.nextRead then return end
    self.nextRead = now + READ_MS
    local player = getSpecificPlayer(self.pn)
    if player and not player:isDead() then
        local ok, data = pcall(Wounds.read, player)
        self.data = ok and data or { parts = {}, lines = {}, care = false }
        self.female = yes(function() return player:isFemale() end)
    else
        self.data = { parts = {}, lines = {}, care = false }
    end
    local signature = {}
    for _, line in ipairs(self.data.lines) do signature[#signature + 1] = line.name .. line.text end
    Float.noteContent(self, table.concat(signature, "|"), now)
    local bw, bh = self:bodySize()
    local listH = PAD * 2 + self.fontH * (#self.data.lines + 2)
    self:setWidth(bw + (bw > 0 and PAD or 0) + sz(LIST_W) + PAD * 2)
    self:setHeight(math.max(bh + PAD * 2, listH))
    if not self.moving then
        local s = Wounds.settings
        local x = s.x >= 0 and s.x or 20
        local y = s.y >= 0 and s.y or math.floor(getCore():getScreenHeight() - self.height - 140)
        x, y = Float.clampToScreen(self, x, y)
        self:setX(x)
        self:setY(y)
    end
    local wanted = self.data.care or (Wounds.settings.always and #self.data.lines > 0) or self.moving ~= nil
    local shown = wanted and not (UI.screenCovered and UI.screenCovered())
    if shown ~= self:getIsVisible() then self:setVisible(shown) end
end

function Panel:prerender()
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.9)
end

function Panel:partColour(p)
    if not p then return 0.32, 0.30, 0.28, 0.6 end
    if not p.open then return C.good.r, C.good.g, C.good.b, 0.8 end
    if p.worst >= 0.9 then return C.warn.r, C.warn.g, C.warn.b, 0.6 + 0.4 * math.abs(math.sin(getTimestampMs() / 250)) end
    return C.accent.r, C.accent.g, C.accent.b, 1
end

function Panel:render()
    local bx, by = PAD, PAD
    local bw, bh = self:bodySize()
    if bw > 0 then
        local t = self:textures(self.female)
        local scale = bh / BODY_H
        if t.base then self:drawTextureScaledUniform(t.base, bx, by, scale, 0.25, 1, 1, 1) end
        for i = 0, #PART_FILES do
            if t.parts[i] then
                local r, g, b, a = self:partColour(self.data.parts[i])
                self:drawTextureScaledUniform(t.parts[i], bx, by, scale, a, r, g, b)
            end
        end
        if t.outline then self:drawTextureScaledUniform(t.outline, bx, by, scale, 1, 1, 1, 1) end
    end
    local x = bx + (bw > 0 and bw + PAD or 0)
    local y = PAD
    Theme.text(self, "Wounds", x, y, C.text)
    Theme.textRight(self, "click: Health tab", self.width - PAD, y, C.faint)
    y = y + self.fontH + 4
    for _, line in ipairs(self.data.lines) do
        local c = not line.open and C.good or (line.worst >= 0.9 and C.warn or C.accent)
        Theme.text(self, Theme.fit(line.name, sz(96), self.rvfFont), x, y, C.dim)
        Theme.text(self, Theme.fit(line.text, sz(LIST_W) - sz(100), self.rvfFont), x + sz(100), y, c)
        y = y + self.fontH
    end
end

function Panel:canMove() return self:getIsVisible() end

Float.fadeable(Panel)

Float.movable(Panel, function(panel, x, y)
    if panel.clickStart and math.abs(x - panel.clickStart.x) + math.abs(y - panel.clickStart.y) < 3 then
        UI.openTab("health")
        return
    end
    Wounds.settings.x, Wounds.settings.y = x, y
    Wounds.save()
end, function() return Wounds.settings end)

local beginMove = Panel.onMouseDown
function Panel:onMouseDown(x, y)
    if Wounds.settings.locked then
        UI.openTab("health")
        return true
    end
    self.clickStart = { x = self:getX(), y = self:getY() }
    return beginMove(self, x, y)
end

function Panel:onRightMouseUp()
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if not menu then return true end
    menu:addOption(Float.toggleLabel(Wounds.settings.always, "Keep showing treated wounds"), nil, function()
        Wounds.settings.always = not Wounds.settings.always
        Wounds.save()
    end)
    menu:addOption(Float.toggleLabel(Wounds.settings.figure, "Show the body figure"), nil, function()
        Wounds.settings.figure = not Wounds.settings.figure
        Wounds.save()
    end)
    Float.lookMenu(menu, Wounds.settings, Wounds.save)
    Float.lockOption(menu, Wounds.settings, Wounds.save)
    menu:addOption("Reset position", nil, function()
        Wounds.settings.x, Wounds.settings.y = -1, -1
        Wounds.save()
    end)
    return true
end

function Wounds.ensure()
    if not getSpecificPlayer(0) then return end
    if UI.options.hudWounds and not Wounds.panel then
        Wounds.load()
        Wounds.panel = Panel:new(0)
        Wounds.panel:initialise()
        Wounds.panel:instantiate()
        Wounds.panel:addToUIManager()
        Wounds.panel:setVisible(false)
    elseif not UI.options.hudWounds and Wounds.panel then
        Wounds.panel:removeFromUIManager()
        Wounds.panel = nil
    end
end

function Wounds.onTick()
    if Wounds.panel then Wounds.panel:tick(getTimestampMs()) end
end

Events.OnTick.Add(Wounds.onTick)
table.insert(UI.onOptionsApplied, Wounds.ensure)

return Wounds
