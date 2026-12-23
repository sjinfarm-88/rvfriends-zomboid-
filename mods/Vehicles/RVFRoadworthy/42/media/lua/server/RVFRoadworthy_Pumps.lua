if isClient() then return end

require "RVFRoadworthy/Fuel"

-- Which pumps of a station sell diesel is settled once, when all of the station has loaded, and kept in the pumps themselves
local R = RVFRoadworthy
local Pumps = {}
R.Pumps = Pumps

-- 55 % of stations had diesel in 2014 (US Energy Department); more pumps than BIG make a truck stop
Pumps.WITH_DIESEL = 0.55
Pumps.BIG = 8
Pumps.SHARE, Pumps.BIG_SHARE = 1 / 3, 1 / 2
Pumps.REACH = 25
Pumps.LOOK_MS = 2000

local SHEET = "rvf_roadworthy_01_"
local GAME_SHEETS = { "location_shop_fossoil_01_", "location_shop_gas2go_01_" }

-- A pump is two tiles: where its other half stands, seen from the first
local HALVES = {
    { tile = 12, ours = 0, other = 13, x = 0, y = -1 },
    { tile = 13, ours = 1 },
    { tile = 14, ours = 2, other = 15, x = -1, y = 0 },
    { tile = 15, ours = 3 },
}

local tiles, waiting = {}, {}
for _, sheet in ipairs(GAME_SHEETS) do
    for _, half in ipairs(HALVES) do
        tiles[sheet .. half.tile] = { half = half, game = sheet .. half.tile, ours = SHEET .. half.ours, other = half.other and sheet .. half.other }
    end
end

local function key(x, y, z)
    return x .. "," .. y .. "," .. z
end

local function pumpOn(square)
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        local sprite = object:getSprite()
        local tile = sprite and sprite:getName() and tiles[sprite:getName()]
        if tile then return object, tile end
    end
    return nil
end

-- Every half pump near the square, or nil while some of the ground is still to be loaded
local function around(square)
    local found = {}
    for dx = -Pumps.REACH, Pumps.REACH do
        for dy = -Pumps.REACH, Pumps.REACH do
            local near = getCell():getGridSquare(square:getX() + dx, square:getY() + dy, square:getZ())
            local edge = math.abs(dx) == Pumps.REACH and math.abs(dy) == Pumps.REACH
            if edge and not near then return nil end
            local object, tile = nil, nil
            if near then object, tile = pumpOn(near) end
            if object then
                found[#found + 1] = { object = object, tile = tile, x = near:getX(), y = near:getY(), z = near:getZ() }
            end
        end
    end
    return found
end

local function whole(halves)
    local at, taken, pumps = {}, {}, {}
    for _, half in ipairs(halves) do at[key(half.x, half.y, half.z)] = half end
    for _, half in ipairs(halves) do
        local place = half.tile.half
        local other = place.other and at[key(half.x + place.x, half.y + place.y, half.z)]
        if other and other.tile.game == half.tile.other then
            pumps[#pumps + 1] = { half, other }
            taken[half], taken[other] = true, true
        end
    end
    for _, half in ipairs(halves) do
        if not taken[half] then pumps[#pumps + 1] = { half } end
    end
    return pumps
end

function Pumps.howMany(pumps)
    if pumps >= Pumps.BIG then return math.floor(pumps * Pumps.BIG_SHARE + 0.5) end
    if pumps < 2 or ZombRandFloat(0, 1) >= Pumps.WITH_DIESEL then return 0 end
    return math.max(1, math.floor(pumps * Pumps.SHARE + 0.5))
end

local function show(object, name)
    if not getSprite(name):getProperties():get("fuelAmount") then return end
    object:setSpriteFromName(name)
    object:transmitUpdatedSpriteToClients()
end

local function settle(half, fuel)
    local object = half.object
    object:getModData().RVFuel = fuel
    object:transmitModData()
    if fuel == "diesel" then show(object, half.tile.ours) end
end

function Pumps.settle(halves)
    local open = {}
    for _, half in ipairs(halves) do
        if not half.object:getModData().RVFuel then open[#open + 1] = half end
    end
    local pumps = whole(open)
    local left = #open == #halves and Pumps.howMany(#pumps) or 0
    while #pumps > 0 do
        local pump = table.remove(pumps, 1 + math.floor(ZombRandFloat(0, 0.9999) * #pumps))
        for _, half in ipairs(pump) do settle(half, left > 0 and "diesel" or "petrol") end
        left = left - 1
    end
end

function Pumps.look()
    for place, object in pairs(waiting) do
        local square = object:getSquare()
        local open = square and not object:getModData().RVFuel
        local halves = open and around(square)
        if halves then Pumps.settle(halves) end
        if halves or not open then waiting[place] = nil end
    end
end

local function loaded(object)
    if not R.enginesOurs() or object:getModData().RVFuel then return end
    local square = object:getSquare()
    waiting[key(square:getX(), square:getY(), square:getZ())] = object
end

-- With another engine mod in charge there is one fuel again, and every pump looks like it
local function ourLoaded(object)
    local data = object:getModData()
    if R.enginesOurs() or not data.RVFuel then return end
    local name = object:getSprite():getName()
    for _, tile in pairs(tiles) do
        if tile.ours == name then
            data.RVFuel = nil
            object:transmitModData()
            return show(object, tile.game)
        end
    end
end

local lastLook = 0

local function tick()
    local ms = getTimestampMs()
    if ms - lastLook < Pumps.LOOK_MS then return end
    lastLook = ms
    Pumps.look()
end

for name in pairs(tiles) do MapObjects.OnLoadWithSprite(name, loaded, 5) end
for _, half in ipairs(HALVES) do MapObjects.OnLoadWithSprite(SHEET .. half.ours, ourLoaded, 5) end
Events.OnTick.Add(tick)
