require "ISUI/ISPanel"
require "RVFRoadworthy/Codes"
require "RVFRoadworthy_ReaderScreen"

local R = RVFRoadworthy
local Screen = R.ReaderScreen
RVFRoadworthyReader = ISPanel:derive("RVFRoadworthyReader")
local Reader = RVFRoadworthyReader
R.Reader = Reader

-- Sizes as in the picture of the reader, 760 x 900
local W, H = 760, 900
local HEIGHT_OF_SCREEN = 0.5
local GLASS = { x = 176, y = 220, w = 348, h = 170, edge = 9 }
local COLUMNS, ROWS = 20, 4
local LETTERS = "%,-./0123456789:=ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local CELL_W, CELL_H, CELLS_IN_ROW = 48, 72, 16
local INK, DARK = { 0.09, 0.15, 0.06 }, { 0.16, 0.2, 0.12 }
local KEYS = { { "1", "2", "3" }, { "4", "5", "6" }, { "7", "8", "9" }, { "FN", "0", "ENTER" } }
local KEY = { x = 206, y = 440, w = 88, h = 66, across = 100, down = 88 }
local CLOSE = { x = 596, y = 40, size = 44 }
local PRESSED_MS = 140

local letters

local function letter(sign)
    if not letters then
        letters = {}
        local sheet = getTexture("media/ui/RVFRoadworthy/rvfr_reader_letters.png")
        for i = 1, #LETTERS do
            local column, row = (i - 1) % CELLS_IN_ROW, math.floor((i - 1) / CELLS_IN_ROW)
            letters[string.sub(LETTERS, i, i)] = sheet:split(column * CELL_W, row * CELL_H, CELL_W, CELL_H)
        end
    end
    return letters[sign]
end

local function keyAt(x, y)
    for row, keys in ipairs(KEYS) do
        for column, key in ipairs(keys) do
            local left, top = KEY.x + (column - 1) * KEY.across, KEY.y + (row - 1) * KEY.down
            if x >= left and x < left + KEY.w and y >= top and y < top + KEY.h then return key, left, top end
        end
    end
    return nil
end

local function onClose(x, y)
    return x >= CLOSE.x and x < CLOSE.x + CLOSE.size and y >= CLOSE.y and y < CLOSE.y + CLOSE.size
end

function Reader:prerender()
    local s = self.scale
    self:drawTextureScaled(getTexture("media/ui/RVFRoadworthy/rvfr_reader.png"), 0, 0, W * s, H * s, 1, 1, 1, 1)
    local lines = Screen.lines(self.view, self.vehicle, R.Client.of(self.vehicle), getTimestampMs())
    if lines then
        self:drawLines(lines)
    else
        self:drawRect(GLASS.x * s, GLASS.y * s, GLASS.w * s, GLASS.h * s, 0.62, DARK[1], DARK[2], DARK[3])
    end
    if self.pressed and getTimestampMs() < self.pressedUntil then
        self:drawRect(self.pressed[1] * s, self.pressed[2] * s, KEY.w * s, KEY.h * s, 0.35, 0, 0, 0)
    end
    self:drawCross()
end

function Reader:drawLines(lines)
    local s = self.scale
    local w, h = (GLASS.w - 2 * GLASS.edge) / COLUMNS, (GLASS.h - 2 * GLASS.edge) / ROWS
    for row, line in ipairs(lines) do
        for i = 1, math.min(#line, COLUMNS) do
            local sign = letter(string.sub(line, i, i))
            if sign then
                self:drawTextureScaled(sign, (GLASS.x + GLASS.edge + (i - 1) * w + 1) * s, (GLASS.y + GLASS.edge + (row - 1) * h + 5) * s,
                    (w - 1) * s, (h - 9) * s, 0.92, INK[1], INK[2], INK[3])
            end
        end
    end
end

function Reader:drawCross()
    local s, size = self.scale, CLOSE.size
    local over = onClose(self:getMouseX() / s, self:getMouseY() / s) and self:isMouseOver()
    self:drawRect(CLOSE.x * s, CLOSE.y * s, size * s, size * s, 0.92, 0.085, 0.09, 0.098)
    local tall = getTextManager():getFontHeight(UIFont.Medium)
    self:drawTextCentre("x", (CLOSE.x + size / 2) * s, (CLOSE.y + size / 2) * s - tall / 2, over and 0.94 or 0.93, over and 0.69 or 0.92, over and 0.3 or 0.88, 1, UIFont.Medium)
end

function Reader:onMouseDown(x, y)
    local s = self.scale
    x, y = x / s, y / s
    if onClose(x, y) then return self:close() end
    local key, left, top = keyAt(x, y)
    if not key then return ISPanel.onMouseDown(self, x * s, y * s) end
    local ms = getTimestampMs()
    self.pressed, self.pressedUntil = { left, top }, ms + PRESSED_MS
    getSoundManager():playUISound("VehicleRadioButton")
    if not R.DashRead.powered(self.vehicle) then return true end
    if Screen.press(self.view, key, R.Client.of(self.vehicle), ms) then
        R.Client.send(self.player, "clearCodes", self.vehicle)
    end
    return true
end

function Reader:update()
    ISPanel.update(self)
    if not self.vehicle:isDriver(self.player) or not R.Codes.hasReader(self.player, self.vehicle) then self:close() end
end

function Reader:close()
    self:removeFromUIManager()
    if R.openReader == self then R.openReader = nil end
    return true
end

function Reader:new(player, vehicle)
    local index = player:getPlayerNum()
    local high, wide = getPlayerScreenHeight(index), getPlayerScreenWidth(index)
    local scale = high * HEIGHT_OF_SCREEN / H
    local o = ISPanel.new(self, getPlayerScreenLeft(index) + wide - W * scale - 40 * scale, getPlayerScreenTop(index) + high * 0.2, W * scale, H * scale)
    o.scale, o.player, o.vehicle, o.view, o.moveWithMouse = scale, player, vehicle, Screen.new(), true
    o:noBackground()
    return o
end

function Reader.show(player, vehicle)
    if R.openReader then R.openReader:close() end
    local reader = Reader:new(player, vehicle)
    reader:initialise()
    reader:addToUIManager()
    R.openReader = reader
end
