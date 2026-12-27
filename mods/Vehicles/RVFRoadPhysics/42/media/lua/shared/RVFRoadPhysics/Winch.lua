require "RVFRoadPhysics/Figures"

local R = RVFRoadPhysics
local Winch = {}
R.Winch = Winch

local SLOT, HOOK = "RVFFront", "Hook"
local ON_ITS_WHEELS = 0.7
local STANDS_STILL = 1
local SAME_FLOOR = 0.9
local HOLDS_A_TRUCK = 3
local ARM = 2.5
local FARTHEST = 40
local FREE = { Clear = true, ClearThroughOpenDoor = true }
Winch.MORE_ROPE = 3

function Winch.of(vehicle)
    local piece = RVFVehicles and RVFVehicles.fitted and RVFVehicles.fitted(vehicle, SLOT)
    return piece and piece.winch and piece or nil
end

function Winch.showHook(truck, there)
    local part = truck:getPartById(SLOT)
    if part then part:setModelVisible(HOOK, there) end
end

function Winch.idOf(player)
    return (isClient() or isServer()) and player:getOnlineID() or player:getPlayerNum()
end

function Winch.person(id)
    if not id then return nil end
    return (isClient() or isServer()) and getPlayerByOnlineID(id) or not (isClient() or isServer()) and getSpecificPlayer(id) or nil
end

function Winch.endOf(vehicle, front, out, aside)
    local middle, size = vehicle:getScript():getCenterOfMassOffset(), vehicle:getScript():getExtents()
    local along = size:z() / 2 + (out or 0)
    return vehicle:getWorldPos(middle:x() + (aside or 0) * size:x() / 2, 0, middle:z() + (front and along or -along), Vector3f.new())
end

function Winch.apart(x, y, otherX, otherY)
    return math.sqrt((x - otherX) ^ 2 + (y - otherY) ^ 2)
end

local function isOnFloor(truck, z)
    return math.abs(truck:getZ() - z) < SAME_FLOOR
end

function Winch.toVehicle(vehicle, truck)
    local nose = Winch.endOf(truck, true)
    local front, rear = Winch.endOf(vehicle, true), Winch.endOf(vehicle, false)
    local isFront = Winch.apart(nose:x(), nose:y(), front:x(), front:y()) < Winch.apart(nose:x(), nose:y(), rear:x(), rear:y())
    local spot = isFront and front or rear
    return { load = vehicle, front = isFront, x = spot:x(), y = spot:y(), z = math.floor(vehicle:getZ() + 0.1) }
end

function Winch.toTree(tree)
    local square = tree:getSquare()
    return { load = false, front = false, x = square:getX() + 0.5, y = square:getY() + 0.5, z = square:getZ(), size = tree:getSize() }
end

function Winch.place(target)
    if not target.load then return target.x, target.y, target.z end
    local spot = Winch.endOf(target.load, target.front)
    return spot:x(), spot:y(), math.floor(target.load:getZ() + 0.1)
end

function Winch.length(truck, target)
    local nose = Winch.endOf(truck, true)
    local x, y = Winch.place(target)
    return Winch.apart(nose:x(), nose:y(), x, y)
end

function Winch.isBeside(person, target)
    local x, y, z = Winch.place(target)
    return Winch.apart(person:getX(), person:getY(), x, y) <= ARM and math.abs(person:getZ() - z) < SAME_FLOOR
end

function Winch.broken(truck)
    local part = truck:getPartById(SLOT)
    if not Winch.of(truck) then return "The winch is gone" end
    if part:getCondition() <= 0 then return "The winch is broken" end
    if truck:getUpVectorDot() < ON_ITS_WHEELS then return "The winch truck has to stand on its wheels" end
    if truck:getBatteryCharge() <= 0 then return "The battery of the winch truck is flat" end
    return nil
end

local function wallBetween(truck, target)
    local nose = Winch.endOf(truck, true)
    local x, y, z = Winch.place(target)
    local seen = LosUtil.lineClear(getCell(), math.floor(nose:x()), math.floor(nose:y()), math.floor(truck:getZ() + 0.1), math.floor(x), math.floor(y), z, false)
    return not FREE[tostring(seen)]
end

local function wontHold(target, player)
    if not target.load then return target.size and target.size < HOLDS_A_TRUCK and "This tree is too thin to hold a truck" or nil end
    local driver = target.load:getDriver()
    if driver and driver ~= player then return "Someone is at its wheel" end
    if target.load:getCurrentAbsoluteSpeedKmHour() > STANDS_STILL then return "It has to stand still" end
    return nil
end

function Winch.whyNot(truck, target, player)
    local why = Winch.broken(truck) or wontHold(target, player)
    if why then return why end
    if truck:getCurrentAbsoluteSpeedKmHour() > STANDS_STILL then return "The winch truck has to stand still" end
    if not isOnFloor(truck, target.z) then return "The winch truck is on another level" end
    local line, needed = Winch.of(truck).line, Winch.length(truck, target)
    if needed > line then return string.format("The rope is %d squares long, this is %d away", line, math.ceil(needed)) end
    if wallBetween(truck, target) then return "Something is in the way of the rope" end
    return nil
end

--- A server runs without our Java part, and its list of vehicles is a Java Set, which has no get
function Winch.near(x, y, reach)
    if RVFRoadPhysics_near then return RVFRoadPhysics_near(x, y, reach) end
    local found, all = {}, getCell():getVehicles():iterator()
    while all:hasNext() do
        local vehicle = all:next()
        if Winch.apart(vehicle:getX(), vehicle:getY(), x, y) <= reach then found[#found + 1] = vehicle end
    end
    return found
end

function Winch.trucks(x, y, except)
    local found = {}
    for _, vehicle in ipairs(Winch.near(x, y, FARTHEST)) do
        if vehicle ~= except and Winch.of(vehicle) then found[#found + 1] = vehicle end
    end
    return found
end

local function hasRopeOut(truck)
    local out = R.Winches and R.Winches.out or R.Ropes and R.Ropes.list
    return out ~= nil and out[truck:getId()] ~= nil
end

function Winch.forRolled(vehicle)
    for _, truck in ipairs(Winch.trucks(vehicle:getX(), vehicle:getY(), vehicle)) do
        if isOnFloor(truck, vehicle:getZ()) and not hasRopeOut(truck) and not Winch.whyNot(truck, Winch.toVehicle(vehicle, truck)) then return truck end
    end
    return nil
end
