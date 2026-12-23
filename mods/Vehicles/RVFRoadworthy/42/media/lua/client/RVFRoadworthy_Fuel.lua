require "Vehicles/ISUI/ISVehicleMenu"
require "Vehicles/ISUI/ISVehiclePartMenu"
require "ISUI/ISWorldObjectContextMenu"
require "RVFRoadworthy/Fuel"

local R = RVFRoadworthy
local Fuel = R.Fuel

local ADD, PUMP = "media/ui/vehicles/gas_refuel.png", "media/ui/vehicles/vehicle_refuel_from_pump.png"
local REACH = 2

local gamePump = ISVehiclePartMenu.getNearbyFuelPump

-- The nearest pump with the fuel that is being asked for
function ISVehiclePartMenu.getNearbyFuelPump(vehicle)
    if not R.enginesOurs() then return gamePump(vehicle) end
    local tank = vehicle:getPartById("GasTank")
    local area = tank and vehicle:getAreaCenter(tank:getArea())
    if not area then return nil end
    local wanted = Fuel.now or "petrol"
    for dy = -REACH, REACH do
        for dx = -REACH, REACH do
            local square = getCell():getGridSquare(area:getX() + dx, area:getY() + dy, vehicle:getZ())
            local objects = square and square:getObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                local object = objects:get(i)
                if object:getPipedFuelAmount() > 0 and Fuel.pumpOf(object) == wanted then return object end
            end
        end
    end
    return nil
end

-- Each works for the fuel its vehicle burns; with[name][fuel] is the same for a fuel of one's choice
local with = {}
for _, name in ipairs({ "onPumpGasoline", "onAddGasoline", "onTakeGasoline" }) do
    local game = ISVehiclePartMenu[name]
    with[name] = {}
    for _, fuel in ipairs({ "petrol", "diesel" }) do
        with[name][fuel] = function(...) return Fuel.as(fuel, game, ...) end
    end
    ISVehiclePartMenu[name] = function(player, part, ...)
        return Fuel.as(Fuel.of(part:getVehicle()), game, player, part, ...)
    end
end

local function text(fuel, key)
    return Fuel.as(fuel, function() return getText(key) end)
end

local function powered(square)
    return square:hasGridPower() or SandboxVars.AllowExteriorGenerator and square:haveElectricity()
end

local function carries(player, fuel)
    return player:getInventory():containsEvalRecurse(function(item)
        local container = item:getFluidContainer()
        return container ~= nil and container:contains(Fuel.fluid(fuel))
    end)
end

local function offer(context, slice, label, picture, work, player, part)
    if slice then slice:addSlice(label, getTexture(picture), work, player, part) else context:addOption(label, player, work, part) end
end

-- Nothing stops anybody from filling up with the wrong fuel, here as little as at a real station
local function offerOther(player, context, slice, vehicle, fuel)
    local tank = vehicle:getPartById("GasTank")
    if not tank or vehicle:isEngineStarted() or tank:getContainerContentAmount() >= tank:getContainerCapacity() then return end
    if carries(player, fuel) then
        if slice then
            offer(nil, slice, text(fuel, "ContextMenu_VehicleAddGas"), ADD, with.onAddGasoline[fuel], player, tank)
        else
            Fuel.as(fuel, ISVehiclePartMenu.doAddFuelMenu, player, tank, context)
        end
    end
    local pump = Fuel.as(fuel, ISVehiclePartMenu.getNearbyFuelPump, vehicle)
    if pump and powered(pump:getSquare()) then
        offer(context, slice, text(fuel, "ContextMenu_VehicleRefuelFromPump"), PUMP, with.onPumpGasoline[fuel], player, tank)
    end
end

local gameFill = ISVehicleMenu.FillPartMenu

function ISVehicleMenu.FillPartMenu(playerIndex, context, slice, vehicle, ...)
    local own = Fuel.of(vehicle)
    if not own then return gameFill(playerIndex, context, slice, vehicle, ...) end
    local result = Fuel.as(own, gameFill, playerIndex, context, slice, vehicle, ...)
    local player = getSpecificPlayer(playerIndex)
    if player:DistToProper(vehicle) < 4 then offerOther(player, context, slice, vehicle, Fuel.other(own)) end
    return result
end

local gameTake = ISWorldObjectContextMenu.doFillFuelMenu

function ISWorldObjectContextMenu.doFillFuelMenu(source, ...)
    return Fuel.as(Fuel.pumpOf(source), gameTake, source, ...)
end
