require "RVFRoadworthy/Schedule"
require "RVFRoadworthy/Engine"
require "RVFRoadworthy/Petrol"

local R = RVFRW
local Sensors = { FOUND_BAD = 0.06, MILES_BETWEEN = 120000 }
R.Sensors = Sensors

local WITH_SENSOR = { diesel = { 94, 102 }, petrol = { 14, 44, 45 } }

R.addService("sensor", "belts", {
    name = "Mend the bad sensor", icon = "Item_Wires_Multicolor", engine = true, exact = true, secret = true, on = {}, manual = "diesel",
    faulty = function(state) return state.badSensor ~= nil end,
    source = "by condition: the code comes back although the part it names is good",
    place = "engine", hours = { 0.3, 1 }, tools = { "RVFRoadworthy.Multimeter", "Screwdriver" },
    items = { { "Base.ElectricWire", 1 }, { "Base.ElectronicsScrap", 1 } }, skill = "Electricity", level = 4, xp = 10,
})

function Sensors.fail(state)
    local list = WITH_SENSOR[R.KINDS[state.kind].petrol and "petrol" or "diesel"]
    state.badSensor = list[1 + math.floor(ZombRandFloat(0, #list - 0.01))]
end

function Sensors.drive(state, miles)
    if state.badSensor or not R.engineOf(state.kind).hasComputer(state) then return end
    if ZombRandFloat(0, 1) < miles / Sensors.MILES_BETWEEN then Sensors.fail(state) end
end

function Sensors.found(state)
    if R.engineOf(state.kind).hasComputer(state) and ZombRandFloat(0, 1) < Sensors.FOUND_BAD then Sensors.fail(state) end
end

function Sensors.seen(player)
    return player:getPerkLevel(Perks.Electricity) >= R.SERVICES.sensor.level and player:getInventory():containsTypeRecurse(R.Salvage.METER)
end
