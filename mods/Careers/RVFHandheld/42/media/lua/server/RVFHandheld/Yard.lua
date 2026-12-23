if isClient() then return end
require "RVFHandheld/Core"

local H = RVFHandheld
local Yard = {}
H.Yard = Yard

local SEARCH, WALL_ROOM = 34, 1

local function isOpen(cell, x, y)
    local square = cell:getGridSquare(x, y, 0)
    return square ~= nil and square:isFree(false) and square:isOutside() and square:getRoom() == nil and not square:HasStairs()
        and square:getVehicleContainer() == nil
end

local function stripIsOpen(cell, x, y, wide, long)
    for i = x - WALL_ROOM, x + wide - 1 + WALL_ROOM do
        for j = y - WALL_ROOM, y + long - 1 + WALL_ROOM do
            if not isOpen(cell, i, j) then return false end
        end
    end
    return true
end

local function extents(script)
    local size = getScriptManager():getVehicle(script):getExtents()
    return math.ceil(size:x()), math.ceil(size:z())
end

-- The nearest free ground outside the building that the whole vehicle fits on
local function findGround(site, wide, long)
    local cell = getCell()
    for step = 1, SEARCH do
        for x = site.x1 - step, site.x2 + step do
            for _, y in ipairs({ site.y1 - step - long, site.y2 + step }) do
                if stripIsOpen(cell, x, y, wide, long) then return x, y end
            end
        end
        for y = site.y1 - step, site.y2 + step do
            for _, x in ipairs({ site.x1 - step - wide, site.x2 + step }) do
                if stripIsOpen(cell, x, y, wide, long) then return x, y end
            end
        end
    end
    return nil
end

function Yard.firstKnown(scripts)
    for _, script in ipairs(scripts) do
        if getScriptManager():getVehicle(script) then return script end
    end
    return nil
end

function Yard.isLoaded(site)
    local cell = getCell()
    return cell:getGridSquare(site.x1, site.y1, 0) ~= nil and cell:getGridSquare(site.x2, site.y2, 0) ~= nil
end

function Yard.park(script, site, jobId)
    local wide, long = extents(script)
    local x, y = findGround(site, wide, long)
    if not x then return nil end
    local square = getCell():getGridSquare(x + math.floor(wide / 2), y + math.floor(long / 2), 0)
    local vehicle = addVehicleDebug(script, IsoDirections.N, nil, square)
    if not vehicle or not vehicle:getSquare() then return nil end
    vehicle:getModData().RVFHandheldJob = jobId
    vehicle:transmitModData()
    return vehicle
end

function Yard.setTank(vehicle, share)
    local tank = vehicle:getPartById("GasTank")
    if not tank then return end
    tank:setContainerContentAmount(tank:getContainerCapacity() * share)
    vehicle:transmitPartModData(tank)
end

local DEAD_PARTS = { "Engine", "Battery" }

-- A recovery job is for a tow bar, not for a good battery
function Yard.killEngine(vehicle)
    for _, id in ipairs(DEAD_PARTS) do
        local part = vehicle:getPartById(id)
        if part then
            part:setCondition(0)
            vehicle:transmitPartCondition(part)
        end
    end
    Yard.setTank(vehicle, 0)
end

function Yard.vehicles()
    local each, out = getCell():getVehicles():iterator(), {}
    while each:hasNext() do out[#out + 1] = each:next() end
    return out
end

function Yard.ofJob(jobId)
    for _, vehicle in ipairs(Yard.vehicles()) do
        if vehicle:getModData().RVFHandheldJob == jobId then return vehicle end
    end
    return nil
end

function Yard.near(site, reach)
    local out = {}
    for _, vehicle in ipairs(Yard.vehicles()) do
        if H.metersTo(site, vehicle:getX(), vehicle:getY()) <= reach then out[#out + 1] = vehicle end
    end
    return out
end

function Yard.holds(vehicle)
    local out = {}
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local container = part:getItemContainer()
        if container and not part:getId():find("Glove") and not part:getId():find("Seat") then out[#out + 1] = container end
    end
    return out
end

function Yard.isEmpty(vehicle)
    for i = 0, vehicle:getMaxPassengers() - 1 do
        if vehicle:getCharacter(i) then return false end
    end
    return true
end

-- What the player left in a vehicle that goes back stays behind on the ground
function Yard.takeAway(vehicle)
    local square = vehicle:getSquare()
    for i = 0, vehicle:getPartCount() - 1 do
        local container = vehicle:getPartByIndex(i):getItemContainer()
        local items = container and container:getItems()
        for n = items and items:size() - 1 or -1, 0, -1 do
            local item = items:get(n)
            container:Remove(item)
            square:AddWorldInventoryItem(item, ZombRandFloat(0.2, 0.8), ZombRandFloat(0.2, 0.8), 0)
        end
    end
    vehicle:permanentlyRemove()
end
