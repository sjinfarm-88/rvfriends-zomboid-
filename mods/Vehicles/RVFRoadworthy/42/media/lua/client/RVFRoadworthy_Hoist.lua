require "ISUI/ISWorldObjectContextMenu"
require "TimedActions/ISInventoryTransferAction"
require "TimedActions/ISGrabItemAction"
require "RVFRoadworthy/HoistJob"
require "RVFRoadworthy_Menu"
require "RVFRoadworthy_Rig"

-- What a player can do with engines that are out of their vehicles: by looking at one, or from the truck that carries it
local R = RVFRoadworthy
local Hoist, Jobs = R.Hoist, R.Jobs
local Lifts = {}
R.Lifts = Lifts

local CLOSE = 1.6
local ICONS = { down = "Item_RVFRoadworthy_EnginePallet", load = "Item_RVFRoadworthy_LooseEngine", lift = "Item_RVFRoadworthy_EngineHoist", rebuild = "Item_RVFRoadworthy_EngineKit" }

local function text(key, ...)
    return getText("IGUI_RVFRoadworthy_" .. key, ...)
end

function Lifts.name(entry)
    return text("EngineFacts", Hoist.name(entry.engine.id), R.Rig.grouped(entry.engine.miles), tostring(math.floor(entry.engine.condition)))
end

function Lifts.start(player, work, entry)
    local x, y, z = entry.x, entry.y, entry.z
    if AdjacentFreeTileFinder.isTileOrAdjacent(player:getCurrentSquare(), entry.square) or luautils.walkAdj(player, entry.square) then
        ISTimedActionQueue.add(RVFRoadworthyEngineJob:new(player, work, entry.item:getID(), x, y, z, work == "rebuild" and entry.engine.work or 0))
    end
end

local function placed(entry)
    if entry.vehicle then
        entry.x, entry.y, entry.z, entry.square = entry.vehicle:getX(), entry.vehicle:getY(), math.floor(entry.vehicle:getZ()), entry.vehicle:getSquare()
    else
        entry.x, entry.y, entry.square = entry.object:getWorldPosX(), entry.object:getWorldPosY(), entry.object:getSquare()
        entry.z = entry.square:getZ()
    end
    return entry
end

-- All that can be done with one engine: { work, label, icon, why, run }
function Lifts.works(player, entry, look)
    local list = {}
    placed(entry)
    for _, work in ipairs(Hoist.WORK_ORDER) do
        if Hoist.offers(work, entry) then
            local key, a, b = Hoist.why(player, work, entry, look)
            local hours = Hoist.hours(work, player:getPerkLevel(Perks.Mechanics)) * (1 - (work == "rebuild" and entry.engine.work or 0))
            list[#list + 1] = { work = work, label = text("Engine_" .. work), icon = ICONS[work], why = key and text(key, a, b) or nil,
                minutes = math.max(1, math.floor(hours * 60 + 0.5)), run = function() Lifts.start(player, work, entry) end }
        end
    end
    return list
end

local function told(offer)
    return offer.why or text("Takes", tostring(offer.minutes))
end

local function addEngine(context, player, entry, look)
    local works = Lifts.works(player, entry, look)
    if #works == 0 then return end
    local option = context:addOption(Lifts.name(entry), nil, nil)
    option.iconTexture = getTexture("Item_RVFRoadworthy_LooseEngine")
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(option, sub)
    for _, offer in ipairs(works) do
        local line = sub:addOption(offer.label, nil, offer.run)
        line.iconTexture = getTexture(offer.icon)
        line.notAvailable = offer.why ~= nil
        line.toolTip = ISWorldObjectContextMenu.addToolTip()
        line.toolTip.description = told(offer)
    end
end

function Lifts.fill(index, context, worldObjects, test)
    if test or not RVFVehicles then return end
    local player, first = getSpecificPlayer(index), worldObjects[1]
    local square = first and first:getSquare()
    if not square or player:getVehicle() then return end
    local x, y = square:getX() + 0.5, square:getY() + 0.5
    local look = Hoist.look(x, y, square:getZ())
    for _, entry in ipairs(look.engines) do
        if entry.object and math.abs(entry.object:getWorldPosX() - x) <= CLOSE and math.abs(entry.object:getWorldPosY() - y) <= CLOSE then
            addEngine(context, player, entry, look)
        end
    end
end

-- For the vehicle's own menus: engines in its bed, and those on hoists or pallets around it
function Lifts.around(vehicle)
    if not RVFVehicles then return {}, nil end
    local look, list = Hoist.lookBy(vehicle), {}
    for _, entry in ipairs(look.engines) do
        if not entry.vehicle or entry.vehicle == vehicle then list[#list + 1] = entry end
    end
    return list, look
end

local function addSlices(menu, player, vehicle)
    local engines, look = Lifts.around(vehicle)
    for _, entry in ipairs(engines) do
        for _, offer in ipairs(Lifts.works(player, entry, look)) do
            menu:addSlice(offer.label .. "\n" .. Hoist.name(entry.engine.id) .. "\n" .. told(offer), getTexture(offer.icon), not offer.why and offer.run or nil)
        end
    end
end

local showOutside = ISVehicleMenu.showRadialMenuOutside
function ISVehicleMenu.showRadialMenuOutside(player, ...)
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    local wasOpen = menu:isReallyVisible()
    showOutside(player, ...)
    local vehicle = not wasOpen and not player:getVehicle() and ISVehicleMenu.getVehicleToInteractWith(player)
    if vehicle then addSlices(menu, player, vehicle) end
end

local fillOutside = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(index, context, vehicle, test)
    local result = fillOutside(index, context, vehicle, test)
    local engines, look = Lifts.around(vehicle)
    for _, entry in ipairs(test and {} or engines) do
        if entry.vehicle then addEngine(context, getSpecificPlayer(index), entry, look) end
    end
    return result
end

local transfer, grab = ISInventoryTransferAction.isValid, ISGrabItemAction.isValid

function ISInventoryTransferAction:isValid()
    if self.item and Hoist.stuck(self.item) then return false end
    return transfer(self)
end

function ISGrabItemAction:isValid()
    if self.item and self.item:getItem() and Hoist.stuck(self.item:getItem()) then return false end
    return grab(self)
end

Events.OnFillWorldObjectContextMenu.Add(Lifts.fill)
