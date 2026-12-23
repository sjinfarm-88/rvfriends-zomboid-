local G = dofile("tools/lua-tests/game.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(MOD .. "shared/" .. name .. ".lua")
end

local hours = 100000
local dice = 7
function ZombRandFloat(low, high)
    dice = (dice * 16807) % 2147483647
    return low + (high - low) * dice / 2147483647
end
function getGameTime() return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end,
    getYear = function() return 1993 end, getMonth = function() return 0 end, getDayPlusOne = function() return 9 end } end
function getClimateManager() return { getTemperature = function() return 20 end, isRaining = function() return false end } end
function isClient() return false end
function isServer() return false end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
SandboxVars = { RVFRoadworthy = { Cold = 2, Gear = 1 } }
ISTimedActionQueue = { add = function() end }

local lowered, braked = 0, 0
Vehicles = { Update = { Brakes = function() braked = braked + 1 end }, LowerCondition = function() lowered = lowered + 1 return 5 end }
require "RVFRoadworthy/State"
dofile(MOD .. "server/RVFRoadworthy_Wear.lua")
local R = RVFRoadworthy
local Gear, State = R.Gear, R.State

local WHEELS = { "FrontLeft", "FrontRight", "RearLeft", "RearRight" }
local function new(name)
    local v = G.vehicle({ script = "Base." .. name })
    v.parts, v.data, v.stats = {}, {}, 0
    local function add(id, air)
        local part = { id = id, condition = 100, air = air, item = {} }
        function part:getId() return self.id end
        function part:getInventoryItem() return self.item end
        function part:getCondition() return self.condition end
        function part:setCondition(to) self.condition = to end
        function part:getContainerContentAmount() return self.air end
        function part:setContainerContentAmount(to) self.air = to end
        v.parts[#v.parts + 1] = part
    end
    for _, at in ipairs(WHEELS) do
        add("Tire" .. at, 35)
        add("Brake" .. at)
        add("Suspension" .. at)
    end
    add("Muffler")
    add("Engine")
    add("GasTank")
    function v:getScript() return { getName = function() return name end } end
    function v:getModData() return self.data end
    function v:isDoingOffroad() return self.rough == true end
    function v:transmitPartCondition(part) assert(part.id) end
    function v:updatePartStats() self.stats = self.stats + 1 end
    function v:getBatteryCharge() return 1 end
    function v:getEngineQuality() return 100 end
    local state = State.of(v)
    for id in pairs(R.SERVICES) do State.finish(state, id, hours) end
    return v, state
end

local function reset(v)
    for _, part in ipairs(v.parts) do part.condition, part.air = 100, part.air and 35 end
end
local function drive(v, state, miles)
    for _ = 1, miles / 10 do Gear.step(v, state, 10, 0, hours) end
end
local function left(v, id) return v:getPartById(id).condition end
local function near(got, want, by, what) G.check(math.abs(got - want) <= by, what .. " (" .. got .. ")") end

local car, sedan = new("CarNormal")
local semi, truck = new("SemiTruckBox")
G.check(sedan.kind == "car" and truck.kind == "semi", "a car and a semi")

drive(car, sedan, 10000)
near(left(car, "TireFrontLeft"), 72, 9, "after 10,000 miles a front tire has lost over a quarter")
near(left(car, "TireRearLeft"), 88, 7, "a rear one an eighth")
near(left(car, "BrakeFrontLeft"), 87, 7, "brakes and shocks last 75,000 miles")
near(left(car, "Muffler"), 90, 7, "the exhaust 100,000")
G.same(left(car, "Engine"), 100, "the engine is not ours to wear here")
G.check(car.stats > 0, "the game works out braking and grip again")

local front, rear = left(car, "TireFrontLeft"), left(car, "TireRearLeft")
car:getPartById("TireFrontLeft").air = 30
Gear.rotate(car)
G.check(left(car, "TireFrontLeft") == rear and left(car, "TireRearLeft") == front, "rotating trades front and rear")
G.same(car:getPartById("TireRearLeft").air, 30, "with the air in them")
car:getPartById("TireRearRight").item = nil
rear = left(car, "TireRearRight")
Gear.rotate(car)
G.same(left(car, "TireRearRight"), rear, "a missing wheel stays out of it")
car:getPartById("TireRearRight").item = {}

reset(semi)
drive(semi, truck, 20000)
near(left(semi, "TireFrontLeft"), 90, 7, "truck tires last 200,000 miles")
truck.done.hitchPlate = { at = hours - 24 * 365, miles = truck.miles or 0 }
reset(semi)
drive(semi, truck, 20000)
near(left(semi, "TireFrontLeft"), 80, 9, "a dry fifth wheel doubles the wear of the steering tires")

reset(car)
car.rough = true
drive(car, sedan, 2500)
near(left(car, "SuspensionFrontLeft"), 87, 8, "off the road shocks wear four times as fast")
car.rough = nil

reset(car)
sedan.lining = 1
drive(car, sedan, 500)
near(left(car, "BrakeFrontLeft"), 50, 13, "bare pads eat the brakes in about 1,000 miles")
G.check(State.used(sedan, "brakePads", hours) >= 1, "and new pads are due")
State.finish(sedan, "brakePads", hours)
G.same(sedan.lining, 0, "new pads mend that")

reset(car)
for _ = 1, 300 do Gear.step(car, sedan, 0, 60 * 24, hours) end
near(car:getPartById("TireFrontLeft").air, 25, 7, "ten months of standing cost about ten pounds of air")

G.check(Vehicles.LowerCondition(car, {}, 1) == 0 and lowered == 0, "the game's own wear rests")
Vehicles.Update.Brakes(car, {}, 1)
G.same(braked, 0, "that of the brakes too")

sedan.done.batteryTerminals = { at = hours - 24 * 180 * 3, miles = 0 }
Gear.step(car, sedan, 0, 0, hours)
G.check(sedan.crust > 0 and R.Parts.charging(sedan) < 1, "crusty terminals slow down charging")
State.finish(sedan, "batteryTerminals", hours)
Gear.step(car, sedan, 0, 0, hours)
G.check(sedan.crust == 0 and R.Parts.charging(sedan) == 1, "clean ones do not")

SandboxVars.RVFRoadworthy.Gear = 2
reset(car)
drive(car, sedan, 10000)
G.same(left(car, "TireFrontLeft"), 100, "switched off, nothing of ours wears")
Vehicles.Update.Brakes(car, {}, 1)
G.check(Vehicles.LowerCondition(car, {}, 1) == 5 and braked == 1, "and the game's own is back")

G.finish()
