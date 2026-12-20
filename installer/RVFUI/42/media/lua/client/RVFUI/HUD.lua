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
local CARD_W = 210
local CARD_GAP = 6
local MAX_CARDS = 10

HUD.moodleNames = {
    "BLEEDING", "INJURED", "PAIN", "THIRST", "HUNGRY", "ENDURANCE", "TIRED", "HYPOTHERMIA",
    "HYPERTHERMIA", "SICK", "PANIC", "HEAVY_LOAD", "DRUNK", "STRESS", "UNHAPPY", "BORED", "WET",
    "HAS_A_COLD", "WINDCHILL", "UNCOMFORTABLE", "NOXIOUS_SMELL", "ANGRY", "CANT_SPRINT", "ZOMBIE",
    "FOOD_EATEN",
}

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
        self.cards = {}
        return
    end
    self.cards = HUD.readMoodles(player, self.pn)
end

function Panel:prerender()
    local now = getTimestampMs()
    if now >= self.nextRead then
        self.nextRead = now + READ_MS
        self:setWidth(getCore():getScreenWidth() - MARGIN * 2)
        self:read()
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
    self:drawCards()
end

function HUD.ensure()
    if not getSpecificPlayer(0) then return end
    local wanted = UI.options.hudMoodles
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
