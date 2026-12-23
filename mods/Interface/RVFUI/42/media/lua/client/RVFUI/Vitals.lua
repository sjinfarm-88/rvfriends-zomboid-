require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Settings"
require "RVFUI/HUD"
require "RVFUI/Health"
require "RVFUI/ScreenLayout"

local UI = RVFUI
local Theme, Float, HUD, Health, Sheet, Mannequin = UI.Theme, UI.Float, UI.HUD, UI.Health, UI.Sheet, UI.Mannequin
if UI.Vitals then return end

local Vitals = { replaced = {} }
UI.Vitals = Vitals

local WHAT = "status block"
local FILE = "RVFUI_vitals.txt"
local MARGIN = 21
local BODY_H, BODY_W = 192, 96
local HEALTH_X, HEALTH_W = 102, 7
local RINGS_X, PITCH, ROW_H, PER_ROW = 122, 57, 72, 6
local RING, ICON, ARROW, ARROW_DISC = 49, 28, 9, 17
local RING_FOOT, ARROW_FOOT = 42, 8
local STEPS = 32
local GEAR_R = 11
local READ_MS, BODY_MS, LOOK_MS = 500, 1000, 500
local SAMPLE_MS, TREND_MS, STILL = 2000, 60000, 0.004
local CLICK = 4
local HELD = { red = 0.95, yellow = 0.85, green = 0.55 }
local ARROWS = { up = "media/ui/RVFUI/rvf_arrow_up.png", down = "media/ui/RVFUI/rvf_arrow_down.png" }
local RINGS = "media/ui/RVFUI/rvf_ring_%02d.png"
local ICONS = { BLEEDING = "media/ui/RVFUI/rvf_blood.png" }
local DARK = { r = 0.03, g = 0.035, b = 0.04 }
local SKIN = { r = 0.82, g = 0.84, b = 0.88 }
local C = { red = Sheet.RED, amber = Sheet.AMBER, good = Sheet.GREEN, text = Sheet.TEXT, dim = Sheet.DIM }

local STAT_OF = { THIRST = "THIRST", HUNGRY = "HUNGER", TIRED = "FATIGUE", ENDURANCE = "ENDURANCE", PAIN = "PAIN", PANIC = "PANIC", STRESS = "STRESS",
    UNHAPPY = "UNHAPPINESS", BORED = "BOREDOM", DRUNK = "INTOXICATION", WET = "WETNESS", UNCOMFORTABLE = "DISCOMFORT", ANGRY = "ANGER" }
local FALLS = { ENDURANCE = true }

function Vitals.defaults() return Float.lookDefaults({ on = true, x = -1, y = -1, mild = "show", locked = false }, false) end
Vitals.settings = Vitals.defaults()
local function settings() return Vitals.settings end

