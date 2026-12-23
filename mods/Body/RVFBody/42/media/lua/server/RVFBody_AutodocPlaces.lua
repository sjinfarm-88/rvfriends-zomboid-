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
local RING_IN_HOSPITAL_WITH_LAB = 33
local TENT = "^location_military_tent_01_"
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

local function wayOut(sq)
    for _, f in pairs(A.FEET) do
        local n = getCell():getGridSquare(sq:getX() + f[1], sq:getY() + f[2], sq:getZ())
        if n and (sq:isDoorTo(n) or sq:getRoom() ~= n:getRoom() and not sq:isWallTo(n) and not sq:isWindowTo(n)) then return true end
    end
    return false
end

local function clear(from, sq)
    return sq ~= nil and sq:isFree(true) and sq:getRoom() == from:getRoom() and not from:isWallTo(sq) and not sq:HasStairs() and not wayOut(sq)
end

local function put(sq, sprite)
    sq:transmitAddObjectToSquare(IsoObject.new(getCell(), sq, sprite), -1)
end

local function swap(obj, sprite)
    obj:setSpriteFromName(sprite)
    if isServer() then obj:transmitUpdatedSpriteToClients() end
end

local function has(def, pattern)
    local rooms = def:getRooms()
    for i = 0, rooms:size() - 1 do
        if tostring(rooms:get(i):getName()):find(pattern) then return true end
    end
    return false
end

local function eachSquare(from, visit)
    local def, cell = from:getRoom():getRoomDef(), getCell()
    for y = def:getY(), def:getY2() do
        for x = def:getX(), def:getX2() do
            local sq = cell:getGridSquare(x, y, from:getZ())
            if sq and sq:getRoom() == from:getRoom() then visit(sq, x, y) end
        end
    end
end

local function inTent(from)
    local tent = false
    eachSquare(from, function(sq)
        local objs = sq:getObjects()
        for i = 0, objs:size() - 1 do
            local sprite = objs:get(i):getSprite()
            local name = sprite and sprite:getName()
            if name and name:find(TENT) then tent = true end
        end
    end)
    return tent
end

-- What belongs in this building, and the percent chance that it is there.
local function choose(def, head)
    local chance = B.sandbox("AutodocChance", 50)
    if has(def, "^hospital") then
        local ring = has(def, "^laboratory") and ZombRand(100) < RING_IN_HOSPITAL_WITH_LAB
        return ring and "ring" or "robot", chance
    end
    if inTent(head) then return "field", B.sandbox("AutodocCampChance", 75) end
    if has(def, "^laboratory") and head:getZ() < 0 then return "ring", B.sandbox("AutodocLabChance", 100) end
    return "robot", chance * CLINIC_SHARE
end

local function readRoom(from)
    local room = { inside = {}, walk = {}, place = {}, blocked = {}, doors = {} }
    eachSquare(from, function(sq, x, y)
        local key = x .. "," .. y
        room.inside[key] = true
        local free, out = sq:isFree(false) and not sq:HasStairs(), wayOut(sq)
        if free then room.walk[key] = sq else table.insert(room.blocked, { x, y }) end
        if free and out then table.insert(room.doors, key) end
        if free and not out and not sq:has("BlocksPlacement") then room.place[key] = sq end
    end)
    return room
end

local function nextTo(x, y, visit)
    for _, f in pairs(A.FEET) do visit((x + f[1]) .. "," .. (y + f[2]), x + f[1], y + f[2]) end
end

local function reach(room, taken, startX, startY)
    local seen, count, list = { [startX .. "," .. startY] = true }, 1, { { startX, startY } }
    while #list > 0 do
        local s = table.remove(list)
        nextTo(s[1], s[2], function(key, x, y)
            if room.walk[key] and not taken[key] and not seen[key] then
                seen[key], count = true, count + 1
                table.insert(list, { x, y })
            end
        end)
    end
    return seen, count
end

-- Everything you could walk up to before must still be within reach, and every way out open.
local function keepsRoomUsable(room, taken, seen)
    for _, key in ipairs(room.doors) do
        if not seen[key] then return false end
    end
    for _, b in ipairs(room.blocked) do
        local before, after = false, false
        nextTo(b[1], b[2], function(key)
            before = before or room.walk[key] ~= nil
            after = after or seen[key] == true
        end)
        if before and not after then return false end
    end
    return true
end

