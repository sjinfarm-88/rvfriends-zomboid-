require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFHandheld/Float"
require "RVFHandheld/Draw"
require "RVFHandheld/Work"

local H = RVFHandheld
local Look, Float = H.Look, H.Float
local State, Draw, Work = H.State, H.Draw, H.Work
local C = Draw.color
if H.Card then return end

local FILE = "RVFHandheld_card.txt"
local W, PAD = 250, 10
local GAIN_MS, LEVEL_MS = 4000, 6000
local LEFT, TOP, GAP = 80, 12, 8
local COMPASS_FROM = 0.3

local Card = ISUIElement:derive("RVFHandheldCard")
H.Card = Card

local SIZES, OPACITIES = { "small", "normal", "large" }, { 100, 80, 60, 40 }

local function defaults()
    return { x = -1, y = -1, size = "normal", opacity = 100, fade = true, locked = false }
end

Card.settings = defaults()

function Card.save()
    Float.writeValues(FILE, Card.settings)
end

function Card.load()
    local values, s = Float.readValues(FILE), defaults()
    for _, name in ipairs({ "x", "y", "opacity" }) do s[name] = tonumber(values[name]) or s[name] end
    for _, name in ipairs({ "fade", "locked" }) do
        if values[name] then s[name] = values[name] == "true" end
    end
    if Float.isSize(values.size) then s.size = values.size end
    s.opacity = H.clamp(s.opacity, OPACITIES[#OPACITIES], OPACITIES[1])
    Card.settings = s
end

function Card.reset()
    Card.settings = defaults()
    Card.save()
end

local function row(name, label, tip, choices)
    return { kind = "choice", label = H.text(label), tip = tip and H.text(tip), choices = choices,
        get = function() return Card.settings[name] end,
        set = function(value)
            Card.settings[name] = value
            Float.saveSoon(Card.save)
        end }
end

function Card.rows()
    if Card.allRows then return Card.allRows end
    local sizes, opacities = {}, {}
    for _, id in ipairs(SIZES) do sizes[#sizes + 1] = { id, H.text("Size_" .. id) } end
    for _, percent in ipairs(OPACITIES) do opacities[#opacities + 1] = { percent, percent .. "%" } end
    local onOff = { { true, H.text("On") }, { false, H.text("Off") } }
    Card.allRows = { row("size", "CardSize", nil, sizes), row("opacity", "CardOpacity", nil, opacities),
        row("fade", "CardFades", "CardFade", onOff), row("locked", "CardLock", "CardLockTip", onOff) }
    return Card.allRows
end

function Card:new()
    local o = ISUIElement.new(self, 0, 0, Float.size(Card.settings, W), 60)
    o.lastChange = getTimestampMs()
    return o
end

local function otherCard()
    if not H.otherPDAIsOn() then return nil end
    local other = require "PRPGE_PlayerCard"
    local card = type(other) == "table" and other.card
    return card and card:getIsVisible() and card or nil
end

local function minimap()
    local map = getPlayerMiniMap(0)
    return map and map:isReallyVisible() and map or nil
end

local function covers(other, x, y, w, h)
    return other:getX() < x + w and other:getX() + other:getWidth() > x and other:getY() < y + h and other:getY() + other:getHeight() > y
end

-- Top left, right of the status rings: under the Survivor PDA's card and beside the game's minimap when they stand there
function Card:defaultPlace()
    local card, map = H.guard("find the other PDA's card", otherCard), H.guard("find the minimap", minimap)
    local x, y, w, h = LEFT, TOP, self.width, self.height
    for _ = 1, 2 do
        if card and covers(card, x, y, w, h) then y = card:getY() + card:getHeight() + GAP end
        if map and covers(map, x, y, w, h) then
            local beside = map:getX() + map:getWidth() + GAP
            if beside + w <= Look.screen() * COMPASS_FROM then x = beside else y = map:getY() + map:getHeight() + GAP end
        end
    end
    return x, y
end

function Card:place()
    local font = Look.fontHeight(self.textFont)
    self:setWidth(Float.size(Card.settings, W))
    self:setHeight(PAD * 2 + font * (Work.mine[1] and 4 or 2) + (Work.mine[1] and 24 or 16))
    local s = Card.settings
    local x, y = s.x, s.y
    if x < 0 or y < 0 then x, y = self:defaultPlace() end
    x, y = Float.clampToScreen(self, x, y)
    self:setX(x)
    self:setY(y)
end

function Card:tick(now)
    self.textFont = Float.font(Card.settings)
    Float.fade(self, Card.settings, State.xp .. ":" .. State.points() .. ":" .. #Work.mine, now)
    if not self.moving then self:place() end
    local player = H.player()
    local shown = State.ready and player ~= nil and not player:isDead() and not H.isScreenCovered()
    if shown ~= self:getIsVisible() then self:setVisible(shown) end
end

function Card:prerender()
    Draw.rect(self, 0, 0, self.width, self.height, C.shell, 0.95)
    Draw.rect(self, 3, 3, self.width - 6, self.height - 6, C.glass, 0.95)
    Draw.frame(self, 0, 0, self.width, self.height, C.edge)
end

Float.fadeable(Card)

function Card:render()
    local now, font = getTimestampMs(), Look.fontHeight(self.textFont)
    local level, into, need = H.levelFor(State.xp)
    local points, right = State.points(), self.width - PAD
    local justLeveled = State.levelUpAt and now - State.levelUpAt < LEVEL_MS
    Draw.text(self, H.text("CardLevel", tostring(level)), PAD, PAD, justLeveled and C.key or C.bright)
    if points > 0 then Draw.right(self, H.text("CardPoints", tostring(points)), right, PAD, C.key) end
    local barY = PAD + font + 4
    Draw.bar(self, PAD, barY, self.width - PAD * 2, 8, into / need)
    local gain = State.lastGain
    if gain and now - gain.at < GAIN_MS then
        Draw.text(self, "+" .. H.groupDigits(math.max(1, gain.amount + 0.5)) .. " XP", PAD, barY + 11, C.text)
    end
    Draw.right(self, H.groupDigits(into) .. " / " .. H.groupDigits(need), right, barY + 11, C.dim)
    if Work.mine[1] then self:drawJob(Work.mine[1], barY + 11 + font + 8) end
end

function Card:drawJob(job, y)
    local stop, width, font = Work.nextStop(job), self.width - PAD * 2, Look.fontHeight(self.textFont)
    Draw.text(self, Look.fit(H.text("CardJob", Work.title(job), stop.town.name), width, self.textFont), PAD, y, C.key)
    Draw.text(self, Look.fit(Work.whereTo(stop) .. ", " .. H.timeLeft(job.due - getGameTime():getWorldAgeHours()), width, self.textFont), PAD, y + font, C.dim)
end

function Card:onMouseDown(x, y)
    if not Card.settings.locked then Float.grab(self, x, y) end
    return true
end

function Card:onMouseMove()
    return Float.drag(self)
end
Card.onMouseMoveOutside = Card.onMouseMove

function Card:onMouseUp()
    if Float.drop(self) then
        Card.settings.x, Card.settings.y = self:getX(), self:getY()
        Card.save()
    end
    return true
end
Card.onMouseUpOutside = Card.onMouseUp

function Card:onRightMouseUp()
    local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
    if not menu then return true end
    menu:addOption(H.text("OpenHome"), nil, function() H.open("home") end)
    menu:addOption(H.text("OpenBoard"), nil, function() H.open("jobs") end)
    menu:addOption(H.text("OpenTree"), nil, function() H.open("perks") end)
    menu:addOption(H.text("CardSettings"), nil, function() H.open("settings") end)
    menu:addOption(H.text(Card.settings.locked and "CardUnlock" or "CardLock"), nil, function()
        Card.settings.locked = not Card.settings.locked
        Card.save()
    end)
    return true
end

function Card.ensure()
    if H.options.showCard and not Card.shown and H.player() then
        Card.load()
        Card.shown = Card:new()
        Card.shown:initialise()
        Card.shown:instantiate()
        Card.shown:addToUIManager()
    elseif not H.options.showCard and Card.shown then
        Card.shown:removeFromUIManager()
        Card.shown = nil
    end
end

Events.OnTick.Add(function()
    if Card.shown then Card.shown:tick(getTimestampMs()) end
end)
