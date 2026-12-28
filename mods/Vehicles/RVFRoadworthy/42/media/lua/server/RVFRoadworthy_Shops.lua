if isClient() then return end

require "RVFRoadworthy/Lift"

local R = RVFRW
local Lift = R.Lift
local Shops = {}
R.Shops = Shops

local HAVE_ONE = 70
local ROOM = "mechanic"
local SMALLEST = 20
local BEHIND_DOOR = { 3, 4, 2, 5 }
local CLEAR_OF_VEHICLES = 4

local function seen()
    return ModData.getOrCreate("RVFRoadworthy_Shops")
end

local function vehicleNear(x, y)
    local vehicles = getCell():getVehicles():iterator()
    while vehicles:hasNext() do
        local vehicle = vehicles:next()
        if math.abs(vehicle:getX() - x) < CLEAR_OF_VEHICLES and math.abs(vehicle:getY() - y) < CLEAR_OF_VEHICLES then return true end
    end
    return false
end

local function try(room, x, y, z, dx, dy)
    local square = getCell():getGridSquare(x, y, z)
    if not square or square:getRoom() ~= room or Lift.fits(x, y, z, dx, dy) or vehicleNear(x, y) then return false end
    Lift.place(x, y, z, dx, dy)
    print("[RVFRoadworthy] a two-post lift stands in the shop at " .. x .. "," .. y)
    return true
end

local function garageDoor(square)
    local objects = square and square:getObjects()
    for i = 0, objects and objects:size() - 1 or -1 do
        local object = objects:get(i)
        if IsoDoor.getGarageDoorIndex(object) == 2 then return object:getNorth() and "north" or "west" end
    end
    return nil
end

local function behindDoor(room, x, y, z)
    local way = garageDoor(getCell():getGridSquare(x, y, z))
    if not way then return false end
    local dx, dy = way == "west" and 1 or 0, way == "north" and 1 or 0
    for _, far in ipairs(BEHIND_DOOR) do
        if try(room, x + dx * (far - 1), y + dy * (far - 1), z, dx, dy) or try(room, x - dx * far, y - dy * far, z, dx, dy) then return true end
    end
    return false
end

function Shops.fit(room)
    local squares = room:getSquares()
    for i = 0, squares:size() - 1 do
        local square = squares:get(i)
        local x, y, z = square:getX(), square:getY(), square:getZ()
        if behindDoor(room, x, y, z) or behindDoor(room, x + 1, y, z) or behindDoor(room, x, y + 1, z) then return true end
    end
    for i = 0, squares:size() - 1 do
        local square = squares:get(i)
        local x, y, z = square:getX(), square:getY(), square:getZ()
        if try(room, x, y, z, 0, 1) or try(room, x, y, z, 1, 0) then return true end
    end
    return false
end

local function ready(room, def)
    if room:getSquares():size() < def:getArea() * 0.95 then return false end
    local square = room:getSquares():get(0)
    return not SafeHouse.getSafeHouse(square)
end

function Shops.look()
    local rooms, known = getCell():getRoomList(), seen()
    for i = 0, rooms:size() - 1 do
        local room = rooms:get(i)
        local def = room:getName() == ROOM and room:getRoomDef()
        if def and def:getZ() == 0 and def:getArea() >= SMALLEST then
            local key = def:getX() .. "," .. def:getY()
            if not known[key] and ready(room, def) then
                known[key] = ZombRand(100) < HAVE_ONE and Shops.fit(room) and "lift" or "none"
            end
        end
    end
end

Events.EveryOneMinute.Add(Shops.look)
