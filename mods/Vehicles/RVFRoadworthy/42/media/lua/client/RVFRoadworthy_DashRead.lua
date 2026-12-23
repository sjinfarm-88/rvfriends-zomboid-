require "RVFRoadworthy_Client"

local R = RVFRoadworthy
local Read = {}
R.DashRead = Read

local MPH, MILES_TO_KM = 0.621371, 1.609344
local LOOK_AT_DOORS_MS = 500
local WORN_BRAKES = 20
local BRAKES = { "BrakeFrontLeft", "BrakeFrontRight", "BrakeRearLeft", "BrakeRearRight" }
local LOOKS = { semi = "semi", bus = "bus", truck = "bus", coach = "bus", armytruck = "army", car = "car" }

local function share(value, low, high)
    return math.max(0, math.min(1, (value - low) / (high - low)))
end

function Read.look(vehicle)
    local kind = R.kindOf(vehicle) or R.petrolKind(vehicle:getScript():getName())
    return LOOKS[kind] or "pickup"
end

function Read.powered(vehicle)
    return vehicle:isEngineRunning() or vehicle:isStarting() or vehicle:isKeysInIgnition() or R.Client.warmsIntake == vehicle
end

-- Trucks and buses turn slowly: the game's 800 to 6000 is their 650 to 2150. RVF Road Physics gives the real figure
local function revs(vehicle, layout)
    if not vehicle:isEngineRunning() then return 0 end
    local real = RVFRoadPhysics_read and RVFRoadPhysics_read(vehicle)
    local turns = real and real.rpm or vehicle:getEngineSpeed()
    if layout.rpm == 3000 and not (real and real.rpm) then turns = 650 + math.max(0, turns - 800) * 1500 / 5200 end
    return share(turns, 0, layout.rpm)
end

local function fuel(vehicle)
    local tank = vehicle:getPartById("GasTank")
    if not tank or not tank:isContainer() or not tank:getContainerContentType() then return nil end
    return share(tank:getContainerContentAmount(), 0, tank:getContainerCapacity())
end

-- Our own engines have a coolant temperature in F, the others the game's 0 to 100
local function heat(vehicle, snap)
    if snap and snap.coolant then return share(snap.coolant, 100, 240) end
    local engine = vehicle:getPartById("Engine")
    return share(engine and engine:getModData().temperature or 0, 0, 150)
end

local function brakesWorn(vehicle)
    for _, id in ipairs(BRAKES) do
        local part = vehicle:getPartById(id)
        if part and (not part:getInventoryItem() or part:getCondition() < WORN_BRAKES) then return true end
    end
    return false
end

local function doorOpen(vehicle)
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local door = part:getDoor()
        if door and door:isOpen() and part:getInventoryItem() then return true end
    end
    return false
end

local slow = {}

local function slowly(vehicle, ms)
    if slow.vehicle ~= vehicle or ms - slow.at > LOOK_AT_DOORS_MS then
        slow = { vehicle = vehicle, at = ms, door = doorOpen(vehicle), brake = brakesWorn(vehicle) }
    end
    return slow
end

local function hasCode(snap, pids)
    for _, code in ipairs(snap.codes) do
        if code.active and pids[code.pid] then return true end
    end
    return false
end

local OIL, HOT = { [100] = true }, { [110] = true, [111] = true }

-- The nine warning lights. Those of the engine stay dark while another mod looks after it
function Read.lamps(vehicle, snap, ms, sincePower)
    local found, on = slowly(vehicle, ms), {}
    local belt = RVFSeatBelts and RVFSeatBelts.Client
    on.belt = belt ~= nil and belt.lampOn() == true
    on.batt = vehicle:getBatteryCharge() < 0.2 or snap ~= nil and vehicle:isEngineRunning() and (snap.charging or 1) < R.Parts.COVERS
    on.brake = found.brake or snap ~= nil and (snap.parked == true or snap.lowAir == true or (snap.used.brakePads or 0) >= 1)
    on.door = found.door
    if not snap then return on end
    on.wrench = #snap.due > 0
    local waits = snap.cold and snap.cold.wait or 0
    on.wait = not vehicle:isEngineRunning() and (R.Client.warmsIntake == vehicle or waits > 0 and sincePower < waits * 1000)
    local lamps = snap.lamps
    if not lamps then return on end
    on.water = lamps.water == true and not on.wait
    on.oil = lamps.oil or lamps.stop and hasCode(snap, OIL)
    on.temp = lamps.temp or lamps.stop and hasCode(snap, HOT)
    on.check = lamps.check or lamps.stop
    return on
end

-- Everything the needles stand at, 0 to 1; without power they rest
function Read.needles(vehicle, snap, layout, metric)
    local speed = math.abs(vehicle:getCurrentSpeedKmHour()) * BaseVehicle.getFakeSpeedModifier()
    local at = { speed = share(metric and speed or speed * MPH, 0, metric and layout.kmh or layout.mph), volts = 0, oil = 0, temp = 0, fuel = 0, tach = 0 }
    if snap and snap.front then at.front, at.rear = share(snap.front, 0, 150), share(snap.rear, 0, 150) end
    if not Read.powered(vehicle) then return at end
    at.tach = revs(vehicle, layout)
    at.volts = share(R.Client.volts(vehicle), 10, 16)
    at.oil = share(vehicle:isEngineRunning() and snap and snap.oil or R.Client.oilPsi(vehicle), 0, 80)
    at.temp, at.fuel = heat(vehicle, snap), fuel(vehicle) or 0
    return at
end

-- Six digits, the last one tenths; nil while nobody counts this vehicle's miles
function Read.odometer(snap, metric)
    if not snap then return nil end
    local tenths = math.floor(snap.miles * (metric and MILES_TO_KM or 1) * 10 + 0.001) % 1000000
    return string.format("%06d", tenths)
end

function Read.gear(vehicle)
    return vehicle:isEngineRunning() and vehicle:getTransmissionNumberLetter() or "P"
end

function Read.cruise(vehicle, metric)
    if not vehicle:isRegulator() then return nil end
    return tostring(math.floor(vehicle:getRegulatorSpeed() * (metric and 1 or MPH) + 0.5))
end

function Read.buttons(vehicle)
    local heater, radio = vehicle:getPartById("Heater"), vehicle:getPartById("Radio")
    local device = radio and radio:getInventoryItem() and radio:getDeviceData()
    return {
        lights = vehicle:getHeadlightsOn() and (vehicle:getHeadlightCanEmmitLight() and "on" or "bad") or nil,
        heat = heater and heater:getModData().active and "on" or nil,
        lock = vehicle:areAllDoorsLocked() and "on" or vehicle:isAnyDoorLocked() and "some" or nil,
        trunk = vehicle:isTrunkLocked() and "on" or nil,
        radio = device and device:getIsTurnedOn() and "on" or nil,
        cruise = vehicle:isRegulator() and "on" or nil,
    }
end
