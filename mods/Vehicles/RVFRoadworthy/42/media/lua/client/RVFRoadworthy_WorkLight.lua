require "RVFRoadworthy/Shop"

local R = RVFRW
local Lamps = {}
R.Lamps = Lamps

local ITEM = "RVFRoadworthy.WorkLight"
local LOOK_MS, FAR = 1000, 30
local ROW = 2 * FAR + 1
-- Forced by the game: IsoLightSource doubles its colour and clips it at 1
local HALOGEN, RADIUS = { 0.5, 0.35, 0.21 }, 14
local HEADS = { rise = 1.2, ahead = 0.05, aside = 0.126 }

local known = {}
local lastLook, row = 0, 0

local function standing(x, y, z)
    local square = getCell():getGridSquare(x, y, z)
    local objects = square and square:getWorldObjects()
    for i = 0, objects and objects:size() - 1 or -1 do
        local object = objects:get(i)
        local item = object:getItem()
        if item and item:getFullType() == ITEM then return object, square end
    end
    return nil, square
end

local function dark(place)
    for _, lamp in ipairs(place.lamps or {}) do getCell():removeLamppost(lamp) end
    place.lamps, place.object = nil, nil
end

local function burn(place)
    local all = getCell():getLamppostPositions()
    for _, lamp in ipairs(place.lamps or {}) do
        if not all:contains(lamp) then return false end
    end
    return place.lamps ~= nil
end

local function head(place, object, side)
    local lamp = IsoLightSource.new(place.x, place.y, place.z, HALOGEN[1], HALOGEN[2], HALOGEN[3], RADIUS)
    if RVFRW_placeLamp then
        local dx, dy = R.Hoist.facing(object:getItem())
        local ahead, aside = -HEADS.ahead, HEADS.aside * side
        RVFRW_placeLamp(lamp, object:getWorldPosX() - place.x + dx * ahead - dy * aside, object:getWorldPosY() - place.y + dy * ahead + dx * aside, HEADS.rise)
    end
    return lamp
end

local function light(place, object)
    if place.object == object and burn(place) then return end
    dark(place)
    local left, right = head(place, object, -1), head(place, object, 1)
    if not left:isInBounds() then return end
    getCell():addLamppost(left)
    getCell():addLamppost(right)
    place.lamps, place.object = { left, right }, object
end

function Lamps.look()
    local gone = {}
    for key, place in pairs(known) do
        local object, square = standing(place.x, place.y, place.z)
        if object and R.Cold.outletAt(place.x, place.y, place.z) then light(place, object) else dark(place) end
        if square and not object then gone[#gone + 1] = key end
    end
    for _, key in ipairs(gone) do known[key] = nil end
end

local function search(player)
    row = (row + 1) % ROW
    local px, y, z = math.floor(player:getX()), math.floor(player:getY()) - FAR + row, math.floor(player:getZ())
    for x = px - FAR, px + FAR do
        if standing(x, y, z) then
            local key = x .. "," .. y .. "," .. z
            known[key] = known[key] or { x = x, y = y, z = z }
        end
    end
end

function Lamps.tick()
    local player = getPlayer()
    if not player then return end
    search(player)
    local ms = getTimestampMs()
    if ms - lastLook < LOOK_MS then return end
    lastLook = ms
    Lamps.look()
end

Events.OnTick.Add(Lamps.tick)
