require "ISUI/ISUIElement"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
if UI.HUD then return end

local HUD = {}
UI.HUD = HUD

local READ_MS = 500
local MARGIN = 16
local BAR_W = 330
local CARD_W = 210
local CARD_GAP = 6
local MAX_CARDS = 10

HUD.moodleNames = {
    "BLEEDING", "INJURED", "PAIN", "THIRST", "HUNGRY", "ENDURANCE", "TIRED", "HYPOTHERMIA",
    "HYPERTHERMIA", "SICK", "PANIC", "HEAVY_LOAD", "DRUNK", "STRESS", "UNHAPPY", "BORED", "WET",
    "HAS_A_COLD", "WINDCHILL", "UNCOMFORTABLE", "NOXIOUS_SMELL", "ANGRY", "CANT_SPRINT", "ZOMBIE",
    "FOOD_EATEN",
}

HUD.bars = {
    { id = "health", title = "Health", color = { r = 0.44, g = 0.81, b = 0.40 } },
    { id = "food", title = "Food", color = { r = 0.88, g = 0.64, b = 0.23 } },
    { id = "water", title = "Water", color = { r = 0.35, g = 0.65, b = 0.90 } },
    { id = "energy", title = "Energy", color = { r = 0.73, g = 0.55, b = 0.94 } },
    { id = "stamina", title = "Stamina", color = { r = 0.80, g = 0.80, b = 0.75 } },
    { id = "load", title = "Load", color = C.accent },
}

local function stat(player, name)
    local ok, v = pcall(function() return player:getStats():get(CharacterStat[name]) end)
    return ok and type(v) == "number" and v or 0
end

local function clamp(v) return math.max(0, math.min(1, v)) end

function HUD.readBars(player)
    local okH, health = pcall(function() return player:getBodyDamage():getHealth() end)
    local weight, max = player:getInventoryWeight(), player:getMaxWeight()
    return {
        health = { fill = clamp((okH and health or 0) / 100), text = tostring(math.floor((okH and health or 0) + 0.5)) },
        food = { fill = clamp(1 - stat(player, "HUNGER")) },
        water = { fill = clamp(1 - stat(player, "THIRST")) },
        energy = { fill = clamp(1 - stat(player, "FATIGUE")) },
        stamina = { fill = clamp(stat(player, "ENDURANCE")) },
        load = { fill = clamp(max > 0 and weight / max or 0), text = string.format("%.1f/%g", weight, max), warn = weight > max },
    }
end

function HUD.clockText(hours, use24)
    local h = math.floor(hours) % 24
    local m = math.floor((hours - math.floor(hours)) * 60)
    if use24 then return string.format("%02d:%02d", h, m) end
    local suffix = h < 12 and "AM" or "PM"
    local h12 = h % 12
    if h12 == 0 then h12 = 12 end
    return string.format("%d:%02d %s", h12, m, suffix)
end

local moodleTypes
local function resolveMoodleTypes()
    moodleTypes = {}
    for _, name in ipairs(HUD.moodleNames) do
        local ok, t = pcall(function() return MoodleType[name] end)
        if ok and t ~= nil then table.insert(moodleTypes, t) end
    end
end

local function firstLine(text)
    text = tostring(text or ""):gsub("<br>", "\n"):gsub("<[^>]*>", "")
    return text:match("^%s*([^\n]*)") or ""
end

function HUD.readMoodles(player, pn)
    if not moodleTypes then resolveMoodleTypes() end
    local cards = {}
    local moodles = player:getMoodles()
    for _, t in ipairs(moodleTypes) do
        local level = moodles:getMoodleLevel(t)
        if level and level > 0 then
            table.insert(cards, {
                level = level,
                good = moodles:getGoodBadNeutral(t) == 1,
                title = moodles:getMoodleDisplayString(t),
                text = firstLine(moodles:getMoodleDescriptionString(t)),
            })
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
                table.insert(cards, {
                    level = level,
                    good = gbn == 1,
                    title = okT and title or tostring(m.name),
                    text = okD and firstLine(desc) or "",
                })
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
    if ok and ui and ui:isVisible() then ui:setVisible(false) end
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

