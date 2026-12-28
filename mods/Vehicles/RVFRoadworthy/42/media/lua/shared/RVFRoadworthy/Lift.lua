require "RVFRoadworthy/Hoist"
require "RVFRoadworthy/Shop"

local R = RVFRW
local Hoist = R.Hoist
local Lift = {}
R.Lift = Lift

Lift.ITEM, Lift.ARMS = R.Shop.LIFT, "RVFRoadworthy.TwoPostLiftArms"
Lift.COLUMN, Lift.ARM_SET, Lift.PUMP = "RVFRoadworthy.LiftColumn", "RVFRoadworthy.LiftArms", "RVFRoadworthy.LiftPump"
Lift.PIECES = { { Lift.COLUMN, 2 }, { Lift.ARM_SET, 1 }, { Lift.PUMP, 1 } }
Lift.REACH = 4
local IS_PIECE = { [Lift.COLUMN] = true, [Lift.ARM_SET] = true, [Lift.PUMP] = true }

-- Six feet, as a real one lifts (https://www.bendpak.com/car-lifts/two-post-lifts/). A ceiling is one storey up
Lift.HIGHEST, Lift.LEVEL = 1.8, 2.44949
local HEADROOM, CLEARANCE = 0.12, 0.25
local ALONG, ACROSS, STRAIGHT = 0.75, 0.6, 0.94
local NEAR_ALONG, NEAR_ACROSS, FEET_A_TILE = 3, 1.5, 3.9
local HALF_WIDTH, HALF_LENGTH = 2, 2
local BOLTS = { "Base.NutsBolts", 4 }
local TOOLS = { "Base.Wrench", "Base.Hammer" }

local function facing(item)
    local angle = math.rad(item:getWorldZRotation())
    return math.sin(angle), -math.cos(angle)
end

local function stand(vehicle, object)
    local nose = vehicle:getAreaCenter("Engine")
    if not nose then return nil end
    local dx, dy = facing(object:getItem())
    local x, y = vehicle:getX() - object:getWorldPosX(), vehicle:getY() - object:getWorldPosY()
    local nx, ny = nose:getX() - vehicle:getX(), nose:getY() - vehicle:getY()
    local far = math.sqrt(nx * nx + ny * ny)
    if far == 0 then return nil end
    local straight = (nx * dx + ny * dy) / far
    return { ahead = (x * dx + y * dy) * (straight < 0 and -1 or 1), aside = math.abs(x * dy - y * dx), straight = math.abs(straight) }
end

function Lift.over(vehicle, object)
    local at = stand(vehicle, object)
    return at ~= nil and math.abs(at.ahead) <= ALONG and at.aside <= ACROSS and at.straight >= STRAIGHT
end

function Lift.look(x, y, z, reach)
    local found = { pieces = {} }
    for sx = math.floor(x - reach), math.floor(x + reach) do
        for sy = math.floor(y - reach), math.floor(y + reach) do
            local square = getCell():getGridSquare(sx, sy, z)
            local objects = square and square:getWorldObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                local object = objects:get(i)
                local item = object:getItem()
                local type = item and item:getFullType()
                if IS_PIECE[type] then
                    found.pieces[type] = found.pieces[type] or {}
                    table.insert(found.pieces[type], { item = item, object = object })
                elseif type == Lift.ITEM then
                    found.lift = found.lift or { item = item, object = object }
                elseif type == Lift.ARMS then
                    found.arms = found.arms or { item = item, object = object }
                end
            end
        end
    end
    return found
end

function Lift.under(vehicle)
    local kind = R.kindOf(vehicle)
    if not kind or not R.Shop.LIGHT[kind] then return nil end
    local found = Lift.look(vehicle:getX(), vehicle:getY(), math.floor(vehicle:getZ()), ALONG)
    if not found.lift or not found.arms or not Lift.over(vehicle, found.lift.object) then return nil end
    return found
end

function Lift.beside(vehicle)
    local kind = R.kindOf(vehicle)
    if not kind or not R.Shop.LIGHT[kind] then return nil end
    local lift = Lift.look(vehicle:getX(), vehicle:getY(), math.floor(vehicle:getZ()), NEAR_ALONG).lift
    local at = lift and stand(vehicle, lift.object)
    if not at or math.abs(at.ahead) > NEAR_ALONG or at.aside > NEAR_ACROSS then return nil end
    if at.aside > ACROSS or at.straight < STRAIGHT then return "LiftAskew" end
    if math.abs(at.ahead) <= ALONG then return nil end
    return at.ahead > 0 and "LiftBack" or "LiftForward", math.floor(math.abs(at.ahead) * FEET_A_TILE + 0.5)
end

function Lift.isUp(vehicle)
    local found = Lift.under(vehicle)
    return found ~= nil and (found.arms.item:getModData().up or 0) > 0
end

function Lift.height(vehicle)
    local x, y, z = math.floor(vehicle:getX()), math.floor(vehicle:getY()), math.floor(vehicle:getZ())
    local above, here = getCell():getGridSquare(x, y, z + 1), getCell():getGridSquare(x, y, z)
    if not here or here:isOutside() and not (above and above:hasFloor()) then return Lift.HIGHEST end
    if above and not above:hasFloor() and above:getRoom() then return Lift.HIGHEST end
    local tall = vehicle:getScript():getExtents():y() + CLEARANCE
    return math.max(0, math.min(Lift.HIGHEST, Lift.LEVEL - HEADROOM - tall))
end

local function occupied(vehicle)
    for seat = 0, vehicle:getMaxPassengers() - 1 do
        if vehicle:getCharacter(seat) then return true end
    end
    return false
end

function Lift.why(vehicle)
    if vehicle:getVehicleTowing() or vehicle:getVehicleTowedBy() then return "LiftTowed" end
    if occupied(vehicle) then return "LiftInside" end
    if math.abs(vehicle:getCurrentSpeedKmHour()) > 1 then return "LiftMoving" end
    if not R.Cold.outlet(vehicle) then return "LiftPower" end
    return nil
end

local function set(vehicle, found, up)
    found.arms.item:getModData().up = up
    if isServer() then found.arms.object:setOffZ(up / Lift.LEVEL) end
    R.Server.tellLift(vehicle, up)
end

function Lift.raise(vehicle)
    local found = Lift.under(vehicle)
    if not found or (found.arms.item:getModData().up or 0) > 0 or Lift.why(vehicle) then return false end
    set(vehicle, found, Lift.height(vehicle))
    return true
end

function Lift.lower(vehicle)
    local found = Lift.under(vehicle)
    if not found or (found.arms.item:getModData().up or 0) == 0 then return false end
    set(vehicle, found, 0)
    return true
end

function Lift.stuck(item)
    local type = item:getFullType()
    return type == Lift.ITEM or type == Lift.ARMS
end

-- Forced by the game: a floor without a FootstepMaterial counts as concrete, as its footsteps do
local function onConcrete(square)
    local floor = square:getFloor()
    local material = floor and floor:getProperties():get("FootstepMaterial")
    return floor ~= nil and (material == nil or material == "Concrete")
end

local function walled(from, to)
    return from ~= nil and from:isWallTo(to)
end

function Lift.fits(x, y, z, dx, dy)
    local cx, cy = math.floor(x), math.floor(y)
    local behind = {}
    for along = -HALF_LENGTH, HALF_LENGTH do
        local before
        for across = -HALF_WIDTH, HALF_WIDTH do
            local post = math.abs(across) == HALF_WIDTH
            if along == 0 or not post then
                local square = getCell():getGridSquare(cx + dx * along + dy * across, cy + dy * along + dx * across, z)
                if not square or not square:isFree(false) or walled(before, square) or walled(behind[across], square) then return "LiftRoom" end
                if math.abs(along) < 2 and not onConcrete(square) then return "LiftConcrete" end
                before, behind[across] = square, square
            end
        end
    end
    local around = Lift.look(x, y, z, 4)
    return around.lift and "LiftRoom" or nil
end

function Lift.place(x, y, z, dx, dy)
    x, y = math.floor(x) + 0.5, math.floor(y) + 0.5
    Hoist.put(instanceItem(Lift.ITEM), x, y, z, 0, dx, dy)
    Hoist.put(instanceItem(Lift.ARMS), x, y, z, 0, dx, dy)
end

local function gather(character, x, y, z)
    local ground, bag, list, short = Lift.look(x, y, z, Lift.REACH).pieces, character:getInventory(), {}, {}
    for _, piece in ipairs(Lift.PIECES) do
        local type, left = piece[1], piece[2]
        for _, entry in ipairs(ground[type] or {}) do
            if left > 0 then list[#list + 1], left = entry, left - 1 end
        end
        local holders = { bag }
        for _, bed in ipairs(Hoist.look(x, y, z).beds) do holders[#holders + 1] = bed.container end
        for _, holder in ipairs(holders) do
            local items = holder:getAllTypeRecurse(type)
            for i = 0, items:size() - 1 do
                if left > 0 then list[#list + 1], left = { item = items:get(i), container = items:get(i):getContainer() }, left - 1 end
            end
        end
        if left > 0 then short[#short + 1] = getItemNameFromFullType(type) end
    end
    return list, short
end

local function toolsMissing(character, bolts)
    local names, bag = {}, character:getInventory()
    for _, tool in ipairs(TOOLS) do
        if bag:getItemCountRecurse(tool) < 1 then names[#names + 1] = getItemNameFromFullType(tool) end
    end
    if bolts and bag:getItemCountRecurse(BOLTS[1]) < BOLTS[2] then names[#names + 1] = getItemNameFromFullType(BOLTS[1]) .. " x" .. BOLTS[2] end
    return #names > 0 and table.concat(names, ", ") or nil
end

local function burdened(x, y, z)
    local arms = Lift.look(x, y, z, 1).arms
    return arms ~= nil and (arms.item:getModData().up or 0) > 0
end

Lift.WORKS = {
    setUp = { hours = { 3, 6 }, why = function(character, x, y, z, dx, dy)
        local _, short = gather(character, x, y, z)
        if #short > 0 then return "Need", table.concat(short, ", ") end
        local tools = toolsMissing(character, true)
        if tools then return "Need", tools end
        return Lift.fits(x, y, z, dx, dy)
    end, run = function(character, x, y, z, dx, dy)
        for _, entry in ipairs((gather(character, x, y, z))) do Hoist.takeUp(entry) end
        local bag = character:getInventory()
        for _ = 1, BOLTS[2] do
            local bolt = bag:getFirstTypeRecurse(BOLTS[1])
            Hoist.takeUp({ item = bolt, container = bolt:getContainer() })
        end
        Lift.place(x, y, z, dx, dy)
    end },
    takeApart = { hours = { 1.5, 3 }, why = function(character, x, y, z)
        if not Lift.look(x, y, z, 1).lift then return "LiftGone" end
        if burdened(x, y, z) then return "LiftUp" end
        local tools = toolsMissing(character)
        if tools then return "Need", tools end
        return nil
    end, run = function(_, x, y, z)
        local found = Lift.look(x, y, z, 1)
        local cx, cy = found.lift.object:getWorldPosX(), found.lift.object:getWorldPosY()
        local dx, dy = facing(found.lift.item)
        dx, dy = math.floor(dx + 0.5), math.floor(dy + 0.5)
        Hoist.takeUp(found.lift)
        if found.arms then Hoist.takeUp(found.arms) end
        Hoist.put(instanceItem(Lift.COLUMN), cx - dy * 1.5, cy + dx * 1.5, z, 0, dx, dy)
        Hoist.put(instanceItem(Lift.COLUMN), cx + dy * 1.5, cy - dx * 1.5, z, 0, dx, dy)
        Hoist.put(instanceItem(Lift.ARM_SET), cx, cy, z, 0, dx, dy)
        Hoist.put(instanceItem(Lift.PUMP), cx - dy * 0.8, cy + dx * 0.8, z, 0, dx, dy)
    end },
}

function Lift.hours(work, level)
    local range = Lift.WORKS[work].hours
    return range[2] - (range[2] - range[1]) * math.min(level, 10) / 10
end
