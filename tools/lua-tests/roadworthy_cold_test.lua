local G = dofile("tools/lua-tests/game.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(MOD .. "shared/" .. name .. ".lua")
end

local hours, luck, celsius, ms = 1000, 0.5, 20, 0
function ZombRandFloat(low, high) return low + (high - low) * luck end
function getGameTime() return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end,
    getYear = function() return 1993 end, getMonth = function() return 0 end, getDayPlusOne = function() return 9 end } end
function getClimateManager() return { getTemperature = function() return celsius end, isRaining = function() return false end } end
function getText(key) return key end
function getTexture(name) return name end
function getTimestampMs() return ms end
function isClient() return false end
function isServer() return false end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
SandboxVars = { RVFRoadworthy = { Cold = 2 } }
local queue = {}
ISTimedActionQueue = { add = function(action) queue[#queue + 1] = action end, clear = function() queue = {} end }
ISBaseTimedAction = { stop = function() end, perform = function() end }
function ISBaseTimedAction:derive() return setmetatable({}, { __index = self }) end
function ISBaseTimedAction.new(class, character) return setmetatable({ character = character }, { __index = class }) end
ISStartVehicleEngine = { complete = function(self)
    self.character:getVehicle().phase = "starting"
    return true
end }

local power = {}
function getCell()
    return { getGridSquare = function(_, x, y, z)
        return { getRoom = function() return nil end, getX = function() return x end, getY = function() return y end, getZ = function() return z end,
            getGenerator = function() return power.x == x and power.y == y and { isActivated = function() return power.on end } or nil end }
    end }
end

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
require "RVFRoadworthy/ColdStart"
local R = RVFRoadworthy
local Cold, State, Engine = R.Cold, R.State, R.Engine

local function new(name)
    local v = G.vehicle({ script = "Base." .. name })
    v.x, v.charge, v.condition, v.data = 0, 1, 100, {}
    function v:getScript() return { getName = function() return name end } end
    function v:getModData() return self.data end
    function v:getX() return self.x end
    function v:getY() return 0 end
    function v:getZ() return 0 end
    function v:getId() return name end
    function v:getBatteryCharge() return self.charge end
    function v:getEngineQuality() return 100 end
    function v:isEngineStarted() return self.phase ~= nil end
    function v:isEngineRunning() return self.phase == "running" end
    function v:isEngineWorking() return true end
    function v:engineDoStartingFailed() self.phase = nil end
    function v:engineDoStartingSuccess() self.phase = "running" end
    local parts = {
        Engine = { data = {}, getModData = function(self) return self.data end, getCondition = function() return v.condition end },
        GasTank = {},
        Battery = { getInventoryItem = function() return {
            setUsedDelta = function(_, left) v.charge = left end, getCurrentUsesFloat = function() return v.charge end } end },
    }
    function v:getPartById(id) return parts[id] end
    function v:transmitPartModData() end
    function v:transmitPartUsedDelta() end
    v.engine = parts.Engine
    return v, State.of(v)
end

local function weather(state, fahrenheit)
    celsius = (fahrenheit - 32) * 5 / 9
    state.outside, state.heat = fahrenheit, fahrenheit
end

local function near(a, b, what) G.check(math.abs(a - b) < 0.011, what .. " (" .. tostring(a) .. ")") end

local semi, truck = new("SemiTruckBox")
local coach, tour = new("TRV_TourCoach")
local car, sedan = new("CarNormal")
G.check(not Cold.feels(sedan), "gasoline cars keep the game's own rule")
weather(truck, 40)
weather(tour, 40)
G.check(not Cold.soaked(truck) and Cold.odds(truck, 1, 100) == 1 and Cold.wait(tour) == 0, "nothing at all above freezing")

weather(tour, 10)
G.check(Cold.wait(tour) > 1 and Cold.wait(tour) <= 3, "the coach asks to wait between one and three seconds")
near(Cold.odds(tour, 1, 100), 1, "and then always starts")
weather(truck, 25)
near(Cold.odds(truck, 1, 100), 1, "a semi needs no help down to 20 F")
weather(truck, 15)
G.same(select(2, Cold.odds(truck, 1, 100)), "aid", "below that it wants a warmer or starting fluid")
near(Cold.odds(truck, 1, 100), 0.35, "without them one try in three works")

local function turnKey(vehicle)
    vehicle.phase = nil
    ISStartVehicleEngine.complete({ character = { getVehicle = function() return vehicle end } })
    return vehicle.phase ~= nil
end
R.Server = { step = function(vehicle) return State.of(vehicle) end, changed = function() end }
luck = 0.9
G.check(not turnKey(semi) and truck.coldTry.why == "aid" and semi.charge < 1, "a bad try fails, says why and costs some battery")
State.finish(truck, "fluidHolder", hours)
G.check(turnKey(semi) and truck.shots == Cold.SHOTS - 1, "with a can in the holder it starts and takes one shot")
truck.shots, truck.heat = nil, 130
G.check(turnKey(semi), "a warm engine always starts")
G.check(semi.engine.data.temperature == 60, "and has warm air for the cab at once")

weather(truck, 25)
semi.charge = 0.25
G.same(select(2, Cold.odds(truck, 0.25, 100)), "battery", "a weak battery is to blame")
semi.charge = 1
G.same(select(2, Cold.odds(truck, 1, 20)), "engine", "or a worn out engine")
G.check(turnKey(car) and car.phase == "starting", "a car starts by the game's rule")

weather(tour, 10)
G.check(Cold.OFFERS.sprayFluid(tour), "starting fluid can be sprayed where it must not be")
State.finish(tour, "sprayFluid", hours)
tour.engineWear = 0
G.check(not turnKey(coach) and tour.coldTry.why == "blast" and tour.engineWear == Cold.BLAST and not tour.sprayed, "and that damages the engine")
G.check(turnKey(coach), "once")

weather(truck, 10)
truck.additive, truck.waxed = nil, nil
for _ = 1, 12 do Cold.step(truck, true, 5, 0.3, 200, 400) end
G.check(Cold.clogged(truck) and Engine.power(truck, hours) < 0.75 and Engine.lamps(truck, hours).check, "untreated diesel turns to wax in an hour or two")
G.check(Cold.OFFERS.treatFuel(truck) == false and State.used(truck, "clearWax", hours) == R.OVERDUE, "then the sheet asks to clear it")
State.finish(truck, "clearWax", hours)
G.check(not Cold.clogged(truck) and Cold.treated(truck) == 1, "two bottles and a filter cure it")
for _ = 1, 30 do Cold.step(truck, true, 5, 0.3, 200, 400) end
G.check(not truck.waxed, "treated fuel stays liquid")
Cold.step(truck, true, 5, 0.3, 400, 400)
near(Cold.treated(truck), 1, "one bottle is enough for a full tank")
Cold.step(truck, true, 5, 0.3, 100, 400)
Cold.step(truck, true, 5, 0.3, 400, 400)
near(Cold.treated(truck), 0.25, "filling up later thins it")
truck.waxed = 0.8
weather(truck, 45)
for _ = 1, 12 do Cold.step(truck, false, 5, 0, 400, 400) end
G.same(truck.waxed, nil, "above freezing wax melts by itself")

weather(truck, 10)
truck.engineWear, truck.waxed = 0, nil
Cold.treat(truck)
Cold.step(truck, true, 5, 0.3, 400, 400)
G.check(truck.engineWear == 0 and Cold.power(truck) < 0.81, "a cold engine pulls less and gentle driving does it no harm")
Cold.step(truck, true, 5, 1, 400, 400)
G.check(truck.engineWear > 0 and truck.engineWear < 1, "flooring it does a little")
truck.heat = 150
Cold.step(truck, true, 5, 1, 400, 400)
near(Cold.power(truck), 1, "at 140 F all is well")

weather(truck, 5)
Cold.step(truck, false, 5, 0, 400, 400)
truck.warmer = true
G.same(Cold.outlet(semi), nil, "no power, no plug")
power = { x = 5, y = 3, on = true }
G.check(Cold.OFFERS.plugIn(truck), "a fitted warmer can be plugged in")
Cold.plugIn(truck, semi)
local function parked(minutes)
    for _ = 1, minutes / 5 do
        Cold.checkCord(truck, semi, false)
        Engine.step(truck, false, 5, 5, hours)
    end
end
parked(120)
G.check(truck.warmerOn and truck.heat >= Cold.WARM, "two hours on the plug warm the engine (" .. math.floor(truck.heat) .. ")")
near(Cold.odds(truck, 1, 100), 1, "and it starts as in summer")
power.on = false
Cold.checkCord(truck, semi, false)
G.check(not truck.warmerOn and truck.pluggedIn, "without power it cools down, still plugged in")
semi.x = 30
Cold.checkCord(truck, semi, false)
G.same(truck.pluggedIn, nil, "driving off pulls the cord")
semi.x = 0

SandboxVars.RVFRoadworthy.Cold = 3
weather(truck, 28)
G.check(Cold.wantsFluid(truck), "Harsh feels ten degrees colder")
SandboxVars.RVFRoadworthy.Cold = 1
G.check(not Cold.soaked(truck) and Cold.view(truck) == nil, "Off is off")
SandboxVars.RVFRoadworthy.Cold = 2

-- The driver's side
local said, sounds, slices, started, dieselPump = {}, {}, {}, nil, true
HaloTextHelper = { addBadText = function(_, text) said[#said + 1] = text end }
local ring = { isReallyVisible = function() return false end, addSlice = function(_, text) slices[text] = true end }
function getPlayerRadialMenu() return ring end
ISVehicleMenu = { onStartEngine = function() started = #queue end, showRadialMenuOutside = function() end, FillPartMenu = function() end,
    getVehicleToInteractWith = function() return coach end }
ISVehiclePartMenu = { getNearbyFuelPump = function() return dieselPump end, onPumpGasoline = function() end }
local snap = { cold = { wait = 2 } }
local jobs = {}
R.Client = { of = function() return snap end }
R.Fuel.as = function(_, work, ...) return work(...) end
R.Menu = { jobs = function() return jobs end, jobName = function(id) return id end, start = function() end }
dofile(MOD .. "client/RVFRoadworthy_Winter.lua")
local driver = { getPlayerNum = function() return 0 end }
function driver:getVehicle() return self.sits end
function driver:getInventory() return { haveThisKeyId = function() return false end } end
function getSpecificPlayer() return driver end
function coach:isDriver() return true end
function coach:isKeysInIgnition() return self.key == true end
function coach:isHotwired() return false end
function coach:getKeyId() return 1 end
function coach:playSound(name) sounds[#sounds + 1] = name end
driver.sits, coach.phase = coach, nil
ISVehicleMenu.onStartEngine(driver)
G.check(#queue == 0 and started == 0, "without a key nobody waits")
coach.key = true
ISVehicleMenu.onStartEngine(driver)
G.check(#queue == 1 and queue[1].maxTime == 100 and started == 1, "with it the wait comes first, two seconds long")
G.same(rawget(RVFRoadworthyWait, "complete"), nil, "the wait stays on this side, so a server never hears of it")
queue[1]:start()
G.same(R.Client.warmsIntake, coach, "its light is on")
queue[1]:perform()
G.same(R.Client.warmsIntake, nil, "and goes out")
R.Dash = { secondsOfPower = function() return 1.5 end }
ISVehicleMenu.onStartEngine(driver)
G.same(queue[2].maxTime, 25, "time with the key turned counts")

R.Winter.tick()
snap.cold.try = { why = "plugs", n = 1 }
R.Winter.tick()
R.Winter.tick()
G.check(#said == 1 and said[1]:find("Cold_plugs"), "a failed start is explained once")
snap.cold.try = { why = "blast", n = 2 }
R.Winter.tick()
G.same(sounds[1], "GeneratorBackfire", "a blast is heard")
snap.cold.clogged = true
R.Winter.tick()
R.Winter.tick()
G.same(#said, 3, "wax is told once")

driver.sits = nil
ISVehicleMenu.showRadialMenuOutside(driver)
G.check(not slices.plugIn, "no slice while there is nothing to plug in")
jobs = { { id = "plugIn", enabled = true }, { id = "treatFuel", enabled = true } }
ISVehicleMenu.showRadialMenuOutside(driver)
G.check(slices.plugIn, "outside, the ring offers to plug in the warmer")
local tank = coach:getPartById("GasTank")
function tank:getContainerContentAmount() return 10 end
function tank:getContainerCapacity() return 100 end
ISVehicleMenu.FillPartMenu(0, nil, ring, coach)
G.check(slices.IGUI_RVFRoadworthy_FillAndTreat, "at a diesel pump one pick fills up and treats")
G.finish()
