require "Vehicles/ISUI/ISVehicleMenu"
require "TimedActions/RVFWinchHook"
require "RVFRoadPhysics/Ropes"

local R = RVFRoadPhysics
local Winch, Ropes = R.Winch, R.Ropes
local Menu = {}
R.WinchMenu = Menu

local PICTURE = "Item_Rope2"
local STEP_AWAY = 0.6
local BESIDE_TREE = 0.9

local function add(spots, x, y, z)
    spots[#spots + 1] = x
    spots[#spots + 1] = y
    spots[#spots + 1] = z
end

local function spotsAt(target)
    local spots, x, y, z = {}, Winch.place(target)
    if not target.load then
        for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do add(spots, x + side[1] * BESIDE_TREE, y + side[2] * BESIDE_TREE, z) end
        return spots
    end
    for aside = -1, 1 do
        local spot = Winch.endOf(target.load, target.front, STEP_AWAY, aside)
        add(spots, spot:x(), spot:y(), z)
    end
    return spots
end

local function noWay(player)
    HaloTextHelper.addBadText(player, "There is no way to get there")
end

local function walkAnd(player, truck, job, target)
    local walk = ISPathFindAction:pathToNearest(player, spotsAt(target))
    walk:setOnFail(noWay, player)
    ISTimedActionQueue.add(walk)
    ISTimedActionQueue.add(RVFWinchHook:new(player, truck, job, target.load, target.front, target.x, target.y, target.z))
end

local function noseOf(truck)
    local spot = Winch.endOf(truck, true)
    return { load = truck, front = true, x = spot:x(), y = spot:y(), z = math.floor(truck:getZ() + 0.1) }
end

local function leaveSeat(player)
    local inside = player:getVehicle()
    if inside then ISVehicleMenu.onExit(player) else ISTimedActionQueue.clear(player) end
end

function Menu.take(player, truck)
    ISTimedActionQueue.clear(player)
    walkAnd(player, truck, "take", noseOf(truck))
end

function Menu.hookOn(player, truck, target)
    if Ropes.isOut(truck) then ISTimedActionQueue.clear(player) else Menu.take(player, truck) end
    walkAnd(player, truck, "tie", target)
end

function Menu.free(player, truck, rope)
    leaveSeat(player)
    walkAnd(player, truck, "free", { load = rope.load and getVehicleById(rope.load) or false, front = rope.front, x = rope.x, y = rope.y, z = rope.z })
end

local function controls(player, rope, truck)
    if rope.carrier == Winch.idOf(player) then return { { "Put the winch hook back", Ropes.drop, rope } } end
    if rope.carrier or not truck then return {} end
    return {
        rope.reels and { "Stop the winch", Ropes.reel, rope, false } or { "Reel in", Ropes.reel, rope, true },
        { "Take the hook off", Menu.free, truck, rope },
    }
end

local function squares(from, to, back, ahead)
    local count = math.floor(to - from + 0.5)
    if count == 0 then return nil end
    return string.format("%d %s %s", math.abs(count), math.abs(count) == 1 and "square" or "squares", count < 0 and back or ahead)
end

local function whereIs(truck, player)
    local along = squares(player:getY(), truck:getY(), "north", "south")
    local across = squares(player:getX(), truck:getX(), "west", "east")
    return along and across and along .. " and " .. across or along or across or "right here"
end

local function whichTruck(player, truck, here)
    local name = ISVehicleMenu.getVehicleDisplayName(truck)
    return truck == here and "this " .. name or name .. ", " .. whereIs(truck, player)
end

local function addControls(player, ropes, here, addOne)
    for _, rope in ipairs(ropes) do
        local truck = getVehicleById(rope.truck)
        for _, one in ipairs(controls(player, rope, truck)) do
            addOne(one[1], #ropes > 1 and truck and whichTruck(player, truck, here), one[2], one[3], one[4])
        end
    end
end

local function truckOfHookInHand(player)
    local rope = Ropes.carriedBy(player)
    return rope and getVehicleById(rope.truck)
end

local function targetFor(truck, vehicle, tree)
    return vehicle and Winch.toVehicle(vehicle, truck) or Winch.toTree(tree)
end

local function tooltip(why)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip.description = why
    return tip
end

local function offer(context, name, player, truck, target)
    local option = context:addOption(name, player, Menu.hookOn, truck, target)
    local why = Winch.whyNot(truck, target, player)
    if why then
        option.notAvailable = true
        option.toolTip = tooltip(why)
    end
end

function Menu.fill(context, player, vehicle, tree)
    local place = vehicle or tree:getSquare()
    local ropes = vehicle and Ropes.at(vehicle) or Ropes.atTree(place:getX() + 0.5, place:getY() + 0.5, place:getZ())
    addControls(player, ropes, vehicle, function(name, whose, action, ...)
        context:addOption(whose and name .. " (" .. whose .. ")" or name, player, action, ...)
    end)
    local truck = truckOfHookInHand(player)
    if truck and truck ~= vehicle then return offer(context, "Hook the winch on here", player, truck, targetFor(truck, vehicle, tree)) end
    if #ropes > 0 then return end
    for _, other in ipairs(Winch.trucks(place:getX(), place:getY(), vehicle)) do
        if not Ropes.isOut(other) then
            local name = ISVehicleMenu.getVehicleDisplayName(other)
            offer(context, tree and "Winch the " .. name .. " to this tree" or "Winch it to the " .. name, player, other, targetFor(other, vehicle, tree))
        end
    end
end

function Menu.addSlices(menu, player, vehicle)
    local picture = getTexture(PICTURE)
    local ropes = Ropes.at(vehicle)
    addControls(player, ropes, vehicle, function(name, whose, action, ...)
        menu:addSlice(whose and name .. "\n" .. whose or name, picture, action, player, ...)
    end)
    if player:getVehicle() then return end
    local truck = truckOfHookInHand(player)
    if truck and truck ~= vehicle then
        local target = Winch.toVehicle(vehicle, truck)
        local why = Winch.whyNot(truck, target, player)
        menu:addSlice(why and "Hook the winch on\n" .. why or "Hook the winch on here", picture, not why and Menu.hookOn or nil, player, truck, target)
    elseif #ropes == 0 and Winch.of(vehicle) then
        local why = Winch.broken(vehicle)
        menu:addSlice(why and "Winch\n" .. why or "Take the winch hook", picture, not why and Menu.take or nil, player, vehicle)
    end
end

local function guarded(action, ...)
    if not RVFRoadPhysics_works or not RVFRoadPhysics_works() then return end
    local ok, problem = pcall(action, ...)
    if not ok then print("[RVFRoadPhysics] could not offer the winch: " .. tostring(problem)) end
end

local outside, inside, rightClick = ISVehicleMenu.showRadialMenuOutside, ISVehicleMenu.showRadialMenu, ISVehicleMenu.FillMenuOutsideVehicle

local function withSlices(show, player, vehicle, ...)
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    local before = menu.slices
    local result = show(player, ...)
    if vehicle and menu.slices ~= before then guarded(Menu.addSlices, menu, player, vehicle) end
    return result
end

function ISVehicleMenu.showRadialMenuOutside(player, ...)
    return withSlices(outside, player, not player:getVehicle() and ISVehicleMenu.getVehicleToInteractWith(player), ...)
end

function ISVehicleMenu.showRadialMenu(player, ...)
    return withSlices(inside, player, player:getVehicle(), ...)
end

function ISVehicleMenu.FillMenuOutsideVehicle(playerIndex, context, vehicle, test)
    local result = rightClick(playerIndex, context, vehicle, test)
    if not test then guarded(Menu.fill, context, getSpecificPlayer(playerIndex), vehicle) end
    return result
end

local function treeIn(objects)
    for _, object in ipairs(objects) do
        if instanceof(object, "IsoTree") then return object end
    end
    return nil
end

Events.OnFillWorldObjectContextMenu.Add(function(playerIndex, context, objects, test)
    local player = getSpecificPlayer(playerIndex)
    local tree = not test and not player:getVehicle() and treeIn(objects)
    if tree then guarded(Menu.fill, context, player, nil, tree) end
end)
