require "Vehicles/ISUI/ISVehicleMenu"
require "TimedActions/RVFRightVehicle"

-- Adds the three ways to put a rolled car back on its wheels to the vehicle wheel and the right-click menu.
local Upright = RVFRoadPhysics.Upright
local Menu = {}
RVFRoadPhysics.UprightMenu = Menu

local TITLE = "Put back on its wheels"
local NAMES = { push = "Push it over", jack = "Jack it up", rope = "Pull it over" }
local PICTURES = { push = "Item_GlovesLeatherBrown", jack = "Item_CarJack", rope = "Item_Rope2" }

function Menu.begin(player, vehicle, way)
    ISTimedActionQueue.clear(player)
    ISTimedActionQueue.add(ISPathFindAction:pathToNearest(player, RVFRoadPhysics_spots(vehicle)))
    ISTimedActionQueue.add(RVFRightVehicle:new(player, vehicle, way))
end

function Menu.applies(vehicle)
    return vehicle ~= nil and RVFRoadPhysics_raise ~= nil and Upright.isLying(vehicle)
end

function Menu.addSlices(menu, player, vehicle)
    local near = RVFRoadPhysics_near(vehicle:getX(), vehicle:getY(), Upright.ROPE_REACH)
    for _, way in ipairs(Upright.WAYS) do
        local ready, needs = Upright.check(way, player, vehicle, near)
        local picture = getTexture(PICTURES[way])
        if ready then
            menu:addSlice(NAMES[way], picture, Menu.begin, player, vehicle, way)
        else
            menu:addSlice(NAMES[way] .. "\nNeeds: " .. Upright.missing(needs), picture, nil)
        end
    end
end

local function tooltip(way, needs)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip:setName(NAMES[way])
    local lines = {}
    for _, one in ipairs(needs) do lines[#lines + 1] = (one.met and " <RGB:1,1,1> " or " <RGB:1,0.4,0.3> ") .. one.text end
    tip.description = table.concat(lines, " <LINE> ")
    return tip
end

function Menu.fill(context, player, vehicle)
    local near = RVFRoadPhysics_near(vehicle:getX(), vehicle:getY(), Upright.ROPE_REACH)
    local ways = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption(TITLE), ways)
    for _, way in ipairs(Upright.WAYS) do
        local ready, needs = Upright.check(way, player, vehicle, near)
        local option = ways:addOption(NAMES[way], player, Menu.begin, vehicle, way)
        option.notAvailable = not ready
        option.toolTip = tooltip(way, needs)
    end
end

local function guarded(action, ...)
    local ok, problem = pcall(action, ...)
    if not ok then print("[RVFRoadPhysics] could not offer to right a car: " .. tostring(problem)) end
end

local wheel, rightClick = ISVehicleMenu.showRadialMenuOutside, ISVehicleMenu.FillMenuOutsideVehicle

function ISVehicleMenu.showRadialMenuOutside(player, ...)
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    local before = menu.slices
    local result = wheel(player, ...)
    local vehicle = not player:getVehicle() and ISVehicleMenu.getVehicleToInteractWith(player)
    if menu.slices ~= before and Menu.applies(vehicle) then guarded(Menu.addSlices, menu, player, vehicle) end
    return result
end

function ISVehicleMenu.FillMenuOutsideVehicle(playerIndex, context, vehicle, test)
    local result = rightClick(playerIndex, context, vehicle, test)
    if not test and Menu.applies(vehicle) then guarded(Menu.fill, context, getSpecificPlayer(playerIndex), vehicle) end
    return result
end