function Vitals.encode(s)
    return Float.encodeLook(s, { "on=" .. (s.on and "1" or "0"), "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "mild=" .. s.mild, "locked=" .. (s.locked and "1" or "0") })
end

function Vitals.decode(lines)
    local kv, s = Float.pairsOf(lines), Vitals.defaults()
    s.on, s.locked = kv.on ~= "0", kv.locked == "1"
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    for _, m in ipairs(HUD.MILD) do if kv.mild == m then s.mild = m end end
    return Float.decodeLook(kv, s)
end

local function save() Float.writeLines(FILE, Vitals.encode(Vitals.settings)) end

function Vitals.active() return Vitals.panel ~= nil and Vitals.settings.on and not UI.stopped[WHAT] end

local function px(n) return math.floor(Sheet.px(n) * Float.sizeScale(Vitals.settings) + 0.5) end

function Vitals.share(player, card)
    local id = STAT_OF[card.name]
    if not id then return card.level / 4 end
    local stat = CharacterStat[id]
    local low, top = stat:getMinimumValue(), stat:getMaximumValue()
    local v = (player:getStats():get(stat) - low) / (top - low)
    return FALLS[card.name] and 1 - v or v
end

local track = {}

-- "up" when it gets more, compared with up to a minute ago
function Vitals.trend(name, share, now)
    local list = track[name] or {}
    track[name] = list
    if not list[1] or now - list[#list].at >= SAMPLE_MS then list[#list + 1] = { at = now, v = share } end
    while #list > 2 and list[2].at <= now - TREND_MS do table.remove(list, 1) end
    local change = share - list[1].v
    if math.abs(change) < STILL then return nil end
    return change > 0 and "up" or "down"
end

local function worseFirst(a, b)
    if a.good ~= b.good then return b.good end
    if a.urgent ~= b.urgent then return a.urgent end
    if a.level ~= b.level then return a.level > b.level end
    return a.at < b.at
end

function Vitals.rows(player, now)
    local rows, seen = {}, {}
    local cards = HUD.readMoodles(player, 0, true)
    if #cards == 0 and UI.Settings.showing("vitals") then cards = HUD.sampleCards() end
    for i, card in ipairs(cards) do
        if card.name ~= "INJURED" and not (Vitals.settings.mild == "hide" and HUD.isMild(card)) then
            local key = card.name or card.title
            card.at, card.share = i, Vitals.share(player, card)
            card.trend = Vitals.trend(key, card.share, now)
            card.c = card.good and C.good or (card.urgent or card.level >= 3) and C.red or C.amber
            if card.name == "BLEEDING" then
                local left = Health.timeLeft(player:getBodyDamage():getHealth(), Health.perMinute("health"))
                card.note = left and string.gsub(Health.minutesText(left), "^about ", "") .. " left"
            end
            seen[key], rows[#rows + 1] = true, card
        end
    end
    for key in pairs(track) do if not seen[key] then track[key] = nil end end
    table.sort(rows, worseFirst)
    return rows
end

function Vitals.looks(player)
    local looks, doctor = {}, UI.Wounds.doctorLevel(player)
    local list = player:getBodyDamage():getBodyParts()
    for i = 0, list:size() - 1 do
        local wounds = UI.Wounds.partWounds(list:get(i), doctor)
        if #wounds > 0 then
            local triage, texts = Health.triage(wounds), {}
            for _, w in ipairs(wounds) do texts[#texts + 1] = w.text end
            looks[i] = { c = triage == "red" and C.red or triage == "yellow" and C.amber or C.good, a = HELD[triage], text = table.concat(texts, ", ") }
        end
    end
    return looks
end

local Panel = ISUIElement:derive("RVFUIVitals")
Vitals.Panel = Panel

function Panel:new()
    local o = ISUIElement.new(self, 0, 0, px(BODY_W), px(BODY_H))
    o.rows, o.looks, o.health, o.nextRead, o.nextBody = {}, {}, 100, 0, 0
    return o
end

function Panel:place()
    local rings = #self.rows
    local w = rings > 0 and px(RINGS_X + math.min(rings, PER_ROW) * PITCH) or px(HEALTH_X + HEALTH_W)
    local h = math.max(px(BODY_H), math.ceil(rings / PER_ROW) * px(ROW_H))
    self:setWidth(w)
    self:setHeight(h)
    local s = Vitals.settings
    local foot = s.y >= 0 and s.y or getCore():getScreenHeight() - Sheet.px(MARGIN)
    local x, y = Float.clampToScreen(self, s.x >= 0 and s.x or Sheet.px(MARGIN), foot - h)
    self:setX(x)
    self:setY(y)
end

function Panel:read(now)
    local player = getSpecificPlayer(0)
    self.dead = not player or player:isDead()
    if self.dead then return end
    self.female, self.health = player:isFemale(), player:getBodyDamage():getHealth()
    self.rows = Vitals.rows(player, now)
    if now >= self.nextBody then
        self.nextBody = now + BODY_MS
        self.looks = Vitals.looks(player)
    end
end

function Panel:prerender()
    local now = getTimestampMs()
    Float.updateFade(self, Vitals.settings, now)
    self.rvfFont = Theme.fontShift(Float.SIZES[Vitals.settings.size][2] - 1)
    if now < self.nextRead then return end
    self.nextRead = now + READ_MS
    UI.guard(WHAT, self.read, self, now)
    local seen = { math.floor(self.health / 5) }
    for _, row in ipairs(self.rows) do seen[#seen + 1] = row.title .. row.level end
    Float.noteContent(self, table.concat(seen, ","), now)
    if not self.moving then self:place() end
end

Float.fadeable(Panel)

function Panel:figure()
    return Mannequin.place(self.female, 0, self.height - px(BODY_H), px(BODY_W), px(BODY_H))
end

function Panel:drawHealth()
    local x, h = px(HEALTH_X), px(BODY_H) - px(8)
    local y, v = self.height - px(BODY_H) + px(4), math.max(0, math.min(1, self.health / 100))
    local c = v < 0.5 and C.red or v < 0.8 and C.amber or C.text
    local full = math.floor((h - 2) * v)
    self:drawRect(x, y, px(HEALTH_W), h, 0.5, 0, 0, 0)
    self:drawRect(x + 1, y + h - 1 - full, px(HEALTH_W) - 2, full, 0.95, c.r, c.g, c.b)
end

function Panel:ringAt(i)
    local col, row = UI.floorMod(i - 1, PER_ROW), math.floor((i - 1) / PER_ROW)
    return px(RINGS_X + RING / 2 + col * PITCH), self.height - px(RING_FOOT + row * ROW_H)
end

local function centred(ui, path, x, y, size, a, c)
    local tex = path and Theme.texture(path)
    if tex then ui:drawTextureScaled(tex, x - size / 2, y - size / 2, size, size, a, c.r, c.g, c.b) end
end

local WHITE = { r = 1, g = 1, b = 1 }

function Panel:pointedRing()
    if not self:isMouseOver() or self.moving then return nil end
    local mx, my = self:getMouseX(), self:getMouseY()
    for i in ipairs(self.rows) do
        local x, y = self:ringAt(i)
        if math.abs(mx - x) < px(PITCH) / 2 and math.abs(my - y) < px(RING) / 2 then return i end
    end
end

function Panel:drawRing(i, row, faded)
    local x, y = self:ringAt(i)
    local a = Vitals.settings.mild == "dim" and HUD.isMild(row) and 0.55 or 1
    if faded then a = a * 0.35 end
    local steps = math.max(1, math.min(STEPS, math.floor(row.share * STEPS + 0.5)))
    centred(self, Theme.tex.disc, x, y, px(RING), 0.8 * a, DARK)
    centred(self, string.format(RINGS, STEPS), x, y, px(RING), 0.22 * a, WHITE)
    centred(self, string.format(RINGS, steps), x, y, px(RING), a, row.c)
    local icon = ICONS[row.name] or row.icon
    if type(icon) == "string" then
        centred(self, icon, x, y, px(ICON), a, WHITE)
    elseif icon then
        self:drawTextureScaled(icon, x - px(ICON) / 2, y - px(ICON) / 2, px(ICON), px(ICON), a, 1, 1, 1)
    end
    if not row.trend then return end
    local foot = y + px(RING_FOOT - ARROW_FOOT)
    centred(self, Theme.tex.disc, x, foot, px(ARROW_DISC), 0.8 * a, DARK)
    centred(self, ARROWS[row.trend], x, foot, px(ARROW), a, (row.trend == "down") ~= row.good and C.good or row.c)
end

local function boxed(ui, lines, x, y, c)
    local font, w = ui.rvfFont, 0
    for _, line in ipairs(lines) do w = math.max(w, Theme.textWidth(line, font)) end
    local high = Theme.fontHeight(font)
    local h = #lines * high + px(10)
    local left, top, core = ui:getAbsoluteX(), ui:getAbsoluteY(), getCore()
    x = math.max(-left, math.min(x, core:getScreenWidth() - left - w - px(18)))
    y = math.max(-top, math.min(y - h, core:getScreenHeight() - top - h))
    Theme.panel(ui, Theme.tex.inner, x, y, w + px(18), h, 0.95)
    ui:drawRect(x, y, px(2), h, 1, c.r, c.g, c.b)
    for i, line in ipairs(lines) do Theme.text(ui, line, x + px(9), y + px(5) + (i - 1) * high, i == 1 and C.text or C.dim) end
end

function Panel:aboveRings()
    local _, highest = self:ringAt(#self.rows)
    return highest - px(RING) / 2 - px(6)
end

function Panel:drawPointedAt(f, ring)
    if ring then
        local row, x = self.rows[ring], self:ringAt(ring)
        local lines = { row.note and row.title .. ", " .. row.note or row.title }
        for n = 1, math.min(6, #row.lines) do lines[#lines + 1] = row.lines[n] end
        return boxed(self, lines, x - px(RING) / 2, self:aboveRings(), row.c)
    end
    local mx, my = self:getMouseX(), self:getMouseY()
    local part = mx < px(HEALTH_X) and Mannequin.partAt(f, mx, my)
    if not part then return end
    local look = self.looks[part]
    local lines = { UI.Figure.partName(part), look and look.text or "no wound", "Click for the Health page" }
    boxed(self, lines, px(RINGS_X), #self.rows > 0 and self:aboveRings() or my - px(6), look and look.c or C.good)
end

function Panel:gear() return { cx = px(GEAR_R), cy = self.height - px(BODY_H) + px(GEAR_R), r = px(GEAR_R) } end

function Panel:draw()
    local f = self:figure()
    Mannequin.shade(self, f, 0.7)
    Mannequin.draw(self, f, self.looks, nil, SKIN)
    self:drawHealth()
    local ring = self:pointedRing()
    for i, row in ipairs(self.rows) do self:drawRing(i, row, ring and ring ~= i) end
    if not self:isMouseOver() or self.moving then return end
    self:drawPointedAt(f, ring)
    local g = self:gear()
    Float.drawGear(self, g, Float.inGear(g, self:getMouseX(), self:getMouseY()))
end

function Panel:render()
    if self.dead or not Vitals.settings.on or UI.screenCovered and UI.screenCovered() then return end
    UI.guard(WHAT, self.draw, self)
end

function Panel:canMove() return Vitals.settings.on and not self.dead end

Float.movable(Panel, function(panel, x, y)
    local from = panel.from
    if from and math.abs(x - from.x) < CLICK and math.abs(y - from.y) < CLICK then
        panel:place()
        UI.openTab("health", { page = "wounds" })
        return
    end
    Vitals.settings.x, Vitals.settings.y = x, y + panel.height
    save()
end, settings)

local drag = Panel.onMouseDown
function Panel:onMouseDown(x, y)
    if not self:canMove() then return false end
    if Float.inGear(self:gear(), x, y) then
        UI.Settings.open("vitals")
        return true
    end
    self.from = { x = self:getX(), y = self:getY() }
    return drag(self, x, y)
end

function Panel:onRightMouseUp()
    if not self:canMove() then return false end
    UI.Settings.open("vitals")
    return true
end

local function isReplaced(t)
    if t == nil then return false end
    if t == UI.ScreenLayout.body() then return true end
    return type(t.Type) == "string" and string.find(t.Type, "Indicator", 1, true) ~= nil
end

local pieces, nextLook = {}, 0

-- Mini Health and ModernStatus' rings say the same: away while the block is on, back when it is off
local function hideReplaced(now)
    if now >= nextLook then
        nextLook, pieces = now + LOOK_MS, {}
        local list = UIManager.getUI()
        for i = 0, list:size() - 1 do
            local el = list:get(i)
            if isReplaced(el:getTable()) then pieces[#pieces + 1] = el end
        end
    end
    for _, el in ipairs(pieces) do
        if el:isVisible() then
            el:setVisible(false)
            Vitals.replaced[el] = true
        end
    end
    HUD.hideGameMoodles(0, true)
end

local function giveBack()
    local old = Vitals.replaced
    Vitals.replaced, pieces, nextLook, Vitals.hiding = {}, {}, 0, false
    for el in pairs(old) do el:setVisible(true) end
    if not UI.options.hudMoodles then
        HUD.giveBackCustomMoodles()
        HUD.giveBackGameMoodles()
    end
end

Events.OnPreUIDraw.Add(function()
    if Vitals.active() then
        Vitals.hiding = true
        UI.guard(WHAT, hideReplaced, getTimestampMs())
    elseif Vitals.hiding then
        giveBack()
    end
end)

function Vitals.changed(soon)
    if soon then Float.saveSoon(save) else save() end
    if Vitals.panel then Vitals.panel.nextRead = 0 end
    if HUD.panel then HUD.panel.nextRead = 0 end
end

local function changeSoon() Vitals.changed(true) end

Vitals.PAGE = { id = "vitals", title = "Body and needs", order = 15, resetLabel = "Reset the block",
    note = "Click the body for the Health page.", enabled = function() return Vitals.panel ~= nil end,
    reset = function()
        local on = Vitals.settings.on
        Vitals.settings = Vitals.defaults()
        Vitals.settings.on = on
        Vitals.changed()
    end, sections = {
    { title = "One block for body and needs", rows = {
        { kind = "tick", label = "Show it", tip = "Your body with its wounds, your health, and a ring for every need that is a problem. The other rings, the outline body and the moodles step aside.",
            get = function() return Vitals.settings.on end, set = function(v) Vitals.settings.on = v; Vitals.changed() end },
        { kind = "choice", label = "Mild ones", tip = "The first step of a need, such as Slightly Thirsty. Bleeding always shows in full.",
            choices = { { "show", "Like the rest" }, { "dim", "Dimmed" }, { "hide", "Hidden" } },
            get = function() return Vitals.settings.mild end, set = function(v) Vitals.settings.mild = v; changeSoon() end },
    } },
    { title = "Look", rows = Float.lookRows(settings, changeSoon, "Fades to a third after 8 seconds with nothing new.") },
} }
UI.Settings.addPage(Vitals.PAGE)

Events.OnGameStart.Add(function()
    Vitals.settings = Vitals.decode(Float.readLines(FILE))
    Vitals.panel = Panel:new()
    Vitals.panel:initialise()
    Vitals.panel:instantiate()
    Vitals.panel:addToUIManager()
end)

return Vitals
