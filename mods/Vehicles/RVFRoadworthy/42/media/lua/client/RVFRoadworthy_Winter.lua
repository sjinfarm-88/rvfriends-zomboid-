require "TimedActions/ISBaseTimedAction"
require "Vehicles/ISUI/ISVehicleMenu"
require "RVFRoadworthy_Menu"
require "RVFRoadworthy_Fuel"

local R = RVFRoadworthy
local Winter = {}
R.Winter = Winter

local UNITS_A_SECOND = 50
local LOOK_FOR_POWER_MS = 1000
local ICON = "Item_RVFRoadworthy_"

local function cold(vehicle)
    local snap = vehicle and R.Client.of(vehicle)
    return snap and snap.cold
end

-- The seconds before the starter turns, while the glow plugs or the intake heater do their work. This side of the game only
RVFRoadworthyWait = ISBaseTimedAction:derive("RVFRoadworthyWait")
local Wait = RVFRoadworthyWait

function Wait:isValid()
    return self.character:getVehicle() == self.vehicle and not self.vehicle:isEngineRunning()
end

function Wait:start() R.Client.warmsIntake = self.vehicle end

function Wait:stop()
    R.Client.warmsIntake = nil
    ISBaseTimedAction.stop(self)
end

function Wait:perform()
    R.Client.warmsIntake = nil
    ISBaseTimedAction.perform(self)
end

function Wait:new(character, vehicle, seconds)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle, o.maxTime = vehicle, seconds * UNITS_A_SECOND
    o.stopOnWalk, o.stopOnRun, o.stopOnAim = false, false, false
    return o
end

local function hasKey(player, vehicle)
    return vehicle:isKeysInIgnition() or vehicle:isHotwired() or SandboxVars.VehicleEasyUse or player:getInventory():haveThisKeyId(vehicle:getKeyId())
end

local startEngine = ISVehicleMenu.onStartEngine

function ISVehicleMenu.onStartEngine(player)
    local vehicle = player:getVehicle()
    local view = cold(vehicle)
    local wait = view and view.wait or 0
    if wait > 0 and R.Dash then wait = wait - R.Dash.secondsOfPower(vehicle) end
    if wait > 0 and vehicle:isDriver(player) and not vehicle:isEngineStarted() and vehicle:getBatteryCharge() > 0.1 and hasKey(player, vehicle) then
        ISTimedActionQueue.add(Wait:new(player, vehicle, wait))
    end
    return startEngine(player)
end

local outlets = {}

function Winter.nearPower(vehicle)
    local id, ms = vehicle:getId(), getTimestampMs()
    local last = outlets[id]
    if not last or ms - last.at > LOOK_FOR_POWER_MS then
        last = { at = ms, found = R.Cold.outlet(vehicle) ~= nil }
        outlets[id] = last
    end
    return last.found
end

local tries = {}

-- What a mechanic would say about a start that failed
local function tellTry(player, vehicle, view)
    local id, last = vehicle:getId(), view.try
    local n = last and last.n or 0
    if tries[id] and n > tries[id] then
        HaloTextHelper.addBadText(player, getText("IGUI_RVFRoadworthy_Cold_" .. last.why))
        if last.why == "blast" then vehicle:playSound("GeneratorBackfire") end
    end
    tries[id] = n
end

local waxed = nil

local function tellWax(player, vehicle, view)
    if not view.clogged then
        waxed = nil
    elseif waxed ~= vehicle then
        waxed = vehicle
        HaloTextHelper.addBadText(player, getText("IGUI_RVFRoadworthy_Cold_wax"))
    end
end

function Winter.tick()
    local player = getSpecificPlayer(0)
    local vehicle = player and player:getVehicle()
    local view = vehicle and vehicle:isDriver(player) and cold(vehicle)
    if not view then return end
    tellTry(player, vehicle, view)
    tellWax(player, vehicle, view)
end

local function offered(player, vehicle, id)
    for _, job in ipairs(R.Menu.jobs(vehicle, player)) do
        if job.id == id then return job.enabled end
    end
    return false
end

local outside = ISVehicleMenu.showRadialMenuOutside

function ISVehicleMenu.showRadialMenuOutside(player, ...)
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    local wasOpen = menu:isReallyVisible()
    outside(player, ...)
    local vehicle = not wasOpen and not player:getVehicle() and ISVehicleMenu.getVehicleToInteractWith(player)
    if vehicle and cold(vehicle) and offered(player, vehicle, "plugIn") then
        menu:addSlice(R.Menu.jobName("plugIn"), getTexture(ICON .. "EngineWarmer"), R.Menu.start, player, vehicle, "plugIn")
    end
end

local function fillAndTreat(player, tank)
    R.Menu.start(player, tank:getVehicle(), "treatFuel")
    ISVehiclePartMenu.onPumpGasoline(player, tank)
end

local fillParts = ISVehicleMenu.FillPartMenu

-- At a diesel pump with a bottle in the bag, one pick does both
function ISVehicleMenu.FillPartMenu(playerIndex, context, slice, vehicle, ...)
    local result = fillParts(playerIndex, context, slice, vehicle, ...)
    local player, tank = getSpecificPlayer(playerIndex), vehicle:getPartById("GasTank")
    if not tank or not cold(vehicle) or vehicle:isEngineStarted() or tank:getContainerContentAmount() >= tank:getContainerCapacity() then return result end
    if not offered(player, vehicle, "treatFuel") or not R.Fuel.as("diesel", ISVehiclePartMenu.getNearbyFuelPump, vehicle) then return result end
    local label, picture = getText("IGUI_RVFRoadworthy_FillAndTreat"), getTexture(ICON .. "WinterAdditive")
    if slice then slice:addSlice(label, picture, fillAndTreat, player, tank) else context:addOption(label, player, fillAndTreat, tank).iconTexture = picture end
    return result
end

Events.OnTick.Add(Winter.tick)
