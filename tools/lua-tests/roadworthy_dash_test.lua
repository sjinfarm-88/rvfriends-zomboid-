local G = dofile("tools/lua-tests/game.lua")

local drawn, needles, calls, ms = {}, {}, {}, 0
function require() end
function getTexture(name) return name end
function getText(key) return key end
function getTimestampMs() return ms end
local speedNow = 1
function getGameSpeed() return speedNow end
function setGameSpeed(v) speedNow = v end
local celsius = false
function getCore() return { isCelsius = function() return celsius end } end
function getPlayerScreenWidth() return 2560 end
function getPlayerScreenHeight() return 1440 end
function getPlayerScreenLeft() return 0 end
getPlayerScreenTop = getPlayerScreenLeft
ISUIHandler = { allUIVisible = true }
UIFont = {}
PZAPI = nil
BaseVehicle = { getFakeSpeedModifier = function() return 1 end }
ISUIElement = {}
function ISUIElement:derive() return setmetatable({}, { __index = self }) end
function ISUIElement.new(class, x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, { __index = class }) end
function ISUIElement:initialise() end
local function short(name) return name:match("rvfr_([%w_]+)%.png$") end
function ISUIElement:instantiate()
    self.javaObject = { DrawTexture = function(_, name) needles[short(name)] = (needles[short(name)] or 0) + 1 end }
end
function ISUIElement:addToUIManager() self.up = true end
function ISUIElement:removeFromUIManager() self.up = false end
function ISUIElement:getAbsoluteX() return self.x end
function ISUIElement:getAbsoluteY() return self.y end
function ISUIElement:setX(v) self.x = v end
function ISUIElement:setY(v) self.y = v end
function ISUIElement:setWidth(v) self.width = v end
function ISUIElement:setHeight(v) self.height = v end
function ISUIElement:drawTextureScaled(name, _, _, _, _, _, r) drawn[short(name)] = r end

local function noted(name) return function(_, _, arg) calls[name] = arg == nil and true or arg end end
ISVehicleMenu = { onToggleHeadlights = noted("lights"), onToggleHeater = noted("heat"), onToggleTrunkLocked = noted("trunk"),
    onStartEngine = noted("start"), onShutOff = noted("stop"), onSignalDevice = noted("radio") }
ISVehiclePartMenu = { onLockDoors = noted("lock") }
ISRadioWindow = { isActive = function() return false end, closeIfActive = function() end }
function getSoundManager() return { playUISound = function() end } end

local car = { keyIn = false, wired = false, runs = false, lit = false, holds = false, speed = 0, turns = 800, charge = 0.9, open = false, brakes = 90, regulated = 0 }
local driver = { sounds = {} }
local function get(field) return function(self) return self[field] end end
car.isEngineRunning, car.getCurrentSpeedKmHour, car.getEngineSpeed = get("runs"), get("speed"), get("turns")
car.isKeysInIgnition, car.isHotwired, car.getBatteryCharge, car.isRegulator = get("keyIn"), get("wired"), get("charge"), get("holds")
car.getHeadlightsOn, car.getHeadlightCanEmmitLight, car.getRegulatorSpeed = get("lit"), get("lit"), get("regulated")
function car:setKeysInIgnition(on) self.keyIn = on end
function car:setRegulator(on) self.holds = on end
function car:setRegulatorSpeed(v) self.regulated = v end
function car:getCurrentSpeedForRegulator() return math.floor(self.speed / 5) * 5 end
function car:isStarting() return false end
function car:isEngineStarted() return false end
function car:areAllDoorsLocked() return false end
function car:isAnyDoorLocked() return false end
function car:isTrunkLocked() return false end
function car:leftSideFuel() return true end
function car:rightSideFuel() return false end
function car:getTransmissionNumberLetter() return "3" end
function car:getKeyId() return 7 end
function car:isDriver(player) return player == driver end
function car:getScript() return { getName = function() return "CarNormal" end } end
function car:getPartCount() return 1 end
function car:getPartByIndex() return car:getPartById("DoorFrontLeft") end
local tank = { isContainer = function() return true end, getContainerContentType = function() return "Gasoline" end,
    getContainerContentAmount = function() return 30 end, getContainerCapacity = function() return 60 end }
function car:getPartById(id)
    if id == "GasTank" then return tank end
    if id == "Engine" then return { getModData = function() return { temperature = 75 } end } end
    if id == "TruckBed" then return {} end
    if id == "BrakeFrontLeft" then return { getInventoryItem = function() return {} end, getCondition = function() return car.brakes end } end
    if id == "DoorFrontLeft" then
        return { getDoor = function() return { isOpen = function() return car.open end } end, getInventoryItem = function() return {} end }
    end
