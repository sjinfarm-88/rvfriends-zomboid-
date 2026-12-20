require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local function sz(v) return math.floor(v * Theme.scale() + 0.5) end
local Float = UI.Float
if UI.Wounds then return end

local Wounds = {}
UI.Wounds = Wounds

local READ_MS = 300
local FILE = "RVFUI_wounds.txt"
local BODY_W, BODY_H = 123, 302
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

function Wounds.partWounds(bp)
    local out = {}
    local bandaged = yes(function() return bp:bandaged() end)
    local function add(text, weight, treated) out[#out + 1] = { text = text, weight = weight, care = not treated } end
    if yes(function() return bp:bleeding() end) then add("bleeding", 1.0, bandaged) end
    if yes(function() return bp:bitten() end) then add("bitten", 1.0, bandaged) end
    if yes(function() return bp:isInfectedWound() end) then add("infected", 0.9, false) end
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
    for i = 0, list:size() - 1 do
        local bp = list:get(i)
        local wounds = Wounds.partWounds(bp)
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

function Wounds.defaults() return { x = -1, y = -1, always = false } end
Wounds.settings = Wounds.defaults()

function Wounds.save()
    local s = Wounds.settings
    Float.writeLines(FILE, { "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "always=" .. (s.always and "1" or "0"), "locked=" .. (s.locked and "1" or "0") })
end

function Wounds.load()
    local kv = Float.pairsOf(Float.readLines(FILE))
    local s = Wounds.defaults()
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    s.always = kv.always == "1"
    s.locked = kv.locked == "1"
    Wounds.settings = s
end

local Panel = ISUIElement:derive("RVFUIWounds")
Wounds.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, BODY_W + sz(LIST_W) + PAD * 3, BODY_H + PAD * 2)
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

function Panel:tick(now)
    self.fontH = Theme.fontHeight()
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
    local listH = PAD * 2 + self.fontH * (#self.data.lines + 2)
    self:setHeight(math.max(BODY_H + PAD * 2, listH))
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
    local t = self:textures(self.female)
    local bx, by = PAD, PAD
    if t.base then self:drawTexture(t.base, bx, by, 0.25, 1, 1, 1) end
    for i = 0, #PART_FILES do
        if t.parts[i] then
            local r, g, b, a = self:partColour(self.data.parts[i])
            self:drawTexture(t.parts[i], bx, by, a, r, g, b)
        end
    end
    if t.outline then self:drawTexture(t.outline, bx, by, 1, 1, 1, 1) end
    local x = bx + BODY_W + PAD
    local y = PAD
    Theme.text(self, "Wounds", x, y, C.text)
    Theme.textRight(self, "click: Body tab", self.width - PAD, y, C.faint)
    y = y + self.fontH + 4
    for _, line in ipairs(self.data.lines) do
        local c = not line.open and C.good or (line.worst >= 0.9 and C.warn or C.accent)
        Theme.text(self, Theme.fit(line.name, 96), x, y, C.dim)
        Theme.text(self, Theme.fit(line.text, sz(LIST_W) - 100), x + 100, y, c)
        y = y + self.fontH
    end
end

function Panel:canMove() return self:getIsVisible() end

Float.movable(Panel, function(panel, x, y)
    if panel.clickStart and math.abs(x - panel.clickStart.x) + math.abs(y - panel.clickStart.y) < 3 then
        UI.openTab("body")
        return
    end
    Wounds.settings.x, Wounds.settings.y = x, y
    Wounds.save()
end, function() return Wounds.settings end)

local beginMove = Panel.onMouseDown
function Panel:onMouseDown(x, y)
    if Wounds.settings.locked then
        UI.openTab("body")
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
