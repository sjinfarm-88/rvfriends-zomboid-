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

require "RVFRoadworthy/State"
local R = RVFRW
local Sensors, State = R.Sensors, R.State

local function rested(name)
    luck = 0.5
    local v, data = G.vehicle({ script = "Base." .. name }), {}
    local engine = { getCondition = function() return 100 end, getModData = function() return {} end }
    function v:getScript() return { getName = function() return name end } end
    function v:getModData() return data end
    function v:getPartById(id) return id == "Engine" and engine or id == "GasTank" and {} or nil end
    local state = State.of(v)
    for id in pairs(state.done) do state.done[id] = { miles = state.miles, engineHours = state.engineHours, at = hours } end
    for _, field in ipairs({ "altWorn", "starterWorn", "pumpWorn", "fuelPumpWorn", "fuelWater" }) do state[field] = 0 end
    state.beltGone, state.splitCoolant, state.radiatorLeak, state.coolantLevel, state.airInFuel = nil, nil, nil, 1, nil
    if state.front then state.front, state.rear = 110, 110 end
    return state
end
local function codes(state, running)
    State.readCodes(state, running ~= false, hours)
    local list = {}
    for _, code in ipairs(State.codeList(state, running ~= false, hours)) do list[#list + 1] = code.pid end
    return table.concat(list, " ")
end
local function someone(level, meter)
    return { getPerkLevel = function(_, perk) return perk == "Electricity" and level or 0 end,
        getInventory = function() return { containsTypeRecurse = function(_, type) return meter and type == "RVFRoadworthy.Multimeter" end } end }
end

for name, list in pairs({ CarNormal = { 14, 44, 45 }, SemiTruckBox = { 94, 102 } }) do
    local state = rested(name)
    G.same(state.badSensor, nil, name .. ": most are found with good sensors")
    G.same(codes(state), "", "and nothing to report")
    luck = 0.9999
    Sensors.drive(state, 5)
    G.same(state.badSensor, nil, "a short drive rarely breaks one")
    for i = 1, #list do
        state.badSensor, state.codes, luck = nil, {}, 0
        Sensors.drive(state, 5)
        G.same(state.badSensor, list[1], "with bad luck one goes")
        state.badSensor, state.codes = list[i], {}
        G.same(codes(state), tostring(list[i]), "it reports its own code, though the engine is fine")
        G.check(R.engineOf(state.kind).lamps(state, hours).check, "and lights the lamp")
        G.same(State.used(state, "sensor", hours), R.OVERDUE, "which makes work for an electrician")
    end
    for _, due in ipairs(State.due(state, hours)) do G.check(due.id ~= "sensor", "nobody is told on the list of what is due") end
    G.check(not Sensors.seen(someone(3, true)), "Electrical 3 can't tell a bad sensor")
    G.check(not Sensors.seen(someone(4, false)), "nor can 4 without a meter")
    G.check(Sensors.seen(someone(4, true)), "4 with a meter can")
    State.finish(state, "sensor", hours)
    G.same(state.badSensor, nil, "mended")
    G.same(codes(state), "", "and its code is gone for good")
    G.check(not R.engineOf(state.kind).lamps(state, hours).check, "with the lamp")
end

local old = rested("CarNormal")
old.noComputer = true
luck = 0
Sensors.found(old)
Sensors.drive(old, 1000000)
G.same(old.badSensor, nil, "a car without a computer has no sensor to fail")

G.finish()
