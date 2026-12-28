local G = dofile("tools/lua-tests/game.lua")

local ROOT = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local ready = false
local loaded, ms, halo, sent, drawn, up = {}, 0, {}, {}, 0, 0
function require(name)
    if not name:find("^RVFRoadworthy") or loaded[name] then return end
    loaded[name] = true
    dofile(ROOT .. (name:find("/") and "shared/" or "client/") .. name .. ".lua")
end
function ZombRandFloat(low, high) return (low + high) / 2 end
function getGameTime() return { getWorldAgeHours = function() return 1000 end } end
function getTimestampMs() return ms end
function getText(key, a, b) return key:gsub("IGUI_RVFRoadworthy_", "") .. (a and " " .. a or "") .. (b and " " .. b or "") end
function getTexture(name) return { isReady = function() return ready end, split = function(self, x, y) return name .. x .. "," .. y end } end
function getSoundManager() return { playUISound = function() end } end
function getTextManager() return { getFontHeight = function() return 20 end } end
function getPlayerScreenWidth() return 2560 end
function getPlayerScreenHeight() return 1440 end
function getPlayerScreenLeft() return 0 end
getPlayerScreenTop = getPlayerScreenLeft
UIFont, Perks = {}, { Electricity = "Electricity" }
BaseVehicle = { getFakeSpeedModifier = function() return 1.2 end }
HaloTextHelper = { addText = function(_, text) halo[#halo + 1] = text end }
ISPanel = {}
function ISPanel:derive() return setmetatable({}, { __index = self }) end
function ISPanel.new(class, x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, { __index = class }) end
function ISPanel:initialise() end
function ISPanel:noBackground() end
function ISPanel:update() end
function ISPanel:onMouseDown() self.dragged = true end
function ISPanel:getMouseX() return 0 end
ISPanel.getMouseY = ISPanel.getMouseX
function ISPanel:isMouseOver() return false end
function ISPanel:addToUIManager() up = up + 1 end
function ISPanel:removeFromUIManager() up = up - 1 end
function ISPanel:drawTextureScaled(texture) if type(texture) == "string" then drawn = drawn + 1 end end
function ISPanel:drawRect() end
function ISPanel:drawTextCentre() end

ISBaseTimedAction = ISPanel
require "RVFRoadworthy/Jobs"
require "RVFRoadworthy_Reader"
require "RVFRoadworthy_Flash"
local R = RVFRW
local Screen, Codes, State = R.ReaderScreen, R.Codes, R.State

local state = { kind = "semi", front = 40, rear = 120, miles = 1000, engineHours = 10, done = {}, codes = {} }
R.Engine.found(state)
state.coolantLevel, state.fuelWater = 0.5, 0
local running, keyIn, driving, carries, boxed, skill = true, true, true, false, false, 0
local vehicle = {
    getId = function() return 7 end, isEngineRunning = function() return running end, isStarting = function() return false end,
    isKeysInIgnition = function() return keyIn end, isDriver = function() return driving end, getBatteryCharge = function() return 0.9 end,
    getCurrentSpeedKmHour = function() return 80 end,
    getPartById = function(_, id)
        if id == "GloveBox" then return { getItemContainer = function() return { containsTypeRecurse = function() return boxed end } end } end
        return { getContainerContentAmount = function() return 200 end, getContainerCapacity = function() return 400 end }
    end,
}
local player = {
    getInventory = function() return { containsTypeRecurse = function() return carries end } end, getPlayerNum = function() return 0 end,
    getPerkLevel = function() return skill end, isRecipeKnown = function() return false end, getModData = function() return {} end,
}
R.Jobs.hasRead = function() return false end
R.Client.send = function(_, command) sent[#sent + 1] = command end
local function snapshot()
    State.readCodes(state, running, 1000)
    return { kind = "semi", codes = State.codeList(state, running, 1000), coolant = 188, boost = 0.93, power = 0.8, front = 40, rear = 120, engineHours = 5210.4 }
end
local snap = snapshot()
R.Client.of = function() return snap end
R.Client.oilPsi = function() return 42 end

G.check(State.hasComputer(state) and not State.hasComputer({ kind = "bus" }), "a semi has a computer, a school bus has none")
G.check(not Codes.hasReader(player, vehicle), "no reader, nothing to plug in")
boxed = true
G.check(Codes.hasReader(player, vehicle), "one in the glove box counts")
boxed, carries = false, true

local view = Screen.new()
local function lines() return Screen.lines(view, vehicle, snap, ms) end
G.same(lines()[2], "DIESEL CODE READER", "it says hello")
Screen.press(view, "ENTER", snap, ms)
G.same(table.concat(lines(), "|"), "BRAKES      1 ACTIVE|FMI 1        PID 118|FRONT BRAKE AIR LOW|ENTER=NEXT  FN=CLEAR", "the air brakes come first")
Screen.press(view, "ENTER", snap, ms)
G.same(table.concat(lines(), "|"), "ENGINE      1 ACTIVE|CODE 43      PID 111|LOW COOLANT LEVEL|ENTER=NEXT  FN=CLEAR", "then the engine, as a real reader writes it")
G.check(not Screen.press(view, "FN", snap, ms) and lines()[4] == "MEND THE FAULT FIRST", "a live fault can't be cleared")
ms = 3000
G.same(lines()[4], "ENTER=NEXT  FN=CLEAR", "the hint goes again")
G.same(Codes.clear(state, true, 1000), 0, "and the server keeps it too")

state.coolantLevel, state.front = 1, 120
snap = snapshot()
G.same(lines()[1], "ENGINE      1 STORED", "a mended fault stays in the memory")
for key = 0, 9 do
    Screen.press(view, tostring(key), snap, ms)
    for i, line in ipairs(lines()) do G.check(#line <= 20, "key " .. key .. " line " .. i .. " fits") end
end
Screen.press(view, "1", snap, ms)
G.check(lines()[3]:find("42 PSI") and lines()[1]:find("1/9"), "key 1 shows the oil pressure")
Screen.press(view, "9", snap, ms)
G.check(lines()[3]:find("NOT FITTED"), "a semi of the 1990s has no exhaust fluid")
for _, list in ipairs({ R.Engine.CODES, { { text = "Front brake air low" } } }) do
    for _, code in ipairs(list) do G.check(#code.text <= 20, code.text .. " fits the glass") end
end

R.Reader.show(player, vehicle)
local reader = R.openReader
G.check(up == 1 and reader.height == 720, "the reader opens at half the screen's height")
reader:prerender()
G.same(drawn, 0, "while the sheet of letters loads the glass stays empty")
ready, drawn = true, 0
reader:prerender()
G.check(drawn > 40, "letters are drawn: " .. drawn)
local s = reader.scale
reader:onMouseDown(450 * s, 730 * s)
G.same(reader.view.mode, "codes", "a click on ENTER")
reader:onMouseDown(250 * s, 730 * s)
G.same(sent[1], "clearCodes", "FN asks the server to clear")
G.same(Codes.clear(state, true, 1000), 2, "which clears both old codes")
snap = snapshot()
G.same(lines()[2] and Screen.lines(reader.view, vehicle, snap, ms)[2], "NO FAULT CODES", "nothing left")
reader:onMouseDown(20 * s, 20 * s)
G.check(reader.dragged, "it can be dragged by its case")
running, keyIn = false, false
drawn = 0
reader:prerender()
G.same(drawn, 0, "without the key the glass is dark")
reader:update()
G.same(up, 1, "it stays while the driver sits")
driving = false
reader:update()
G.check(up == 0 and R.openReader == nil, "leaving the seat puts it away")
driving, running, keyIn = true, false, true

local function flashes(codes)
    snap = { kind = "semi", codes = codes }
    halo, ms = {}, 10000
    R.Flash.start(player, vehicle)
    local seen, before = {}, nil
    for _ = 1, 400 do
        ms = ms + 50
        G.fire("OnTick")
        local now = R.Flash.lamp(vehicle, ms)
        if now and not before then seen[#seen + 1] = now end
        before = now
    end
    return seen
end
local seen = flashes({ { pid = 111, flash = 43, text = "Low coolant level", active = true }, { pid = 102, text = "Low turbo boost" }, { pid = 94, flash = 48, text = "Low fuel pressure" } })
G.same(#seen, 4 + 3 + 4 + 8, "codes 43 and 48 are flashed out, the one without a number is not")
G.check(seen[1] == "active" and seen[19] == "stored", "red for a live one, amber for an old one")
G.same(halo[1], "Flash_number 43", "without the knowledge it is only a number")
G.check(not R.Flash.isOn(vehicle), "then the lamp is itself again")
skill = 2
flashes({ { pid = 94, flash = 48, text = "Low fuel pressure" } })
G.same(halo[1], "Flash_code 48 Low fuel pressure", "Electrical 2 knows the list")
G.same(#flashes({}), 7, "code 25 means no faults")
snap.kind = "car"
halo = {}
R.Flash.start(player, vehicle)
ms = ms + 9000
G.fire("OnTick")
G.same(halo[1], "Flash_none 12", "a gasoline car says 12")

local car = { kind = "car", codes = { ["45"] = 100, ["44"] = 900 }, done = {}, miles = 0 }
R.Petrol.hasComputer = function() return true end
for _, code in ipairs(R.Petrol.CODES) do code.bad = function() return false end end
State.readCodes(car, true, 1000)
G.check(car.codes["45"] == nil and car.codes["44"] == 900, "a car forgets a mended fault after ten days")
G.finish()
