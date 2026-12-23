local G = dofile("tools/lua-tests/game.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(MOD .. "shared/" .. name .. ".lua")
end

local hours, luck = 1000, 0.5
function ZombRandFloat(low, high) return low + (high - low) * luck end
function getGameTime() return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end,
    getYear = function() return 1993 end, getMonth = function() return 0 end, getDayPlusOne = function() return 9 end } end
function getClimateManager() return { getTemperature = function() return 20 end, isRaining = function() return false end } end
function getText(key) return key end
function getTexture(name) return name end
function getTimestampMs() return 0 end
function isClient() return false end
function isServer() return false end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
SandboxVars = { RVFRoadworthy = { Cold = 2 } }
ISTimedActionQueue = { add = function() end }
ISBaseTimedAction = {}
function ISBaseTimedAction:derive() return setmetatable({}, { __index = self }) end
ISStartVehicleEngine = { complete = function(self)
    self.character:getVehicle().phase = "starting"
    return true
end }

require "RVFRoadworthy/State"
require "RVFRoadworthy/ColdStart"
local R = RVFRoadworthy
local Parts, State = R.Parts, R.State

local function new(name)
    local v = G.vehicle({ script = "Base." .. name })
    v.charge, v.data = 1, {}
    function v:getScript() return { getName = function() return name end } end
    function v:getModData() return self.data end
    function v:getX() return 0 end
    function v:getY() return 0 end
    function v:getZ() return 0 end
    function v:getId() return name end
    function v:getBatteryCharge() return self.charge end
    function v:getEngineQuality() return 100 end
    function v:isEngineStarted() return self.phase ~= nil end
    function v:isEngineRunning() return self.phase == "running" end
    function v:isEngineWorking() return true end
    function v:engineDoStartingFailed() self.phase = nil end
    local parts = { Engine = { getCondition = function() return 100 end, getModData = function() return {} end }, GasTank = {} }
    function v:getPartById(id) return parts[id] end
    local state = State.of(v)
    for _, field in ipairs({ "altWorn", "starterWorn", "pumpWorn", "fuelPumpWorn" }) do state[field] = 0 end
    state.beltGone, state.splitCoolant, state.radiatorLeak, state.coolantLevel = nil, nil, nil, 1
    return v, state
end

local car, sedan = new("CarNormal")
local semi, truck = new("SemiTruckBox")
local army, m35 = new("78amgeneralM35A2")
G.check(sedan.kind == "car" and truck.kind == "semi" and m35.kind == "armytruck", "a car, a semi and an army truck")

G.check(Parts.charging(sedan) == 1 and Parts.battery(sedan, 0.8, 30) == 0.8, "a good alternator leaves the battery alone")
sedan.altWorn = 0.9
G.check(not Parts.short(sedan), "a tired one still covers what the engine needs")
sedan.altWorn = 1
G.check(math.abs(Parts.battery(sedan, 1, 22.5) - 0.4775) < 0.001, "a dead one empties half the battery in about 22 minutes")
G.check(Parts.battery(sedan, 1, 30, true) < 0.001, "with the lights on it is flat within 30")
G.check(not Parts.goesDark(sedan, 0.5) and Parts.goesDark(sedan, 0), "the engine goes out when the battery is empty")
m35.altWorn = 1
G.check(not Parts.goesDark(m35, 0), "an army truck runs on without it")
truck.altWorn = 1
truck.codes, luck = {}, 0.5
State.readCodes(truck, true, hours)
G.same(truck.codes["168"], hours, "a semi's computer notes the low voltage")

R.Server = { step = function(vehicle) return State.of(vehicle) end, changed = function() end }
local function turnKey(vehicle)
    vehicle.phase = nil
    ISStartVehicleEngine.complete({ character = { getVehicle = function() return vehicle end } })
    return vehicle.phase ~= nil
end
G.check(turnKey(car), "a car with a good starter starts")
sedan.starterWorn = 1
G.check(not turnKey(car) and sedan.starterStuck and sedan.clicks == 1, "a dead starter only clicks")
G.check(State.used(sedan, "tapStarter", hours) == R.OVERDUE, "then it can be tapped")
State.finish(sedan, "tapStarter", hours)
G.check(turnKey(car) and not turnKey(car), "which is good for exactly one start")
State.finish(sedan, "starter", hours)
G.check(turnKey(car) and State.used(sedan, "tapStarter", hours) == nil, "a new one ends it")
truck.starterWorn = 1
G.check(not turnKey(semi), "a semi's starter wears out too")

sedan.radiatorLeak = true
R.Petrol.step(sedan, true, 15, 70, hours)
G.check(math.abs(sedan.coolantLevel - 0.5) < 0.01, "a leaking radiator is half empty after 15 minutes")
G.check(State.used(sedan, "radiator", hours) and State.used(sedan, "radiatorSolder", hours) and State.used(sedan, "topUp", hours) == R.OVERDUE, "it can be replaced, soldered or topped up")
State.finish(sedan, "topUp", hours)
G.check(sedan.coolantLevel == 1 and sedan.radiatorLeak, "topping up does not mend it")
State.finish(sedan, "radiatorSolder", hours)
G.check(not sedan.radiatorLeak and State.used(sedan, "topUp", hours) == nil, "solder does")
sedan.pumpWorn, sedan.heat = 1, 190
R.Petrol.step(sedan, true, 30, 70, hours)
G.check(sedan.heat > R.Engine.DAMAGE, "with a seized water pump the engine overheats")
State.finish(sedan, "waterPump", hours)

local strong = R.Petrol.power(sedan, hours)
sedan.fuelPumpWorn = 0.99
G.check(R.Petrol.power(sedan, hours) < strong * 0.6, "a tired fuel pump costs power")
sedan.fuelPumpWorn = 1
G.check(R.Petrol.stalls(sedan, 1, hours), "a dead one stops the engine")
G.same(State.used(truck, "fuelPump", hours), nil, "a semi has no such pump")

luck = 0.99
for _, field in ipairs({ "altWorn", "starterWorn", "pumpWorn", "fuelPumpWorn" }) do sedan[field] = 0 end
State.drive(sedan, 57500, hours)
G.check(math.abs(sedan.altWorn - 0.5) < 0.001 and sedan.starterWorn > 0.4, "57,500 miles take half of an alternator's life")
Parts.cameWith(sedan, 57500)
G.check(math.abs(sedan.pumpWorn - 0.5) < 0.001, "an engine from elsewhere brings its own wear")

for _, id in ipairs({ "alternator", "starter", "waterPump", "fuelPump", "radiator", "radiatorSolder", "tapStarter", "topUp", "rebuildAlternator", "rebuildStarter" }) do
    local listed = false
    for _, other in ipairs(R.SERVICE_ORDER) do listed = listed or other == id end
    G.check(listed and R.Engine.DONE[id] and R.Petrol.DONE[id], id .. " is on the list and does something")
end
G.finish()