local Panel = ISUIElement:derive("RVFUIHUD")
HUD.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, MARGIN, MARGIN, getCore():getScreenWidth() - MARGIN * 2, 400)
    o.pn = pn
    o.nextRead = 0
    o.bars = {}
    o.cards = {}
    o.fontH = Theme.fontHeight(UIFont.Small)
    return o
end

function Panel:createChildren()
    if self.javaObject then self.javaObject:setConsumeMouseEvents(false) end
end

function Panel:read()
    local player = getSpecificPlayer(self.pn)
    if not player or player:isDead() then
        self.bars, self.cards = {}, {}
        return
    end
    local options = UI.options
    self.bars = options.hudBars and HUD.readBars(player) or {}
    self.cards = options.hudMoodles and HUD.readMoodles(player, self.pn) or {}
    local ok24, use24 = pcall(function() return getCore():getOptionClock24Hour() end)
    self.clock = HUD.clockText(getGameTime():getTimeOfDay(), ok24 and use24)
end

function Panel:prerender()
    local now = getTimestampMs()
    if now >= self.nextRead then
        self.nextRead = now + READ_MS
        self:setWidth(getCore():getScreenWidth() - MARGIN * 2)
        self:read()
    end
end

function Panel:drawBars()
    if not self.bars.health then return end
    local rowH = self.fontH + 6
    local h = 14 + rowH * (#HUD.bars + 1) + 6
    Theme.panel(self, Theme.tex.inner, 0, 0, BAR_W, h, 0.92)
    Theme.text(self, self.clock or "", 14, 10, C.text)
    local y = 10 + rowH
    for _, b in ipairs(HUD.bars) do
        local v = self.bars[b.id]
        local c = v.warn and C.warn or b.color
        Theme.text(self, b.title, 14, y, C.dim)
        local bx, bw = 96, BAR_W - 96 - 62
        local by = y + math.floor((self.fontH - 8) / 2)
        self:drawRect(bx, by, bw, 8, 0.9, 0.17, 0.16, 0.14)
        self:drawRect(bx, by, math.floor(bw * v.fill + 0.5), 8, 1, c.r, c.g, c.b)
        Theme.textRight(self, v.text or tostring(math.floor(v.fill * 100 + 0.5)), BAR_W - 14, y, C.text)
        y = y + rowH
    end
end

function Panel:drawCards()
    local cardH = self.fontH * 2 + 14
    local count = math.min(#self.cards, MAX_CARDS)
    for i = 1, count do
        local card = self.cards[i]
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local x = self.width - (col + 1) * (CARD_W + CARD_GAP)
        local y = row * (cardH + CARD_GAP)
        Theme.panel(self, Theme.tex.inner, x, y, CARD_W, cardH, 0.92)
        local badge = card.good and C.good or C.warn
        self:drawRect(x + 8, y + 7, cardH - 14, cardH - 14, 0.35, badge.r, badge.g, badge.b)
        local level = tostring(card.level)
        Theme.text(self, level, x + 8 + (cardH - 14 - Theme.textWidth(level)) / 2, y + (cardH - self.fontH) / 2, C.text)
        local tx = x + cardH + 2
        local tw = CARD_W - (tx - x) - 8
        Theme.text(self, Theme.fit(card.title, tw), tx, y + 6, C.text)
        Theme.text(self, Theme.fit(card.text, tw), tx, y + 6 + self.fontH, C.dim)
    end
end

function Panel:render()
    self:drawBars()
    self:drawCards()
end

function HUD.ensure()
    if not getSpecificPlayer(0) then return end
    local wanted = UI.options.hudBars or UI.options.hudMoodles
    if wanted and not HUD.panel then
        HUD.panel = Panel:new(0)
        HUD.panel:initialise()
        HUD.panel:instantiate()
        HUD.panel:addToUIManager()
    elseif not wanted and HUD.panel then
        HUD.panel:removeFromUIManager()
        HUD.panel = nil
    end
    if not UI.options.hudMoodles then HUD.giveBackCustomMoodles() end
end

function HUD.onTick()
    if not HUD.panel or not UI.options.hudMoodles then return end
    HUD.hideGameMoodles(0, true)
end

Events.OnTick.Add(HUD.onTick)
table.insert(UI.onOptionsApplied, HUD.ensure)

return HUD
