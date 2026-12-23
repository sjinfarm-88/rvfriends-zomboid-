require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Float"
require "RVFUI/Settings"
require "RVFHandheld/Draw"

local H = RVFHandheld
local UI = RVFUI
local Theme, Float = UI.Theme, UI.Float
local State, Draw = H.State, H.Draw
local C = Draw.color
if H.Card then return end

local FILE = "RVFHandheld_card.txt"
local W, PAD = 250, 10
local GAIN_MS, LEVEL_MS = 4000, 6000
local LEFT, TOP, GAP = 80, 12, 8

local Card = ISUIElement:derive("RVFHandheldCard")
H.Card = Card

local function defaults()
    return Float.lookDefaults({ x = -1, y = -1, locked = false }, true)
end

Card.settings = defaults()
local size = Float.sizer(function() return Card.settings end)

function Card.save()
    local s = Card.settings
    Float.writeLines(FILE, Float.encodeLook(s, { "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "locked=" .. (s.locked and "1" or "0") }))
end

function Card.load()
    local values = Float.pairsOf(Float.readLines(FILE))
    local s = defaults()
    s.x, s.y, s.locked = tonumber(values.x) or s.x, tonumber(values.y) or s.y, values.locked == "1"
    Card.settings = Float.decodeLook(values, s)
end

function Card:new()
    local o = ISUIElement.new(self, 0, 0, size(W), 60)
    o.lastChange = getTimestampMs()
    return o
end

local function otherCard()
    if not H.otherPDAIsOn() then return nil end
    local other = require "PRPGE_PlayerCard"
    local card = type(other) == "table" and other.card
    return card and card:getIsVisible() and card or nil
end

-- Top left, right of the status rings, and under the Survivor PDA's card when that one stands there
function Card:defaultPlace()
    local card = UI.guard("find the other PDA's card", otherCard)
    if not card or card:getX() >= LEFT + self.width or card:getX() + card:getWidth() <= LEFT then return LEFT, TOP end
    if card:getY() >= TOP + self.height or card:getY() + card:getHeight() <= TOP then return LEFT, TOP end
    return LEFT, card:getY() + card:getHeight() + GAP
end

function Card:place()
    local font = Theme.fontHeight(self.rvfFont)
    self:setWidth(size(W))
    self:setHeight(PAD * 2 + font * 2 + 16)
    local s = Card.settings
    local x, y = s.x, s.y
    if x < 0 or y < 0 then x, y = self:defaultPlace() end
    x, y = Float.clampToScreen(self, x, y)
    self:setX(x)
    self:setY(y)
end

function Card:canMove()
    return self:getIsVisible()
end

function Card:tick(now)
    Float.updateFade(self, Card.settings, now)
    Float.noteContent(self, State.xp .. ":" .. State.points(), now)
    if not self.moving then self:place() end
    local player = UI.player()
    local shown = State.ready and player ~= nil and not player:isDead() and not UI.screenCovered()
    if shown ~= self:getIsVisible() then self:setVisible(shown) end
end

function Card:prerender()
    Draw.rect(self, 0, 0, self.width, self.height, C.shell, 0.95)
    Draw.rect(self, 3, 3, self.width - 6, self.height - 6, C.glass, 0.95)
    Draw.frame(self, 0, 0, self.width, self.height, C.edge)
end

Float.fadeable(Card)

function Card:render()
    local now, font = getTimestampMs(), Theme.fontHeight(self.rvfFont)
    local level, into, need = H.levelFor(State.xp)
    local points, right = State.points(), self.width - PAD
    local justLeveled = State.levelUpAt and now - State.levelUpAt < LEVEL_MS
    Draw.text(self, H.text("CardLevel", tostring(level)), PAD, PAD, justLeveled and C.key or C.bright)
    if points > 0 then Draw.right(self, H.text("CardPoints", tostring(points)), right, PAD, C.key) end
    local barY = PAD + font + 4
    Draw.bar(self, PAD, barY, self.width - PAD * 2, 8, into / need)
    local gain = State.lastGain
    if gain and now - gain.at < GAIN_MS then
        Draw.text(self, "+" .. math.max(1, math.floor(gain.amount + 0.5)) .. " XP", PAD, barY + 11, C.text)
    end
    Draw.right(self, H.groupDigits(into) .. " / " .. H.groupDigits(need), right, barY + 11, C.dim)
end

Float.movable(Card, function(_, x, y)
    Card.settings.x, Card.settings.y = x, y
    Card.save()
end, function() return Card.settings end)

function Card:onRightMouseUp()
    local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
    if not menu then return true end
    menu:addOption(H.text("OpenHome"), nil, function() H.open("home") end)
    menu:addOption(H.text("OpenTree"), nil, function() H.open("perks") end)
    menu:addOption(H.text("CardSettings"), nil, function() UI.Settings.open("handheld") end)
    Float.lockOption(menu, Card.settings, Card.save)
    return true
end

UI.Settings.addPage({ id = "handheld", title = "PDA card", order = 60, resetLabel = H.text("CardReset"), note = H.text("CardNote"),
    why = H.text("CardOff"), enabled = function() return Card.shown ~= nil end,
    reset = function()
        Card.settings = defaults()
        Card.save()
    end,
    sections = { { title = "Look", rows = Float.lookRows(function() return Card.settings end, function() Float.saveSoon(Card.save) end,
        H.text("CardFade")) } } })

function Card.ensure()
    if H.options.showCard and not Card.shown and UI.player() then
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
