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
function getText(key, a) return key == "IGUI_RVFRoadworthy_UsedPart" and a .. ", used" or key end
function getTimestampMs() return 0 end
function isClient() return false end
function isServer() return false end
function addXp() end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
Fluid = {}
ISBaseTimedAction = { derive = function() return {} end, new = function(class, character) return setmetatable({ character = character }, { __index = class }) end }

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
RVFRW.Shop.around = function() return { items = {} } end
local R = RVFRW
local Salvage, Parts, State = R.Salvage, R.Parts, R.State
R.Server = { changed = function() end }

local things = {}
local bag = {}
local sent = 0
local function item(type, worn)
    local new = { type = type, data = { RVFWorn = worn } }
    function new:getFullType() return self.type end
    function new:getModData() return self.data end
    function new:getDisplayName() return self.name or type:gsub("^.*%.", "") end
    function new:setName(name) self.name = name end
    function new:setCustomName() end
    function new:getContainer() return bag end
    return new
end
instanceItem = item
function sendAddItemToContainer() sent = sent + 1 end
function sendRemoveItemFromContainer() sent = sent + 1 end
local function of(type)
    local list = {}
    for _, thing in ipairs(things) do if thing.type == type then list[#list + 1] = thing end end
    return list
end
function bag:getAllTypeRecurse(type) return G.list(of(type)) end
function bag:getFirstTypeRecurse(type) return of(type)[1] end
function bag:getItemCountRecurse(type) return type:find("^Base") and 1 or #of(type) end
function bag:containsTypeRecurse(type) return #of(type) > 0 end
function bag:getUsesTypeRecurse() return 99 end
function bag:AddItem(thing) things[#things + 1] = thing end
function bag:Remove(thing) for i, one in ipairs(things) do if one == thing then return table.remove(things, i) end end end

local dee = { level = 5 }
function dee:getInventory() return bag end
function dee:getPerkLevel() return self.level end
function dee:getVehicle() return nil end
function dee:DistToProper() return 3 end
function dee:getDescriptor() return { getForename = function() return "Dee" end } end

local function new(name)
    local v = { data = {} }
    function v:getScript() return { getName = function() return name end, getEngineForce = function() return 4000 end } end
    function v:getModData() return self.data end
    function v:getId() return name end
    function v:getSquare() return {} end
    local engine = { getCondition = function() return 90 end, setCondition = function() end }
    function v:getPartById(id) return id == "Engine" and engine or id == "GasTank" and {} or nil end
    function v:transmitPartCondition() end
    local state = State.of(v)
    for _, field in ipairs({ "altWorn", "starterWorn", "pumpWorn", "fuelPumpWorn" }) do state[field] = 0.4 end
    state.beltGone, state.splitCoolant, state.radiatorLeak, state.coolantLevel = nil, nil, nil, 1
    return v, state
end

local function work(vehicle, id) return RVFRWJob.new(RVFRWJob, dee, vehicle, id):complete() end
local function offered(state, id) return State.used(state, id, hours) ~= nil end

local wreck, old = new("CarNormal")
local mine, own = new("PickUpTruck")
for _, id in ipairs(Salvage.ORDER) do
    G.check(offered(old, Salvage.PARTS[id].take), "a car can give up its " .. id)
    G.check(R.Petrol.DONE[Salvage.PARTS[id].take] and R.Engine.DONE[Salvage.PARTS[id].take], "and taking it does something")
end

G.check(work(wreck, "takeAlternator"), "the alternator comes off")
local alternator = of("RVFRoadworthy.Alternator")[1]
G.same(Salvage.wear(alternator), 0.4, "as worn as it was")
G.same(alternator.name, "Alternator, used", "and says that it is used")
G.check(Parts.charging(old) == 0 and not offered(old, "takeAlternator") and not offered(old, "rebuildAlternator"), "the car no longer charges, and has none left to take or rebuild")
G.check(State.word(State.used(old, "alternator", hours)) == "due", "but asks for one")

own.altWorn = 0.6
G.check(work(mine, "alternator"), "it goes on another vehicle")
G.same(own.altWorn, 0.4, "which then has its wear")
G.same(#of("RVFRoadworthy.Alternator"), 1, "and gives its own back")
G.same(Salvage.wear(of("RVFRoadworthy.Alternator")[1]), 0.6, "with the wear that had")
work(wreck, "alternator")
G.check(old.altWorn == 0.6 and not Salvage.gone(old, "alternator") and #of("RVFRoadworthy.Alternator") == 0, "an empty place gives nothing back")

own.altWorn = 0.95
things = { item("RVFRoadworthy.Alternator", 0.5), item("RVFRoadworthy.Alternator"), item("RVFRoadworthy.Alternator", 0.1) }
work(mine, "alternator")
G.check(own.altWorn == 0 and #things == 2, "the best one in the bag goes on, and a dead one is thrown away")

things = {}
work(wreck, "takeStarter")
luck = 0.999
G.check(not Parts.cranks(old), "without a starter the key does nothing")
G.check(not offered(old, "tapStarter"), "and there is nothing to tap")
luck = 0.5
work(wreck, "takeFuelPump")
G.check(R.Petrol.stalls(old, 1, hours), "without a fuel pump the engine dies")
work(wreck, "takeRadiator")
G.check(old.coolantLevel == 0 and old.radiatorLeak and not offered(old, "radiatorSolder") and not offered(old, "topUp"), "an open system holds no coolant and can't be soldered or filled")
G.same(Salvage.wear(of("RVFRoadworthy.Radiator")[1]), nil, "a radiator has no wear to speak of")
work(wreck, "takeWaterPump")
G.check(Parts.seized(old), "without a water pump nothing turns the coolant")
work(wreck, "radiator")
G.same(old.coolantLevel, 0, "a radiator alone doesn't make the system tight")
work(wreck, "waterPump")
G.check(old.coolantLevel == 1 and old.pumpWorn == 0.4 and not old.radiatorLeak, "with the pump back it holds")
local _, leaking = new("Van")
leaking.radiatorLeak = true
G.check(not offered(leaking, "takeRadiator"), "a leaking radiator isn't worth taking")

local without = Salvage.leaves(old)
G.check(without.starter and without.fuelPump and not without.alternator, "an engine leaves without what was taken off it")
local _, other = new("SUV")
Salvage.arrives(other, without)
G.check(Salvage.gone(other, "starter") and other.starterWorn == 1 and not Salvage.gone(other, "alternator"), "and lacks it wherever it goes")
Salvage.arrives(other, nil)
G.check(not Salvage.gone(other, "starter"), "a whole engine brings everything")

G.same(string.format("%.1f %.1f", Salvage.volts("alternator", 0.3), Salvage.volts("alternator", 1)), "14.2 12.2", "a meter tells a good alternator from a dead one")
G.check(not Salvage.hasMeter(dee), "without a meter there is no reading")
things = { item(Salvage.METER) }
G.check(Salvage.hasMeter(dee), "with one there is")
dee.level = 1
G.check(not Salvage.hasMeter(dee), "for somebody who can read it")
G.check(sent > 0, "other players hear about every part that changes hands")
G.finish()
