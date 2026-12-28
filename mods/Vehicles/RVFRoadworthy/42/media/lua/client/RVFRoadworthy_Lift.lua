require "ISUI/ISWorldObjectContextMenu"
require "Vehicles/ISUI/ISVehicleMenu"
require "TimedActions/ISInventoryTransferAction"
require "TimedActions/ISGrabItemAction"
require "RVFRoadworthy/LiftJob"
require "RVFRoadworthy_Hoist"

local R = RVFRW
local Lift = R.Lift
local Posts = {}
R.Posts = Posts

local SPEED = Lift.HIGHEST / 5000
local LOOK_MS, NEAR = 1000, 60
local ICON = "Item_RVFRoadworthy_TwoPostLift"

local shown = {}
local lastLook, lastTick = 0, 0

local function text(key, ...)
    return getText("IGUI_RVFRoadworthy_" .. key, ...)
end

local function draw(entry)
    if entry.arms:getSquare() then entry.arms:setOffZ(entry.up / Lift.LEVEL) end
    if RVFRW_setRaised then RVFRW_setRaised(entry.vehicle, entry.up) end
end

local function hush(entry)
    if entry.sound then entry.vehicle:getEmitter():stopSoundByName(entry.sound) end
    entry.sound = nil
end

local function forget(id)
    local entry = shown[id]
    hush(entry)
    entry.up = 0
    draw(entry)
    shown[id] = nil
end

local function look()
    local seen, player = {}, getPlayer()
    if not player then return end
    local vehicles = getCell():getVehicles():iterator()
    while vehicles:hasNext() do
        local vehicle = vehicles:next()
        if math.abs(vehicle:getX() - player:getX()) < NEAR and math.abs(vehicle:getY() - player:getY()) < NEAR then
            local found = Lift.under(vehicle)
            local id = vehicle:getId()
            if found then
                local goal = found.arms.item:getModData().up or 0
                local entry = shown[id]
                if not entry or entry.vehicle ~= vehicle then
                    entry = { vehicle = vehicle, up = goal }
                    shown[id] = entry
                end
                entry.arms, entry.goal, seen[id] = found.arms.object, goal, true
                if goal > 0 and player:getVehicle() == vehicle then R.Client.send(player, "lowerLift", vehicle) end
                draw(entry)
            end
        end
    end
    for id in pairs(shown) do
        if not seen[id] then forget(id) end
    end
end

local function move(entry, step)
    local way = entry.goal > entry.up and 1 or -1
    entry.up = way > 0 and math.min(entry.goal, entry.up + step) or math.max(entry.goal, entry.up - step)
    if not entry.sound then
        entry.sound = way > 0 and "RVFLiftUp" or "RVFLiftDown"
        entry.vehicle:playSound(entry.sound)
    end
    if entry.up == entry.goal then
        hush(entry)
        entry.vehicle:playSound("RVFLiftLock")
    end
    draw(entry)
end

function Posts.tick()
    local ms = getTimestampMs()
    local passed = math.min(100, ms - lastTick)
    lastTick = ms
    if ms - lastLook >= LOOK_MS then
        lastLook = ms
        look()
    end
    for _, entry in pairs(shown) do
        if entry.up ~= entry.goal then move(entry, SPEED * passed) end
    end
end

function Posts.receive(args)
    local vehicle = getVehicleById(args.id)
    local found = vehicle and Lift.under(vehicle)
    if not found then return end
    found.arms.item:getModData().up = args.up
    local entry = shown[args.id]
    if entry then entry.goal = args.up end
end

local function command(module, name, args)
    if module == R.MODULE and name == "lift" then Posts.receive(args) end
end

function Posts.offer(player, vehicle)
    if not Lift.under(vehicle) then
        local why, feet = Lift.beside(vehicle)
        return why and { label = text("LiftRaise"), why = text(why, feet and tostring(feet)) } or nil
    end
    if Lift.isUp(vehicle) then
        return { label = text("LiftLower"), run = function() R.Client.send(player, "lowerLift", vehicle) end }
    end
    local why = Lift.why(vehicle)
    return { label = text("LiftRaise"), why = why and text(why), run = function() R.Client.send(player, "raiseLift", vehicle) end }
end

local function start(player, work, square, dx, dy)
    if AdjacentFreeTileFinder.isTileOrAdjacent(player:getCurrentSquare(), square) or luautils.walkAdj(player, square) then
        ISTimedActionQueue.add(RVFRWLiftJob:new(player, work, square:getX() + 0.5, square:getY() + 0.5, square:getZ(), dx, dy))
    end
