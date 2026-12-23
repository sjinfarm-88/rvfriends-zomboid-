require "RVFRoadworthy_Client"
require "Vehicles/ISUI/ISVehicleMenu"
require "Vehicles/ISUI/ISVehiclePartMenu"

local R = RVFRoadworthy
local Clicks = {}
R.DashClicks = Clicks

function Clicks.lights(player) ISVehicleMenu.onToggleHeadlights(player) end
function Clicks.heat(player) ISVehicleMenu.onToggleHeater(player) end
function Clicks.trunk(player) ISVehicleMenu.onToggleTrunkLocked(player) end
function Clicks.lock(player, vehicle) ISVehiclePartMenu.onLockDoors(player, vehicle, not vehicle:isAnyDoorLocked()) end

function Clicks.radio(player, vehicle)
    local radio = vehicle:getPartById("Radio")
    local device = radio and radio:getInventoryItem() and radio:getDeviceData()
    if not device then return end
    getSoundManager():playUISound("VehicleRadioButton")
    local open = ISRadioWindow.isActive(player, radio)
    if device:getIsTurnedOn() then device:setIsTurnedOn(false) elseif not open then ISVehicleMenu.onSignalDevice(player, radio) end
    if open then ISRadioWindow.closeIfActive(player, radio) end
end

-- Holds the speed the vehicle has now; Shift with W and S changes it, as ever
function Clicks.cruise(_, vehicle)
    if vehicle:isRegulator() then return vehicle:setRegulator(false) end
    if not vehicle:isEngineRunning() then return end
    vehicle:setRegulatorSpeed(vehicle:getCurrentSpeedForRegulator())
    vehicle:setRegulator(true)
end

-- What a click on the lock does: its right half starts the engine, its left half puts the key in and takes it out
function Clicks.keyDoes(player, vehicle, right)
    if vehicle:isEngineRunning() then return "stop" end
    if vehicle:isEngineStarted() then return nil end
    if vehicle:isHotwired() then return "start" end
    if vehicle:isKeysInIgnition() then return right and "start" or "out" end
    return player:getInventory():haveThisKeyId(vehicle:getKeyId()) and "insert" or "start"
end

function Clicks.key(player, vehicle, right)
    local does = Clicks.keyDoes(player, vehicle, right)
    if does == "stop" then
        ISVehicleMenu.onShutOff(player)
    elseif does == "start" then
        ISVehicleMenu.onStartEngine(player)
    elseif does then
        vehicle:setKeysInIgnition(does == "insert")
    end
end

function Clicks.park(player, vehicle) R.Menu.togglePark(player, vehicle) end

function Clicks.press(name, player, vehicle, right)
    if not Clicks[name] or getGameSpeed() == 0 then return end
    if getGameSpeed() > 1 then setGameSpeed(1) end
    Clicks[name](player, vehicle, right)
end