end
function driver:getVehicle() return self.sits and car end
function driver:getInventory() return { haveThisKeyId = function() return self.key end } end
function driver:playSound(name) self.sounds[#self.sounds + 1] = name end
function getSpecificPlayer() return driver end
local panel = { shown = true }
function panel:setVisible(on) self.shown = on end
function getPlayerVehicleDashboard() return panel end

local kind, snap = "pickup", nil
local parked = 0
RVFRoadworthy = {
    Parts = { COVERS = 0.5 },
    kindOf = function() return kind end, petrolKind = function() return "car" end,
    Client = { of = function() return snap end, volts = function() return 14.1 end, oilPsi = function() return 40 end },
    Menu = { togglePark = function() parked = parked + 1 end },
    Flash = { isOn = function() return false end, lamp = function() return nil end },
}
local dir = "mods/Vehicles/RVFRoadworthy/42/media/lua/client/RVFRoadworthy_"
for _, file in ipairs({ "DashLayout", "DashRead", "DashClicks", "Dash" }) do dofile(dir .. file .. ".lua") end
local Dash, Layout = RVFRoadworthyDash, RVFRoadworthy.DashLayout
local dash
local new = Dash.new
function Dash:new() dash = new(self) return dash end

local function draw(seconds)
    ms = ms + (seconds or 0.02) * 1000
    drawn, needles = {}, {}
    G.fire("OnPreUIDraw")
    if dash and dash.up then dash:prerender() end
end

local function click(x, y) calls = {} return dash:onMouseDown(x, y) end
local function near(a, b) return math.abs(a - b) < 0.005 end
local function lit(name) return drawn["dash_icon_" .. name] ~= nil and drawn["dash_icon_" .. name] > 0.28 end

draw()
G.check(not dash and panel.shown, "on foot the game's own panel is left alone")

driver.sits, driver.key, panel.vehicle = true, true, car
draw()
G.check(dash.up and not panel.shown and drawn.dash_base_pickup, "a driver gets our dash and the game's panel sleeps")
G.check(dash.x == 740 and dash.y + dash.height == 1440 and dash.width == 1080, "it stands in the middle, at the bottom of the screen")
G.check(near(dash.at.fuel, 0) and near(dash.at.volts, 0) and not drawn.dash_gear_P and not drawn.dash_key, "without the key everything rests")
G.check(not drawn.dash_digit_0, "nobody has counted the miles yet, so the counter is empty")
panel:setVisible(true)
draw()
G.check(not panel.shown, "when the game wakes its panel, it goes back to sleep")

local key = Layout.pickup.key
click(key[1] + 15, key[2])
G.check(car.keyIn and not calls.start, "a click on the lock puts the key in first")
snap = { kind = "pickup", miles = 84217.34, codes = {}, due = {}, used = {}, coolant = 170, oil = 40, lamps = { oil = false, temp = false, check = false } }
draw()
G.check(driver.sounds[1] == "VehicleInsertIgnitionKey", "with the sound of the key")
G.check(lit("belt") and lit("check") and lit("batt") and lit("door") and lit("wait"), "with the key, every light comes on")
draw(3)
G.check(not lit("belt") and not lit("check") and not lit("batt") and not lit("door"), "and goes out after a moment")
G.check(near(dash.at.fuel, 0.5) and near(dash.at.temp, 0.5) and dash.miles == "842173" and drawn.dash_gear_P, "gauges and miles are there")
click(key[1] - 15, key[2])
G.check(not car.keyIn and #driver.sounds == 1, "the left half takes the key out")
draw()
G.same(driver.sounds[2], "VehicleRemoveIgnitionKey", "with its sound")
car.keyIn = true
click(key[1] + 15, key[2])
G.check(calls.start, "the right half starts the engine")

car.runs, car.speed, car.turns = true, 80.4672, 3000
draw(0.1)
G.check(dash.at.tach > 0 and dash.at.tach < 0.5, "a needle swings, it doesn't jump")
draw(5)
G.check(near(dash.at.speed, 50 / 85) and near(dash.at.tach, 0.5) and drawn.dash_gear_3 and drawn.dash_mph_pickup, "50 mph at 3000 turns in third gear")
local function tach() return RVFRoadworthy.DashRead.needles(car, snap, Layout.semi, false).tach end
G.check(tach() < 0.45, "a semi's engine turns slower than the game says")
function RVFRoadPhysics_read() return { rpm = 1500, gear = 3 } end
G.check(near(tach(), 0.5), "unless our driving mod knows its real speed")
RVFRoadPhysics_read = nil
celsius = true
draw(5)
G.check(near(dash.at.speed, 80.4672 / 140) and drawn.dash_kmh_pickup and dash.miles == "355346", "in kilometers where the game is in Celsius")
Dash.options.units = 2
draw(5)
G.check(drawn.dash_mph_pickup, "unless miles are picked")
click(key[1], key[2])
G.check(calls.stop, "the lock turns a running engine off")

for name, box in pairs(Layout.pickup.buttons) do
    if name ~= "cruise" and name ~= "radio" then
        click(box[1] + 5, box[2] + 5)
        G.check(calls[name], "the button for " .. name .. " works")
    end
end
local cruise = Layout.pickup.buttons.cruise
click(cruise[1] + 5, cruise[2] + 5)
G.check(car.holds and car.regulated == 80, "cruise holds the speed of now")
draw()
G.check(dash.cruise == "50" and drawn.dash_digit_5, "and shows it")
click(cruise[1] + 5, cruise[2] + 5)
G.check(not car.holds, "and lets go again")
speedNow = 0
click(28 + 5, 72 + 5)
G.check(not calls.lights, "nothing works while the game is paused")
speedNow = 1
G.check(click(468, 130) and not calls.lights and not calls.start, "a click on a gauge does nothing")

car.open, car.charge, car.brakes, snap.due = true, 0.1, 10, { "oil" }
snap.lamps = { oil = true, temp = false, check = true }
RVFSeatBelts = { Client = { lampOn = function() return true end } }
draw(1)
G.check(lit("belt") and lit("check") and lit("batt") and lit("oil") and lit("brake") and lit("wrench") and lit("door") and not lit("temp"), "each light says what is wrong")
car.lit = true
draw()
G.check(near(drawn.dash_ink_pickup, Layout.pickup.night[1]), "with the headlights on, the numbers glow")
snap.lamps, snap.due, car.open, car.charge, car.brakes, RVFSeatBelts = nil, {}, false, 0.9, 90, nil
draw(1)
G.check(not lit("check") and not lit("oil") and not lit("belt") and not lit("door"), "no engine lights where another mod has the engine")

kind = "semi"
snap = { kind = "semi", miles = 5, codes = { { pid = 110, active = true } }, due = {}, used = {}, coolant = 220, oil = 50, front = 120, rear = 90, trailer = 100,
    parked = false, lowAir = false, lamps = { water = true, check = false, stop = true }, cold = { wait = 3 } }
driver.sits = false
draw()
G.check(not dash.up and panel.shown, "on foot again the game has its panel back")
driver.sits = true
draw()
local semi = Layout.semi
G.check(drawn.dash_base_semi and needles.dash_needle_air == 2 and near(dash.at.front, 0.8) and near(dash.at.rear, 0.6), "a semi has two air needles")
G.check(drawn.park_in and drawn.trailer_in and not drawn.dash_low_air, "and two knobs")
G.check(lit("temp") and lit("check") and lit("water") and not drawn.dash_icon_wait and not lit("oil"), "water in the fuel has its own light")
click(semi.park[1], semi.park[2])
G.same(parked, 1, "the yellow knob works the parking brake")
click(semi.trailer[1], semi.trailer[2])
G.same(parked, 1, "the red one only shows")
snap.parked, snap.lowAir, snap.front, snap.lamps.water = true, true, 40, false
draw()
G.check(drawn.dash_low_air and drawn.park_out and drawn.trailer_out and lit("brake"), "low air: lamp lit, knobs out, brake light on")
car.runs, car.keyIn = false, false
draw()
car.keyIn = true
draw()
draw(2.7)
G.check(lit("wait") and not lit("belt"), "a cold diesel asks to wait")
draw(1)
G.check(not lit("wait"), "until its air is warm")

kind, snap.kind = "coach", "coach"
TRV_TourCoach = { isCoach = function() return true end }
local own = true
function TRVEngine_ownEyes() return own end
panel.shown = false
draw()
G.check(not dash.up and not panel.shown, "in first person the coach has its own dash and no panel comes back")
own = false
draw()
G.check(dash.up and drawn.dash_base_bus, "from outside it has the bus dash")
Dash.options.on = false
draw()
G.check(not dash.up and panel.shown and not Dash.hides, "switched off, the game's panel is back")
Dash.options.on, ISUIHandler.allUIVisible = true, false
draw()
G.check(not dash.up, "nothing shows while the whole interface is hidden")
ISUIHandler.allUIVisible, Dash.options.size, own = true, 50, false
draw()
G.check(dash.width == 620 and dash.x == 970, "half the size stays in the middle")
kind = nil
driver.sits = false
draw()
driver.sits, snap = true, nil
draw()
G.check(drawn.dash_base_car and dash.up, "a car nobody services still has a dash")
local flash = "active"
RVFRoadworthy.Flash.isOn, RVFRoadworthy.Flash.lamp = function() return true end, function() return flash end
draw(1)
G.check(lit("check"), "the engine lamp flashes a live code")
flash = nil
draw()
G.check(not lit("check"), "and is dark in between")
local belts = 0
RVFSeatBelts = { Client = { drawLamp = function() belts = belts + 1 end } }
G.fire("OnGameStart")
RVFSeatBelts.Client.drawLamp()
G.same(belts, 0, "the seat belt mod's own lamp rests while our dash shows one")
Dash.hides = false
RVFSeatBelts.Client.drawLamp()
G.same(belts, 1, "without our dash it shows its own again")
G.finish()
