local G = dofile("tools/lua-tests/game.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(MOD .. "shared/" .. name .. ".lua")
end

local ms = 0
function getTimestampMs() return ms end
function ZombRandFloat(low, high) return (low + high) / 2 end
function getGameTime() return { getWorldAgeHours = function() return 1000 end, getMinutesPerDay = function() return 90 end } end
function isClient() return false end
function isServer() return false end
Perks, Fluid = {}, {}
ISBaseTimedAction = { derive = function() return {} end }
require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
local R = RVFRW
local Shop = R.Shop
R.Lift = { over = function(_, object) return object.x == 101 end }

local floor, room, power = {}, nil, true
R.Cold.outlet = function() return power and {} or nil end
function G.cell:getGridSquare(x, y)
    local here = {}
    for _, thing in ipairs(floor) do
        if thing.x == x and thing.y == y then here[#here + 1] = { x = x, getItem = function() return { getFullType = function() return "RVFRoadworthy." .. thing.type end } end } end
    end
    return { getWorldObjects = function() return G.list(here) end, getRoom = function() return room and { getName = function() return room end } end }
end
local function put(type, x) floor[#floor + 1] = { type = type, x = x or 103, y = 100 } end

local bag = {}
local dee = { getInventory = function() return { getItemCountRecurse = function(_, type) return bag[type] and 1 or 0 end } end }
local function vehicle(name)
    local data = {}
    return { getX = function() return 100.5 end, getY = function() return 100.5 end, getZ = function() return 0 end, getId = function() return name end, getPartById = function(_, id) return id ~= "airBrake" and {} or nil end,
        getScript = function() return { getName = function() return name end } end, getModData = function() return data end }
end
local car, semi = vehicle("CarNormal"), vehicle("SemiTruck")

local function help(what, id)
    ms = ms + 1000
    local list, saves = Shop.helping(dee, what, id)
    local names = {}
    for i, tool in ipairs(list) do names[i] = tool.id end
    return table.concat(names, " "), math.floor(saves * 100 + 0.5)
end
local function same(what, id, names, percent, why)
    local got, saves = help(what, id)
    G.same(got .. " " .. saves, names .. " " .. percent, why)
end

same(car, "brakePads", "", 0, "bare hands save nothing")
put("FloorJack")
same(car, "brakePads", "jack", 10, "a floor jack by the car does")
floor, bag["RVFRoadworthy.FloorJack"] = {}, true
same(car, "brakePads", "jack", 10, "and just as much in the bag")
put("FloorJack")
same(car, "brakePads", "jack", 10, "two of them no more than one")
same(semi, "linings", "", 0, "a semi is too heavy for it")
G.same(Shop.instead(dee, car, "brakePads", "Base.Jack"), "jack", "it does for the jack from the trunk")
G.same(Shop.instead(dee, semi, "linings", "Base.Jack"), nil, "not under a semi")

put("AirCompressor")
same(car, "brakePads", "jack", 10, "a compressor is nothing without its wrench")
bag["RVFRoadworthy.ImpactWrench"] = true
same(car, "brakePads", "jack air", 20, "with it, it helps")
G.check(Shop.noise(dee, car, "brakePads"), "and is heard")
power = false
same(car, "brakePads", "jack", 10, "not without power")
G.same(Shop.noise(dee, car, "brakePads"), nil, "nor heard then")
power = true
same(semi, "linings", "air", 10, "it works on a semi too")

put("Creeper")
put("OilDrain")
same(car, "engineOil", "jack creeper drain", 35, "an oil change uses jack, creeper and drain")
G.same(Shop.instead(dee, car, "engineOil", "Base.Bucket"), "drain", "the drain is as good as a bucket")
put("TwoPostLift", 104)
same(car, "engineOil", "jack creeper drain", 35, "a lift that the car doesn't stand on does nothing")
put("TwoPostLift", 101)
same(car, "engineOil", "lift drain", 40, "one that it stands on does the work of jack and creeper")
same(semi, "engineOil", "creeper drain", 25, "for a semi it is too small")

room = "mechanic"
same(car, "engineOil", "lift drain shop", 50, "a repair shop adds to that, but half is the most")
floor, bag = {}, {}
same(car, "engineOil", "shop", 15, "even an empty one helps")
room = "garagestorage"
same(car, "engineOil", "", 0, "a garage at home is no shop")
for _, type in ipairs({ "Creeper", "OilDrain", "WorkLight" }) do put(type) end
same(car, "engineOil", "creeper drain shop", 40, "until somebody fits it out")
room = nil
same(car, "engineOil", "creeper drain", 25, "out in the yard the same tools don't make one")
same(car, "topUp", "", 0, "a bottle is poured no faster")

for id in pairs(R.SERVICES) do
    local _, saves = Shop.helping(dee, car, id)
    G.check(saves <= Shop.MOST, id .. " never gets more than twice as fast")
end
G.finish()
