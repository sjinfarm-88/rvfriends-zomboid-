if isClient() then return end
require "RVFBody/Content"
require "RVFBody/Autodoc"

local B = RVFBody
local A = B.Autodoc
local STORE = "RVFBodyAutodocs"
local BIG_BED = "location_community_medical_01_"
local BED_TILES = {
    [16] = { "S", false }, [17] = { "S", true }, [18] = { "N", true }, [19] = { "N", false },
    [20] = { "W", false }, [21] = { "W", true }, [22] = { "E", true }, [23] = { "E", false },
}
local CLINIC_SHARE = 1 / 3
local TRIES = 30
local waiting = {}

local function bedTile(sq, face, head)
    local objs = sq and sq:getObjects()
    for i = 0, (objs and objs:size() or 0) - 1 do
        local o = objs:get(i)
        local name = o:getSprite() and o:getSprite():getName()
        local n = name and tonumber(name:match("^" .. BIG_BED .. "(%d+)$"))
        local t = n and BED_TILES[n]
        if t and t[1] == face and t[2] == head then return o end
    end
end

local function clear(from, sq)
    if not sq or not sq:isFree(true) or sq:getRoom() ~= from:getRoom() or from:isWallTo(sq) or sq:HasStairs() then return false end
    for _, f in pairs(A.FEET) do
        local n = getCell():getGridSquare(sq:getX() + f[1], sq:getY() + f[2], sq:getZ())
        if n and (sq:isDoorTo(n) or sq:getRoom() ~= n:getRoom() and not sq:isWallTo(n) and not sq:isWindowTo(n)) then return false end
    end
    return true
end

local function put(sq, sprite)
    sq:transmitAddObjectToSquare(IsoObject.new(getCell(), sq, sprite), -1)
end

local function swap(obj, sprite)
    obj:setSpriteFromName(sprite)
    if isServer() then obj:transmitUpdatedSpriteToClients() end
end

local function rolls(def)
    local chance = B.sandbox("AutodocChance", 50)
    local rooms = def:getRooms()
    for i = 0, rooms:size() - 1 do
        if tostring(rooms:get(i):getName()):find("^hospital") then return ZombRand(100) < chance end
    end
    return ZombRand(100) < chance * CLINIC_SHARE
end

local function install(head, face)
    local f = A.FEET[face]
    local cell = getCell()
    local function at(dx, dy) return cell:getGridSquare(head:getX() + dx, head:getY() + dy, head:getZ()) end
    local foot = at(f[1], f[2])
    local bedHead, bedFoot = bedTile(head, face, true), bedTile(foot, face, false)
    if not bedHead or not bedFoot then return false end
    for _, side in ipairs({ { -f[2], f[1] }, { f[2], -f[1] } }) do
        local robot, step = at(side[1], side[2]), at(-side[1], -side[2])
        if clear(head, robot) and step and step:isFree(false) and not head:isWallTo(step) then
            for _, d in ipairs({ { side[1] - f[1], side[2] - f[2] }, { -f[1], -f[2] } }) do
                local gas = at(d[1], d[2])
                if clear(head, gas) then
                    local toTable
                    for name, v in pairs(A.FEET) do
                        if v[1] == -side[1] and v[2] == -side[2] then toTable = name end
                    end
                    swap(bedHead, A.tableSprite(face, true))
                    swap(bedFoot, A.tableSprite(face, false))
                    put(robot, A.robotSprite(toTable, "park"))
                    put(gas, A.sleepSprite(toTable, false))
                    return true
                end
            end
        end
    end
    return false
end

local function aroundLoaded(spot)
    for dx = -2, 2 do
        for dy = -2, 2 do
            if not getCell():getGridSquare(spot.x + dx, spot.y + dy, spot.z) then return false end
        end
    end
    return true
end

local function settle(spot)
    if not aroundLoaded(spot) and spot.tries < TRIES then
        spot.tries = spot.tries + 1
        table.insert(waiting, spot)
        return
    end
    local head = getCell():getGridSquare(spot.x, spot.y, spot.z)
    local building = head and head:getBuilding()
    local def = building and building:getDef()
    if not def then return end
    local store = ModData.getOrCreate(STORE)
    local key = def:getX() .. "," .. def:getY()
    if store[key] == nil then store[key] = rolls(def) and "wanted" or "none" end
    if store[key] ~= "wanted" or not install(head, spot.face) then return end
    store[key] = spot.x .. "," .. spot.y .. "," .. spot.z
    print("[RVFBody] a hospital robot stands at " .. store[key])
end

local function onNewBed(obj)
    local sq = obj:getSquare()
    local n = tonumber(obj:getSprite():getName():match("(%d+)$"))
    if sq and BED_TILES[n] then table.insert(waiting, { x = sq:getX(), y = sq:getY(), z = sq:getZ(), face = BED_TILES[n][1], tries = 0 }) end
end

local function everyMinute()
    local list = waiting
    waiting = {}
    for _, spot in ipairs(list) do settle(spot) end
end

local heads = {}
for n, t in pairs(BED_TILES) do
    if t[2] then table.insert(heads, BIG_BED .. n) end
end
MapObjects.OnNewWithSprite(heads, onNewBed, 5)
Events.EveryOneMinute.Add(everyMinute)