end

local function addWork(menu, player, work, square, dx, dy, label)
    local key, a = Lift.WORKS[work].why(player, square:getX() + 0.5, square:getY() + 0.5, square:getZ(), dx, dy)
    local minutes = math.floor(Lift.hours(work, player:getPerkLevel(Perks.Mechanics)) * 60 + 0.5)
    local option = menu:addOption(label, nil, function() start(player, work, square, dx, dy) end)
    option.iconTexture = R.icon(ICON)
    option.notAvailable = key ~= nil
    option.toolTip = ISWorldObjectContextMenu.addToolTip()
    option.toolTip.description = key and text(key, a) or text("Takes", tostring(minutes))
end

local function carries(player)
    for _, piece in ipairs(Lift.PIECES) do
        if player:getInventory():getItemCountRecurse(piece[1]) > 0 then return true end
    end
    return false
end

function Posts.fill(index, context, worldObjects, test)
    local player, first = getSpecificPlayer(index), worldObjects[1]
    local square = not test and first and first:getSquare()
    if not square or player:getVehicle() then return end
    local x, y, z = square:getX() + 0.5, square:getY() + 0.5, square:getZ()
    local close = Lift.look(x, y, z, Lift.REACH)
    if Lift.look(x, y, z, 1).lift then
        addWork(context, player, "takeApart", Lift.look(x, y, z, 1).lift.object:getSquare(), 0, 1, text("LiftTakeApart"))
    elseif close.pieces[Lift.COLUMN] or carries(player) then
        local option = context:addOption(text("LiftSetUp"), nil, nil)
        option.iconTexture = R.icon(ICON)
        local sub = ISContextMenu:getNew(context)
        context:addSubMenu(option, sub)
        addWork(sub, player, "setUp", square, 0, 1, text("LiftNorthSouth"))
        addWork(sub, player, "setUp", square, 1, 0, text("LiftEastWest"))
    end
end

local showOutside = ISVehicleMenu.showRadialMenuOutside
function ISVehicleMenu.showRadialMenuOutside(player, ...)
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    local wasOpen = menu:isReallyVisible()
    showOutside(player, ...)
    local vehicle = not wasOpen and not player:getVehicle() and ISVehicleMenu.getVehicleToInteractWith(player)
    local offer = vehicle and Posts.offer(player, vehicle)
    if offer then menu:addSlice(offer.label .. (offer.why and "\n" .. offer.why or ""), R.icon(ICON), not offer.why and offer.run or nil) end
end

local fillOutside = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(index, context, vehicle, test)
    local result = fillOutside(index, context, vehicle, test)
    local offer = not test and Posts.offer(getSpecificPlayer(index), vehicle)
    if offer then
        local option = context:addOption(offer.label, nil, offer.run)
        option.iconTexture, option.notAvailable = R.icon(ICON), offer.why ~= nil
        if offer.why then
            option.toolTip = ISWorldObjectContextMenu.addToolTip()
            option.toolTip.description = offer.why
        end
    end
    return result
end

local enter = ISVehicleMenu.onEnter
function ISVehicleMenu.onEnter(player, vehicle, seat)
    if Lift.isUp(vehicle) then
        R.Client.send(player, "lowerLift", vehicle)
        HaloTextHelper.addText(player, text("LiftComesDown"))
        return
    end
    return enter(player, vehicle, seat)
end

local entering, attaching = ISEnterVehicle.isValid, ISAttachTrailerToVehicle.isValid
function ISEnterVehicle:isValid()
    return not Lift.isUp(self.vehicle) and entering(self)
end
function ISAttachTrailerToVehicle:isValid()
    return not Lift.isUp(self.vehicleA) and not Lift.isUp(self.vehicleB) and attaching(self)
end

local transfer, grab = ISInventoryTransferAction.isValid, ISGrabItemAction.isValid
function ISInventoryTransferAction:isValid()
    if self.item and Lift.stuck(self.item) then return false end
    return transfer(self)
end
function ISGrabItemAction:isValid()
    if self.item and self.item:getItem() and Lift.stuck(self.item:getItem()) then return false end
    return grab(self)
end

Events.OnTick.Add(Posts.tick)
Events.OnServerCommand.Add(command)
Events.OnFillWorldObjectContextMenu.Add(Posts.fill)