local function layout(x, y, face, id)
    local f, left = A.FEET[face], A.leftOf(face)
    local toTable = A.facing(-left[1], -left[2])
    local pieces = {
        { x, y, A.tableSprite(face, true, id) },
        { x + f[1], y + f[2], A.tableSprite(face, false, id) },
        { x + left[1], y + left[2], A.robotSprite(toTable, "park", id) },
    }
    if A.MACHINES[id].sleepPoses then
        table.insert(pieces, { x + left[1] - f[1], y + left[2] - f[2], A.sleepSprite(toTable, false, id) })
    end
    return pieces, { x - left[1], y - left[2] }, { x + 2 * left[1], y + 2 * left[2] }
end

local function rate(room, pieces, step, behind, squares)
    local taken = {}
    for _, p in ipairs(pieces) do
        local key = p[1] .. "," .. p[2]
        if not room.place[key] then return nil end
        taken[key] = true
    end
    if not room.walk[step[1] .. "," .. step[2]] then return nil end
    local seen, count = reach(room, taken, step[1], step[2])
    if not keepsRoomUsable(room, taken, seen) then return nil end
    local lost = squares - #pieces - count
    local atWall = not room.inside[behind[1] .. "," .. behind[2]]
    return (atWall and 3 or 0) - 2 * lost
end

-- The best free spot of the room for a machine that brings its own table; the beds stay.
function A.bestSpot(from, id)
    local room, squares, best, bestRate = readRoom(from), 0, nil, nil
    for _ in pairs(room.walk) do squares = squares + 1 end
    eachSquare(from, function(_, x, y)
        for _, face in ipairs({ "E", "S", "W", "N" }) do
            local pieces, step, behind = layout(x, y, face, id)
            local r = rate(room, pieces, step, behind, squares)
            if r and (not best or r > bestRate) then best, bestRate = pieces, r end
        end
    end)
    return best
end

local function installWithTable(from, id)
    local pieces = A.bestSpot(from, id)
    if not pieces then return false end
    for _, p in ipairs(pieces) do put(getCell():getGridSquare(p[1], p[2], from:getZ()), p[3]) end
    return pieces[1][1] .. "," .. pieces[1][2] .. "," .. from:getZ()
end

-- Swaps a hospital bed for the robot's table, head end where the pillow was if there is room for the machine on that side, else turned round.
local function install(pillow, bedFace)
    local cell = getCell()
    local function at(sq, d) return cell:getGridSquare(sq:getX() + d[1], sq:getY() + d[2], sq:getZ()) end
    local f = A.FEET[bedFace]
    local other = at(pillow, f)
    local bedHead, bedFoot = bedTile(pillow, bedFace, true), bedTile(other, bedFace, false)
    if not bedHead or not bedFoot then return false end
    local bed = { [pillow] = bedHead, [other] = bedFoot }
    for _, try in ipairs({ { pillow, other, bedFace }, { other, pillow, A.facing(-f[1], -f[2]) } }) do
        local head, foot, face = try[1], try[2], try[3]
        local feet, left = A.FEET[face], A.leftOf(face)
        local robot, step = at(head, left), at(head, { -left[1], -left[2] })
        local gas = at(head, { left[1] - feet[1], left[2] - feet[2] })
        if clear(head, robot) and clear(robot, gas) and step and step:isFree(false) and not head:isWallTo(step) then
            local toTable = A.facing(-left[1], -left[2])
            swap(bed[head], A.tableSprite(face, true))
            swap(bed[foot], A.tableSprite(face, false))
            put(robot, A.robotSprite(toTable, "park"))
            put(gas, A.sleepSprite(toTable, false))
            return A.key(head)
        end
    end
    return false
end

-- A loaded piece of map always has its ground squares; other levels have none where there is only air or rock.
local function loaded(x1, y1, x2, y2)
    for x = x1, x2 do
        for y = y1, y2 do
            if not getCell():getGridSquare(x, y, 0) then return false end
        end
    end
    return true
end

local function aroundLoaded(spot)
    if not loaded(spot.x - 2, spot.y - 2, spot.x + 2, spot.y + 2) then return false end
    local sq = getCell():getGridSquare(spot.x, spot.y, spot.z)
    local def = sq and sq:getRoom() and sq:getRoom():getRoomDef()
    return not def or loaded(def:getX() - 1, def:getY() - 1, def:getX2(), def:getY2())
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
    if not def or not head:getRoom() then return end
    local store = ModData.getOrCreate(STORE)
    local key = def:getX() .. "," .. def:getY()
    if store[key] == nil then
        local id, chance = choose(def, head)
        store[key] = ZombRand(100) < chance and "wanted " .. id or "none"
    end
    local id = tostring(store[key]):match("^wanted (%a+)$")
    if not id then return end
    local place
    if id == "robot" then place = install(head, spot.face) else place = installWithTable(head, id) end
    if not place then return end
    store[key] = place
    print("[RVFBody] autodoc (" .. id .. ") stands at " .. place)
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
