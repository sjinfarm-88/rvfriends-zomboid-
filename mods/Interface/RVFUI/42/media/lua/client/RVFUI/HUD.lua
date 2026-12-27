require "ISUI/ISUIElement"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Settings"
require "ISUI/ISContextMenu"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
if UI.HUD then return end

local HUD = {}
UI.HUD = HUD
local sz = Float.sizer(function() return HUD.settings end)

local READ_MS = 500
local MARGIN = 16
local ROW_W = 168
local ROW_H = 34
local ROW_GAP = 4
local ICON = 28
local GEAR_R = 11
local DETAIL_W = 280
local ICON_DIR = "media/ui/Moodles/48/"
local FILE = "RVFUI_moodles.txt"
local TOP = 72
local SETTINGS_VERSION = "2"
local OFF_SCREEN = -4096
local MILD_ALPHA = 0.5
local ALWAYS_FULL = { BLEEDING = true, ZOMBIE = true }
HUD.MILD = { "dim", "show", "hide" }
HUD.SAMPLES = { { "TIRED", 2, "Tired" }, { "BLEEDING", 1, "Bleeding" }, { "HUNGRY", 1, "Hungry" } }

HUD.moodleIcons = {
    BLEEDING = "Status_Bleeding", INJURED = "Status_InjuredMinor", PAIN = "Mood_Pained", THIRST = "Status_Thirst",
    HUNGRY = "Status_Hunger", ENDURANCE = "Status_DifficultyBreathing", TIRED = "Mood_Sleepy",
    HYPOTHERMIA = "Status_TemperatureLow", HYPERTHERMIA = "Status_TemperatureHot", SICK = "Mood_Nauseous",
    PANIC = "Mood_Panicked", HEAVY_LOAD = "Status_HeavyLoad", DRUNK = "Mood_Drunk", STRESS = "Mood_Stressed",
    UNHAPPY = "Mood_Sad", BORED = "Mood_Bored", WET = "Status_Wet", HAS_A_COLD = "Mood_Ill",
    WINDCHILL = "Status_Windchill", UNCOMFORTABLE = "Mood_Discomfort", NOXIOUS_SMELL = "Mood_NoxiousSmell",
    ANGRY = "Mood_Angry", CANT_SPRINT = "Status_MovementRestricted", ZOMBIE = "Mood_Zombified",
    FOOD_EATEN = "Status_Hunger",
}

HUD.moodleNames = {
    "BLEEDING", "INJURED", "PAIN", "THIRST", "HUNGRY", "ENDURANCE", "TIRED", "HYPOTHERMIA",
    "HYPERTHERMIA", "SICK", "PANIC", "HEAVY_LOAD", "DRUNK", "STRESS", "UNHAPPY", "BORED", "WET",
    "HAS_A_COLD", "WINDCHILL", "UNCOMFORTABLE", "NOXIOUS_SMELL", "ANGRY", "CANT_SPRINT", "ZOMBIE",
    "FOOD_EATEN",
}

function HUD.clockText(hours, use24)
    local h = UI.floorMod(math.floor(hours), 24)
    local m = math.floor((hours - math.floor(hours)) * 60)
    if use24 then return string.format("%02d:%02d", h, m) end
    local suffix = h < 12 and "AM" or "PM"
    local h12 = UI.floorMod(h, 12)
    if h12 == 0 then h12 = 12 end
    return string.format("%d:%02d %s", h12, m, suffix)
end

local moodleTypes
local function resolveMoodleTypes()
    moodleTypes = {}
    for _, name in ipairs(HUD.moodleNames) do
        local ok, t = pcall(function() return MoodleType[name] end)
        if ok and t ~= nil then table.insert(moodleTypes, { type = t, name = name, icon = ICON_DIR .. HUD.moodleIcons[name] .. ".png" }) end
    end
end

function HUD.lines(text)
    text = tostring(text or ""):gsub("<br>", "\n"):gsub("<[^>]*>", "")
    local out = {}
    for line in text:gmatch("[^\n]+") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" then out[#out + 1] = line end
    end
    return out
end

local function card(level, good, title, desc, icon, urgent)
    local lines = HUD.lines(desc)
    return { level = level, good = good, title = title, text = lines[1] or "", lines = lines, icon = icon, urgent = urgent == true }
end

function HUD.isMild(c)
    return c.level == 1 and not c.urgent
end

function HUD.isSerious(c)
    return c.urgent == true or (c.level >= 3 and not c.good)
end

