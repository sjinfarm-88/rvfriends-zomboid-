require "Vehicles/TimedActions/ISStartVehicleEngine"
require "RVFRoadworthy/State"

-- The game turns the key. Here a worn starter only clicks, and in the cold a diesel may not catch
local R = RVFRoadworthy
local Cold, State = R.Cold, R.State

local GAME_COLD = { quality = 65, celsius = 2 }
local CAB_HEAT = 60

local game = ISStartVehicleEngine.complete

-- The game's own odds, without the part for the cold that ours stand in for
local function gameWouldStart(vehicle)
    local quality = vehicle:getEngineQuality()
    return SandboxVars.VehicleEasyUse or ZombRandFloat(0, 1) * (quality + 50) > 31
end

local function warmCab(vehicle, state, engine)
    if (state.heat or 0) < Cold.WARM then return end
    local data = engine:getModData()
    if (tonumber(data.temperature) or 0) >= CAB_HEAT then return end
    data.temperature = CAB_HEAT
    vehicle:transmitPartModData(engine)
end

local function drainBattery(vehicle)
    local part = vehicle:getPartById("Battery")
    local battery = part and part:getInventoryItem()
    if not battery then return end
    battery:setUsedDelta(math.max(0, battery:getCurrentUsesFloat() - Cold.BATTERY.aTry))
    vehicle:transmitPartUsedDelta(part)
end

local function started(vehicle)
    return vehicle:isEngineStarted() and vehicle:isEngineWorking()
end

local function click(vehicle, state)
    if not state or not started(vehicle) or R.Parts.cranks(state) then return false end
    vehicle:engineDoStartingFailed()
    R.Server.changed(vehicle)
    return true
end

function ISStartVehicleEngine:complete()
    local vehicle = self.character:getVehicle()
    local kind = vehicle and R.enginesOurs() and R.kindOf(vehicle)
    local engine = kind and R.engineOf(kind) and vehicle:getPartById("Engine")
    local charge = engine and vehicle:getBatteryCharge() or 0
    if not engine or vehicle:isEngineStarted() or vehicle:isEngineRunning() or charge <= 0.1 or engine:getCondition() <= 0 then return game(self) end
    local state = R.Server.step(vehicle)
    local result = game(self)
    if click(vehicle, state) or not state or not started(vehicle) or not R.KINDS[kind].diesel then return result end
    if state.sprayed or Cold.soaked(state) then
        if not Cold.try(state, charge, engine:getCondition()) then
            vehicle:engineDoStartingFailed()
            drainBattery(vehicle)
        elseif vehicle:getEngineQuality() < GAME_COLD.quality and getClimateManager():getTemperature() <= GAME_COLD.celsius then
            if gameWouldStart(vehicle) then vehicle:engineDoStartingSuccess() else vehicle:engineDoStartingFailed() end
        end
    end
    warmCab(vehicle, state, engine)
    R.Server.changed(vehicle)
    return result
end
