local G = dofile("tools/lua-tests/game.lua")

local SHARED = "mods/Vehicles/RVFRoadworthy/42/media/lua/shared/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(SHARED .. name .. ".lua")
end

local hours, ms = 1000, 0
function ZombRandFloat(low, high) return low + (high - low) * 0.5 end
function getTimestampMs() return ms end
function getGameTime()
    return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end,
        getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return 9 end }
end
function getText(key, a) return key == "IGUI_RVFRoadworthy_EngineItem" and a .. " engine" or key end
function getClimateManager() return { isRaining = function() return false end } end
function getItemNameFromFullType(type) return type end
function addXp(_, _, xp) G.xp = (G.xp or 0) + xp end
Perks = { Mechanics = { getName = function() return "Mechanics" end }, Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
Fluid = {}
ISBaseTimedAction = { derive = function() return {} end, new = function(class, character)
    return setmetatable({ character = character }, { __index = class })
end }

local squares, wall = {}, nil
local nextId = 0
local function newItem(type)
    nextId = nextId + 1
    local item = { id = nextId, type = type, data = {}, turn = 0, weight = 1 }
    function item:getID() return self.id end
    function item:getFullType() return self.type end
    function item:getModData() return self.data end
    function item:setName(name) self.name = name end
    function item:setCustomName() end
    function item:setWorldStaticModel(model) self.model = model end
    function item:setWorldScale(scale) self.scale = scale end
    function item:setCondition(condition) self.condition = condition end
    function item:setWeight() end
    function item:setCustomWeight() end
    function item:setActualWeight(weight) self.weight = weight end
    function item:getActualWeight() return self.weight end
    function item:setWorldXRotation() end
    function item:setWorldYRotation() end
    function item:setWorldZRotation(turn) self.turn = turn end
    function item:getWorldZRotation() return self.turn end
    function item:getWorldItem() return self.object end
    function item:setWorldItem(object) self.object = object end
    function item:getContainer() return self.holder end
    function item:UseAndSync() end
    return item
end
instanceItem = newItem

function G.cell:getGridSquare(x, y, z)
    local key = x .. "," .. y .. "," .. z
    if squares[key] then return squares[key] end
    local square = { objects = {} }
    squares[key] = square
    function square:getWorldObjects() return G.list(self.objects) end
    function square:getZ() return z end
    function square:isFree() return not (wall and wall(x, y)) end
    function square:transmitRemoveItemFromSquare(object)
        for i, one in ipairs(self.objects) do if one == object then table.remove(self.objects, i) return end end
        error("removed twice")
    end
    function square:AddWorldInventoryItem(item, dx, dy, height)
        if dx == 0 or dy == 0 then error("the game picks a random place for this") end
        local object = { item = item, x = x + dx, y = y + dy, height = height, square = self }
        function object:getItem() return self.item end
        function object:getSquare() return self.square end
        function object:setSquare(to) self.square = to end
        function object:getWorldPosX() return self.square and self.x or error("a lifted thing has no place") end
        function object:getWorldPosY() return self.square and self.y or error("a lifted thing has no place") end
        function object:setIgnoreRemoveSandbox() end
        function object:transmitCompleteItemToClients() self.sent = true end
        function object:removeFromWorld() end
        function object:removeFromSquare() end
        self.objects[#self.objects + 1], item.object = object, object
    end
    return square
end

local function bag(capacity)
    local c = { items = {} }
    function c:AddItem(item) self.items[#self.items + 1], item.holder = item, self end
    function c:Remove(item)
        for i, one in ipairs(self.items) do if one == item then table.remove(self.items, i) return end end
        error("not in here")
    end
    function c:getAllTypeRecurse(type)
        local list = {}
        for _, item in ipairs(self.items) do if item.type == type then list[#list + 1] = item end end
        return G.list(list)
    end
    function c:getFirstTypeRecurse(type) return self:getAllTypeRecurse(type):get(0) end
    function c:getItemCountRecurse(type) return self:getAllTypeRecurse(type):size() end
    function c:getUsesTypeRecurse() return 100 end
    function c:getCapacity() return capacity end
    function c:getCapacityWeight()
        local sum = 0
        for _, item in ipairs(self.items) do sum = sum + item.weight end
        return sum
    end
    return c
end
function sendRemoveItemFromContainer() end
function sendAddItemToContainer() end

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
require "RVFRoadworthy/HoistJob"
RVFRW.Shop.around = function() return { items = {} } end
local R = RVFRW
local State, Swap, Hoist, Jobs = R.State, R.Swap, R.Hoist, R.Jobs

RVFVehicles = {
    engines = { i4_23 = { fuel = "gasoline", name = "2.3 four", kg = 181 }, v6_30 = { fuel = "gasoline", name = "3.0 V6", kg = 160 },
        v6_40 = { fuel = "gasoline", name = "4.0 V6", kg = 170 }, v8_50 = { fuel = "gasoline", name = "5.0 V8", kg = 209 },
        d4_39 = { fuel = "diesel", name = "3.9 diesel four", kg = 365 }, d8_73 = { fuel = "diesel", name = "7.3 diesel V8", kg = 465 } },
    factoryEngine = function(vehicle) return vehicle.ours and "i4_23" or nil end,
    refresh = function() end,
}

local function car(script, x, y, force, bed)
    local v = G.vehicle({ script = "Base." .. script, x = x, y = y })
    v.ours = script:find("^RVF_") ~= nil
    function v:getScript() return { getName = function() return script end, getEngineForce = function() return force or 4000 end } end
    function v:getZ() return 0 end
    function v:getId() return x * 1000 + y end
    function v:getAreaCenter() return { getX = function() return x end, getY = function() return y - 2.3 end } end
    v.block = { condition = 70, getCondition = function(self) return self.condition end, setCondition = function(self, c) self.condition = c end, getItemContainer = function() end }
    local trunk = bed and { getItemContainer = function() return bed end }
    v.parts = { v.block, trunk }
    function v:getPartById(id) return (id == "Engine" or id == "GasTank") and self.block or nil end
    function v:transmitPartCondition() end
    function v:getSquare() return G.cell:getGridSquare(math.floor(x), math.floor(y), 0) end
    G.vehicles[#G.vehicles + 1] = v
    return v
end

local mechanic = { level = 5, bag = bag(50) }
function mechanic:getInventory() return self.bag end
function mechanic:getPerkLevel() return self.level end
function mechanic:DistToProper() return 3 end
function mechanic:getVehicle() end
function mechanic:getDescriptor() return { getForename = function() return "Sam" end } end
function mechanic:isTimedActionInstant() return false end
function mechanic:isRecipeActuallyKnown() return true end
local function give(...) for _, type in ipairs({ ... }) do mechanic.bag:AddItem(newItem(type)) end end
give("Base.Wrench", "Base.Ratchet", "Base.Screwdriver", "Base.Bucket", "Base.NutsBolts", "Base.NutsBolts", "Base.RubberHose", "RVFRoadworthy.Coolant")
R.Server = { changed = function() end }

local function wait() ms = ms + 1000 end

local function look(vehicle) wait() return Hoist.lookBy(vehicle) end

local function round(x) return math.floor(x * 100 + 0.5) / 100 end

local wants = { { "SmallCar", 3600, "car", "i4_23" }, { "CarNormal", 4000, "car", "v6_30" }, { "CarLightsPolice", 4800, "car", "v8_50" },
    { "SportsCar", 5700, "car", "v8_50" }, { "PickUpTruck", 4000, "pickup", "v8_50" }, { "OffRoad", 4400, "pickup", "v6_40" }, { "SUV", 4400, "pickup", "v6_40" },
    { "Van", 4000, "van", "v8_50" }, { "StepVanMail", 4000, "dieselvan", "d4_39" }, { "VanAmbulance", 4900, "dieselvan", "d8_73" } }
local wrong = {}
for i, want in ipairs(wants) do
    local v = car(want[1], 500 + i * 20, 500, want[2])
    if R.kindOf(v) ~= want[3] or State.of(v).donor ~= want[4] then wrong[#wrong + 1] = want[1] .. " " .. tostring(R.kindOf(v)) .. " " .. tostring(State.of(v).donor) end
end
G.same(table.concat(wrong, ", "), "", "each of the game's vehicles gives the engine such a vehicle would have")
G.check(State.of(car("VanAmbulance", 900, 500)).noTurbo and State.used(State.of(G.vehicles[#G.vehicles]), "ignition", hours) == nil, "an ambulance is looked after as a diesel")
G.same(State.of(car("SemiTruck", 940, 500)).donor, false, "a semi's engine is too much for this hoist")

local ambulance, bed = car("VanAmbulance", 100.5, 100.5), bag(110)
local state = State.of(ambulance)
state.miles = 80000
G.same(Hoist.missing(ambulance, R.SERVICES.pullEngine), "NoHoist", "no engine comes out without a hoist")
local crane = newItem(Hoist.ITEM)
G.cell:getGridSquare(104, 100, 0):AddWorldInventoryItem(crane, 0.2, 0.2, 0)
wait()
G.same(Jobs.hoistMissing(ambulance, "pullEngine"), nil, "one that stands near will do")
G.check(State.used(state, "pullEngine", hours) == 0 and State.used(state, "refitEngine", hours) == nil, "the engine can be pulled")

local function finish(vehicle, id)
    wait()
    local job = RVFRWJob:new(mechanic, vehicle, id)
    G.check(job:isValid(), id .. " can start")
    return job:complete()
end
G.check(finish(ambulance, "pullEngine"), "and is")
G.check(ambulance.block.condition == 0 and Swap.isOut(state) and State.used(state, "engineOil", hours) == nil, "the van has no engine now, and no oil to change")
local seen = look(ambulance)
local engine = seen.engines[1]
G.check(#seen.engines == 1 and engine.on == "hoist" and engine.engine.id == "d8_73" and engine.engine.miles == 80000 and engine.engine.condition == 70, "it hangs on the hoist with its miles and wear")
G.same(engine.item.name .. " " .. engine.item.model .. " " .. engine.item.weight, "7.3 diesel V8 engine Base.RVF_Ranger91_d8_73_loose 93", "under its own name, looks and weight")
G.same(round(crane.object.x) .. " " .. round(crane.object.y) .. " " .. crane.turn, "100.5 97.14 180", "the hoist has rolled up to the nose and faces it")
G.same(round(engine.object.x) .. " " .. round(engine.object.y) .. " " .. math.floor(engine.item.turn + 0.5) % 360, "100.5 97.78 0", "with the block under its hook, front end forward and the gearbox towards the truck")
G.check(engine.object.height * 2.44949 > 0.4 and engine.object.height * 2.44949 < 0.6, "in the air")
local unhooked = {}
for _, id in ipairs({ "i4_23", "v6_29", "v6_30", "v6_40", "v8_50", "d4_39", "d8_73" }) do
    if not Hoist.LIFTED_AT[id] then unhooked[#unhooked + 1] = id end
end
G.same(table.concat(unhooked, " "), "", "every engine has its lifting eyes")
G.check(Hoist.stuck(engine.item) and Hoist.stuck(crane) and not Hoist.stuck(newItem(Hoist.ITEM)), "nobody pockets an engine, or a hoist with one on it")
G.same(Hoist.missing(ambulance, R.SERVICES.pullEngine), "HoistBusy", "one engine at a time")

local function handle(work, entry)
    wait()
    local at = entry.object or { getWorldPosX = function() return entry.vehicle:getX() end, getWorldPosY = function() return entry.vehicle:getY() end }
    local job = RVFRWEngineJob:new(mechanic, work, entry.item:getID(), at:getWorldPosX(), at:getWorldPosY(), 0)
    return job:isValid() and job:complete()
end
G.same(handle("load", engine), false, "it can't be loaded with no truck there")
G.check(handle("down", engine), "it can be set down")
seen = look(ambulance)
engine = seen.engines[1]
G.check(engine.on == "pallet" and #seen.pallets == 1 and round(math.abs(engine.object.x - 100.5)) == 1.3 and Hoist.stuck(seen.pallets[1].item) and not Hoist.stuck(crane), "on a pallet beside the hoist, which is free again")
G.same(seen.pallets[1].object.x == engine.object.x and seen.pallets[1].object.y == engine.object.y, true, "in the middle of it")

local pickup = car("PickUpTruck", 104.5, 97.5, 4000, bed)
G.check(handle("lift", look(ambulance).engines[1]) and #look(ambulance).pallets == 0, "back on the hook the pallet is gone")
bed:AddItem({ weight = 30, getFullType = function() return "Base.Log" end })
G.same(handle("load", look(ambulance).engines[1]), false, "a bed that is too full can't take it")
bed.items = {}
G.check(handle("load", look(ambulance).engines[1]) and #bed.items == 1 and bed:getCapacityWeight() == 93, "an empty one can")
seen = look(ambulance)
G.check(#seen.engines == 1 and seen.engines[1].on == "bed" and seen.engines[1].vehicle == pickup and Hoist.offers("lift", seen.engines[1]) and not Hoist.offers("down", seen.engines[1]), "there it waits for a hoist")

local ranger = car("RVF_Ranger91_Long2WD", 96.5, 100.5)
local swap = State.of(ranger)
G.same(swap.donor, false, "the Ranger has a swap plan instead")
Swap.plan(swap, ranger, "d8_73")
G.same(Jobs.hoistMissing(ranger, "swap_d8_out"), nil, "its engine can come out")
G.check(finish(ranger, "swap_d8_out") and swap.swap.done.out and not swap.swap.old, "and does")
seen = look(ranger)
G.check(#seen.engines == 2 and Hoist.wanted(seen, "i4_23").on == "hoist", "the old four hangs on the hoist")
G.same(Hoist.missing(ranger, R.SERVICES.swap_d8_fit, "d8_73"), "HoistBusy", "it has to go before the diesel can come")
G.same(Hoist.missing(ranger, R.SERVICES.swap_d8_fit, "v8_50"), "NoEngine", "and an engine that isn't there can't")
G.check(handle("down", Hoist.wanted(seen, "i4_23")), "it is set down")
for _, step in ipairs({ "mounts", "firewall", "gearbox" }) do swap.swap.done[step] = true end
mechanic.level = 9
G.check(finish(ranger, "swap_d8_fit") and swap.swap.engine.id == "d8_73" and swap.swap.engine.miles == 80000 and #bed.items == 0, "the diesel goes in straight from the truck bed")
G.same(#look(ranger).engines, 1, "and is nowhere else any more")

mechanic.level = 10
local four = look(ranger).engines[1]
four.engine.condition, four.engine.miles = 40, 150000
G.same(handle("rebuild", four), false, "a rebuild needs its kit")
give("RVFRoadworthy.EngineKit")
four = look(ranger).engines[1]
local job = RVFRWEngineJob:new(mechanic, "rebuild", four.item:getID(), four.object.x, four.object.y, 0)
job.netAction = { getProgress = function() return 0.5 end }
wait()
job:serverStop()
four = look(ranger).engines[1]
G.check(four.engine.work == 0.5 and #look(ranger).pallets == 1, "half a rebuild is kept on the engine")
G.same(RVFRWEngineJob:new(mechanic, "rebuild", four.item:getID(), 0, 0, 0, 0.5).maxTime, Jobs.units(10), "and only the rest is left to do")
G.check(handle("rebuild", four), "the rest makes it whole")
four = look(ranger).engines[1]
G.check(four.engine.condition == 100 and four.engine.miles == 0 and four.engine.work == nil and G.xp == 200 + 20 + 7 * 4 + 9 * 4, "like new, and the mechanic has learned from it: " .. G.xp)
G.same(Hoist.offers("rebuild", four), false, "a fresh engine needs no rebuild")

wall = function(_, y) return y < 98 end
mechanic.level = 5
local boxed = car("SmallCar", 101.5, 100.5, 3600)
State.of(boxed)
local before = crane.object.x
G.check(finish(boxed, "pullEngine") and crane.object.x == before, "with a wall in front of the car the hoist stays where it is")
G.check(#look(boxed).engines == 2 and Hoist.free(look(boxed)) == nil, "and still holds the engine")
give("Base.NutsBolts", "Base.NutsBolts", "Base.RubberHose")
G.check(handle("down", Hoist.wanted(look(boxed), "i4_23")) and Hoist.wanted(look(boxed), "i4_23").engine.condition == 100, "with both on pallets the better one goes first")
G.check(finish(boxed, "refitEngine") and boxed.block.condition == 100 and #look(boxed).engines == 1, "so the car gets the rebuilt engine")
G.same(#look(boxed).pallets, 1, "and its pallet goes with it")
G.finish()
