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
local Theme, Float, HUD, Health, Board, Mannequin = UI.Theme, UI.Float, UI.HUD, UI.Health, UI.HealthBoard, UI.Mannequin
if UI.Vitals then return end

local Vitals = { replaced = {} }
UI.Vitals = Vitals

local WHAT = "status block"
local FILE = "RVFUI_vitals.txt"
local MARGIN = 21
local BODY_H, BODY_W = 192, 96
local HEALTH_X, HEALTH_W = 102, 7
local ROWS_X, ROW_H = 122, 39
local ICON, BAR_W, BAR_H, ARROW = 30, 135, 4, 10
local GEAR_R = 11
local READ_MS, BODY_MS, LOOK_MS = 500, 1000, 500
local SAMPLE_MS, TREND_MS, STILL = 2000, 60000, 0.004
local CLICK = 4
local HELD = { red = 0.95, yellow = 0.85, green = 0.55 }
local ARROWS = { up = "media/ui/RVFUI/rvf_arrow_up.png", down = "media/ui/RVFUI/rvf_arrow_down.png" }
local SHADE = "media/ui/RVFUI/rvf_shade.png"
local SKIN = { r = 0.82, g = 0.84, b = 0.88 }
local C = Board.colours

local STAT_OF = { THIRST = "THIRST", HUNGRY = "HUNGER", TIRED = "FATIGUE", ENDURANCE = "ENDURANCE", PAIN = "PAIN", PANIC = "PANIC", STRESS = "STRESS",
    UNHAPPY = "UNHAPPINESS", BORED = "BOREDOM", DRUNK = "INTOXICATION", WET = "WETNESS", UNCOMFORTABLE = "DISCOMFORT", ANGRY = "ANGER" }
local FALLS = { ENDURANCE = true }

function Vitals.defaults() return Float.lookDefaults({ on = false, x = -1, y = -1, mild = "show", locked = false }, false) end
Vitals.settings = Vitals.defaults()
local function settings() return Vitals.settings end