function HUD.sampleCards()
    local cards = {}
    for _, m in ipairs(HUD.SAMPLES) do
        cards[#cards + 1] = card(m[2], false, m[3], "A sample while the settings window is open.", ICON_DIR .. HUD.moodleIcons[m[1]] .. ".png", ALWAYS_FULL[m[1]])
        cards[#cards].name = m[1]
    end
    return cards
end

function HUD.readMoodles(player, pn, every)
    if not moodleTypes then resolveMoodleTypes() end
    local cards = {}
    local moodles = player:getMoodles()
    for _, m in ipairs(moodleTypes) do
        local t = m.type
        local level = moodles:getMoodleLevel(t)
        if level and level > 0 and (every or not (HUD.coveredBy and HUD.coveredBy(m.name))) then
            table.insert(cards, card(level, moodles:getGoodBadNeutral(t) == 1, moodles:getMoodleDisplayString(t),
                moodles:getMoodleDescriptionString(t), m.icon, ALWAYS_FULL[m.name]))
            cards[#cards].name = m.name
        end
    end
    local custom = MF and MF.MoodlesStorage and MF.MoodlesStorage[pn]
    if custom then
        for _, m in pairs(custom) do
            local okG, gbn = pcall(m.getGoodBadNeutral, m)
            local okL, level = pcall(m.getLevel, m)
            if okG and okL and gbn and gbn ~= 0 and level and level > 0 and not m.disable then
                local okT, title = pcall(m.getTitle, m, gbn, level)
                local okD, desc = pcall(m.getDescription, m, gbn, level)
                local okP, pic = pcall(m.getPicture, m, gbn, level)
                table.insert(cards, card(level, gbn == 1, okT and title or tostring(m.name), okD and desc or "", okP and pic or nil))
            end
        end
    end
    table.sort(cards, function(a, b)
        if a.good ~= b.good then return not a.good end
        return a.level > b.level
    end)
    return cards
end

function HUD.hideGameMoodles(pn, customToo)
    local ok, ui = pcall(function() return UIManager.getMoodleUI(pn) end)
    if ok and ui then
        if ui:isVisible() then ui:setVisible(false) end
        local y = ui:getY()
        if y > OFF_SCREEN / 2 then
            HUD.gameColumnY = HUD.gameColumnY or {}
            HUD.gameColumnY[pn] = y
            ui:setY(OFF_SCREEN)
        end
    end
    local custom = customToo and MF and MF.MoodlesStorage and MF.MoodlesStorage[pn]
    if custom then
        for _, m in pairs(custom) do
            if m.getIsVisible and m:getIsVisible() then
                m:setVisible(false)
                HUD.hiddenCustom = HUD.hiddenCustom or {}
                HUD.hiddenCustom[m] = true
            end
        end
    end
end

function HUD.giveBackCustomMoodles()
    for m in pairs(HUD.hiddenCustom or {}) do m:setVisible(true) end
    HUD.hiddenCustom = {}
end

function HUD.giveBackGameMoodles()
    for pn, y in pairs(HUD.gameColumnY or {}) do
        local ok, ui = pcall(function() return UIManager.getMoodleUI(pn) end)
        if ok and ui then
            ui:setY(y)
            ui:setVisible(true)
        end
    end
    HUD.gameColumnY = {}
end

function HUD.defaults() return Float.lookDefaults({ x = -1, y = -1, compact = true, mild = "dim", locked = false }, true) end
HUD.settings = HUD.defaults()

function HUD.save()
    local s = HUD.settings
    Float.writeLines(FILE, Float.encodeLook(s, { "v=" .. SETTINGS_VERSION, "x=" .. math.floor(s.x), "y=" .. math.floor(s.y),
        "compact=" .. (s.compact and "1" or "0"), "mild=" .. s.mild, "locked=" .. (s.locked and "1" or "0") }))
end

function HUD.load()
    local kv = Float.pairsOf(Float.readLines(FILE))
    local s = HUD.defaults()
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    s.locked = kv.locked == "1"
    if kv.v ~= SETTINGS_VERSION then kv.compact, kv.fade = nil, nil end
    if kv.compact then s.compact = kv.compact == "1" end
    for _, m in ipairs(HUD.MILD) do
        if kv.mild == m then s.mild = m end
    end
    HUD.settings = Float.decodeLook(kv, s)
end

local Panel = ISUIElement:derive("RVFUIHUD")
HUD.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, sz(ROW_W), 0)
    o.pn = pn
    o.nextRead = 0
    o.cards = {}
    o.fontH = Theme.fontHeight()
    return o
end

function Panel:rowWidth()
    return HUD.settings.compact and (sz(ICON) + 10) or sz(ROW_W)
end

function Panel:place()
    local w, h = self:rowWidth(), self:visibleCount() * (sz(ROW_H) + ROW_GAP)
    if self.gearShown then h = h + sz(ROW_H) end
    self:setWidth(w)
    self:setHeight(h)
    local s = HUD.settings
    local x = s.x >= 0 and s.x or getCore():getScreenWidth() - w - MARGIN
    local y = s.y >= 0 and s.y or sz(TOP)
    if HUD.foot then x, y = HUD.foot.x, HUD.foot.y - h end
    x, y = Float.clampToScreen(self, x, y)
    self:setX(x)
    self:setY(y)
end

function Panel:canMove() return #self.cards > 0 end

Float.movable(Panel, function(_, x, y)
    HUD.settings.x, HUD.settings.y = x, y
    if HUD.foot and HUD.leftFoot then HUD.leftFoot() end
    HUD.foot = nil
    HUD.save()
end, function() return HUD.settings end)

function HUD.changed(soon)
    if soon then Float.saveSoon(HUD.save) else HUD.save() end
    if HUD.panel then HUD.panel.nextRead = 0 end
end

function HUD.fillMenu(menu)
    local s = HUD.settings
    menu:addOption("Settings...", nil, function() UI.Settings.open("moodles") end)
    menu:addOption(s.compact and "Show names" or "Icons only", nil, function()
        s.compact = not s.compact
        HUD.changed()
    end)
    Float.lockOption(menu, s, HUD.changed)
    menu:addOption("Reset position", nil, function()
        s.x, s.y = -1, -1
        HUD.changed()
    end)
end

local function settings() return HUD.settings end
local function changeSoon() HUD.changed(true) end

HUD.PAGE = { id = "moodles", title = "Moodles", order = 20, resetLabel = "Reset the moodles",
    note = "With no moodles, a sample shows while this page is open.", why = "The RVF moodles are off in Mod Options.",
    enabled = function() return HUD.panel ~= nil end,
    reset = function() HUD.settings = HUD.defaults(); HUD.changed() end, sections = {
    { title = "Moodles", rows = {
        { kind = "choice", label = "Show", tip = "Point at a moodle for its name and what it does.",
            choices = { { "icons", "Icons only" }, { "names", "Icons and names" } },
            get = function() return HUD.settings.compact and "icons" or "names" end,
            set = function(v) HUD.settings.compact = v == "icons"; changeSoon() end },
        { kind = "choice", label = "Level 1 moodles", tip = "The first, mildest step, such as Slightly Thirsty. Bleeding and infection always show in full.",
            choices = { { "dim", "Dimmed" }, { "show", "Like the rest" }, { "hide", "Hidden" } },
            get = function() return HUD.settings.mild end, set = function(v) HUD.settings.mild = v; changeSoon() end },
    } },
    { title = "Look", rows = Float.lookRows(settings, changeSoon, "Fades to a third after 8 seconds with no new moodle or level. Bleeding, infection and anything at level 3 or 4 stay in full.") },
} }
UI.Settings.addPage(HUD.PAGE)

function Panel:onRightMouseUp()
    if #self.cards == 0 then return false end
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if menu then HUD.fillMenu(menu) end
    return true
end

function Panel:read()
    local player = getSpecificPlayer(self.pn)
    if not player or player:isDead() or UI.Vitals and UI.Vitals.active() then
        self.cards = {}
        return
    end
    local cards = HUD.readMoodles(player, self.pn)
    if #cards == 0 and UI.Settings.showing("moodles") then cards = HUD.sampleCards() end
    if HUD.settings.mild == "hide" then
        local kept = {}
        for _, c in ipairs(cards) do
            if not HUD.isMild(c) then kept[#kept + 1] = c end
        end
        cards = kept
    end
    self.cards = cards
end

function Panel:prerender()
    local now = getTimestampMs()
    Float.updateFade(self, HUD.settings, now)
    self.fontH = Theme.fontHeight(self.rvfFont)
    if now >= self.nextRead then
        self.nextRead = now + READ_MS
        self:read()
        local seen = {}
        for _, c in ipairs(self.cards) do seen[#seen + 1] = tostring(c.title) .. c.level end
        Float.noteContent(self, table.concat(seen, ","), now)
        if not self.moving then self:place() end
    end
    local hover = #self.cards > 0 and self:isMouseOver() == true
    if hover ~= (self.gearShown == true) and not self.moving then
        self.gearShown = hover
        self:place()
    end
end

Float.fadeable(Panel)

local function iconTexture(icon)
    if type(icon) == "string" then return Theme.texture(icon) end
    return icon
end

function Panel:rowRect(i)
    return 0, (i - 1) * (sz(ROW_H) + ROW_GAP), self:rowWidth(), sz(ROW_H)
end

function Panel:visibleCount()
    local fits = math.floor((getCore():getScreenHeight() - sz(TOP) - MARGIN) / (sz(ROW_H) + ROW_GAP))
    return math.min(#self.cards, math.max(1, fits))
end

function Panel:gear()
    local _, y = self:rowRect(self:visibleCount() + 1)
    return { cx = 3 + sz(ICON) / 2, cy = y + sz(ROW_H) / 2, r = sz(GEAR_R) }
end

local drag = Panel.onMouseDown
function Panel:onMouseDown(x, y)
    if self.gearShown and Float.inGear(self:gear(), x, y) then
        UI.Settings.open("moodles")
        return true
    end
    return drag(self, x, y)
end

function Panel:hovered()
    local mx, my = self:getMouseX(), self:getMouseY()
    for i = 1, self:visibleCount() do
        local x, y, w, h = self:rowRect(i)
        if mx >= x and mx < x + w and my >= y and my < y + h then return i end
    end
end

function Panel:rowAlpha(card)
    local base, now = self.baseAlpha or 1, self.fadeAlpha or 1
    if now <= 0 then return 1 end
    if HUD.isSerious(card) then return base / now end
    if HUD.settings.mild == "dim" and HUD.isMild(card) then return math.min(now, MILD_ALPHA * base) / now end
    return 1
end

function Panel:drawRow(i, card)
    local x, y, w, h = self:rowRect(i)
    local c = card.good and C.good or C.warn
    local a = self:rowAlpha(card)
    Theme.panel(self, Theme.tex.inner, x, y, w, h, 0.9 * a)
    local ix, iy = x + 3, y + (h - sz(ICON)) / 2
    self:drawRect(ix, iy, sz(ICON), sz(ICON), (0.25 + 0.15 * math.min(card.level, 4)) * a, c.r, c.g, c.b)
    local tex = iconTexture(card.icon)
    if tex then self:drawTextureScaled(tex, ix, iy, sz(ICON), sz(ICON), a, 1, 1, 1) end
    local tx = ix + sz(ICON) + 6
    if HUD.settings.compact then
        for p = 1, 4 do
            local lit = p <= card.level
            self:drawRect(tx - 3, y + h - 6 - p * 6, 3, 4, (lit and 1 or 0.6) * a, lit and c.r or 0.25, lit and c.g or 0.24, lit and c.b or 0.22)
        end
        return
    end
    Theme.text(self, Theme.fit(card.title, x + w - tx - 6, self.rvfFont), tx, y + 3, C.text, a)
    for p = 1, 4 do
        local lit = p <= card.level
        self:drawRect(tx + (p - 1) * 11, y + h - 9, 8, 4, (lit and 1 or 0.6) * a, lit and c.r or 0.25, lit and c.g or 0.24, lit and c.b or 0.22)
    end
end

function Panel:drawDetail(i, card)
    local _, y = self:rowRect(i)
    local lines = {}
    for n = 1, math.min(#card.lines, 6) do lines[n] = Theme.fit(card.lines[n], sz(DETAIL_W) - 20, self.rvfFont) end
    local h = 12 + self.fontH * (#lines + 1) + 4
    local onRight = self:getX() > getCore():getScreenWidth() / 2
    local x = onRight and (-6 - sz(DETAIL_W)) or (self.width + 6)
    y = math.max(-self:getY(), math.min(y, getCore():getScreenHeight() - self:getY() - h))
    local c = card.good and C.good or C.warn
    Theme.panel(self, Theme.tex.inner, x, y, sz(DETAIL_W), h, 0.96)
    self:drawRect(x, y, 3, h, 1, c.r, c.g, c.b)
    Theme.text(self, card.title .. "  (level " .. card.level .. ")", x + 10, y + 6, C.text)
    for n, line in ipairs(lines) do Theme.text(self, line, x + 10, y + 6 + self.fontH * n, C.dim) end
end

function Panel:drawCards()
    for i = 1, self:visibleCount() do self:drawRow(i, self.cards[i]) end
    local h = self:hovered()
    if h then self:drawDetail(h, self.cards[h]) end
    if self.gearShown then
        local g = self:gear()
        Float.drawGear(self, g, Float.inGear(g, self:getMouseX(), self:getMouseY()))
    end
end

function Panel:render()
    if (UI.screenCovered and UI.screenCovered()) then return end
    self:drawCards()
end

function HUD.ensure()
    if not getSpecificPlayer(0) then return end
    local wanted = UI.options.hudMoodles
    if wanted and not HUD.panel then
        HUD.load()
        HUD.panel = Panel:new(0)
        HUD.panel:initialise()
        HUD.panel:instantiate()
        HUD.panel:addToUIManager()
    elseif not wanted and HUD.panel then
        HUD.panel:removeFromUIManager()
        HUD.panel = nil
    end
    if not UI.options.hudMoodles then
        HUD.giveBackCustomMoodles()
        HUD.giveBackGameMoodles()
    end
end

function HUD.onTick()
    if not HUD.panel or not UI.options.hudMoodles then return end
    HUD.hideGameMoodles(0, true)
end

Events.OnTick.Add(HUD.onTick)
table.insert(UI.onOptionsApplied, HUD.ensure)

return HUD