function Vitals.encode(s)
    return Float.encodeLook(s, { "on=" .. (s.on and "1" or "0"), "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "mild=" .. s.mild, "locked=" .. (s.locked and "1" or "0") })
end

function Vitals.decode(lines)
    local kv, s = Float.pairsOf(lines), Vitals.defaults()
    s.on, s.locked = kv.on == "1", kv.locked == "1"
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    for _, m in ipairs(HUD.MILD) do if kv.mild == m then s.mild = m end end
    return Float.decodeLook(kv, s)
end

local function save() Float.writeLines(FILE, Vitals.encode(Vitals.settings)) end

function Vitals.active() return Vitals.panel ~= nil and Vitals.settings.on and not UI.stopped[WHAT] end

local function px(n) return math.floor(Board.px(n) * Float.sizeScale(Vitals.settings) + 0.5) end

function Vitals.share(player, card)
    local id = STAT_OF[card.name]
    if not id then return card.level / 4 end
    local stat = CharacterStat[id]
    local low, top = stat:getMinimumValue(), stat:getMaximumValue()
    local v = (player:getStats():get(stat) - low) / (top - low)
    return FALLS[card.name] and 1 - v or v
end

local track = {}

-- "up" when the bar grows, compared with up to a minute ago
function Vitals.trend(name, share, now)
    local list = track[name] or {}
    track[name] = list
    if not list[1] or now - list[#list].at >= SAMPLE_MS then list[#list + 1] = { at = now, v = share } end
    while #list > 2 and list[2].at <= now - TREND_MS do table.remove(list, 1) end
    local change = share - list[1].v
    if math.abs(change) < STILL then return nil end
    return change > 0 and "up" or "down"
end

local function worseLast(a, b)
    if a.good ~= b.good then return a.good end
    if a.urgent ~= b.urgent then return b.urgent end
    if a.level ~= b.level then return a.level < b.level end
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
    table.sort(rows, worseLast)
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
    local rows = #self.rows
    local w, h = rows > 0 and px(ROWS_X + ICON + BAR_W + ARROW + 24) or px(HEALTH_X + HEALTH_W), math.max(px(BODY_H), rows * px(ROW_H))
    self:setWidth(w)
    self:setHeight(h)
    local s = Vitals.settings
    local foot = s.y >= 0 and s.y or getCore():getScreenHeight() - Board.px(MARGIN)
    local x, y = Float.clampToScreen(self, s.x >= 0 and s.x or Board.px(MARGIN), foot - h)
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

function Panel:rowTop(i) return self.height - (#self.rows - i + 1) * px(ROW_H) end

function Panel:drawRow(i, row)
    local y, mild = self:rowTop(i), Vitals.settings.mild == "dim" and HUD.isMild(row)
    local a, x, font = mild and 0.55 or 1, px(ROWS_X), self.rvfFont
    local icon = row.icon
    if type(icon) == "string" then icon = Theme.texture(icon) end
    if icon then self:drawTextureScaled(icon, x, y + (px(ROW_H) - px(ICON)) / 2, px(ICON), px(ICON), a, 1, 1, 1) end
    local tx, high = x + px(ICON + 8), Theme.fontHeight(font)
    local top = y + math.floor((px(ROW_H) - high - px(BAR_H) - px(2)) / 2)
    local noteW = row.note and Theme.textWidth(row.note, font) + px(6) or 0
    Theme.text(self, Theme.fit(row.title, px(BAR_W) - noteW, font), tx, top, C.text, a)
    if row.note then Theme.textRight(self, row.note, tx + px(BAR_W), top, row.c, a) end
    local by = top + high + px(2)
    self:drawRect(tx, by, px(BAR_W), px(BAR_H), 0.3 * a, 1, 1, 1)
    self:drawRect(tx, by, math.max(1, math.floor(px(BAR_W) * math.max(0, math.min(1, row.share)))), px(BAR_H), a, row.c.r, row.c.g, row.c.b)
    local arrow = row.trend and Theme.texture(ARROWS[row.trend])
    if not arrow then return end
    local better = (row.trend == "down") ~= row.good
    local c = better and C.good or row.c
    self:drawTextureScaled(arrow, tx + px(BAR_W + 7), by - px(4), px(ARROW), px(ARROW), a, c.r, c.g, c.b)
end

local function boxed(ui, lines, x, y, c)
    local font, w = ui.rvfFont, 0
    for _, line in ipairs(lines) do w = math.max(w, Theme.textWidth(line, font)) end
    local high = Theme.fontHeight(font)
    local h = #lines * high + px(10)
    Theme.panel(ui, Theme.tex.inner, x, y, w + px(18), h, 0.95)
    ui:drawRect(x, y, px(2), h, 1, c.r, c.g, c.b)
    for i, line in ipairs(lines) do Theme.text(ui, line, x + px(9), y + px(5) + (i - 1) * high, i == 1 and C.text or C.dim) end
end

function Panel:drawPointedAt(f)
    local mx, my = self:getMouseX(), self:getMouseY()
    for i, row in ipairs(self.rows) do
        local y = self:rowTop(i)
        if mx >= px(ROWS_X) and my >= y and my < y + px(ROW_H) then
            local lines = { row.title }
            for n = 1, math.min(6, #row.lines) do lines[#lines + 1] = row.lines[n] end
            return boxed(self, lines, self.width + px(6), y, row.c)
        end
    end
    local part = mx < px(HEALTH_X) and Mannequin.partAt(f, mx, my)
    if not part then return end
    local look = self.looks[part]
    boxed(self, { UI.Figure.partName(part), look and look.text or "no wound", "Click for the Health page" }, self.width + px(6), f.y, look and look.c or C.good)
end

function Panel:gear() return { cx = px(GEAR_R), cy = self.height - px(BODY_H) + px(GEAR_R), r = px(GEAR_R) } end

function Panel:draw()
    local f, rows = self:figure(), #self.rows
    if rows > 0 then
        local shade, pad, h = Theme.texture(SHADE), px(26), rows * px(ROW_H)
        if shade then self:drawTextureScaled(shade, px(ROWS_X) - pad, self.height - h - pad, self.width - px(ROWS_X) + pad * 2, h + pad * 2, 0.62, 1, 1, 1) end
    end
    Mannequin.shade(self, f, 0.7)
    Mannequin.draw(self, f, self.looks, nil, SKIN)
    self:drawHealth()
    for i, row in ipairs(self.rows) do self:drawRow(i, row) end
    if not self:isMouseOver() or self.moving then return end
    self:drawPointedAt(f)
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
        { kind = "tick", label = "Show it", tip = "Your body with its wounds, your health, and a named bar for every need that is a problem. The rings, the outline body and the moodles step aside.",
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
