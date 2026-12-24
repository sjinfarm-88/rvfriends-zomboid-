require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"

local R = RVFRW
local Air = R.Air
local Client = {}
R.Client = Client

local ASK_MS = 3000
local RELEASE_MS = 500
local REFUSED_MS = 4000

local seen, asked, logs = {}, {}, {}
local triedRelease, toldRefused, buzzer = 0, 0, nil
local toldAir, toldFuel
local toldExhaust = {}

function Client.send(player, command, vehicle, args)
    args = args or {}
    args.id = vehicle:getId()
    if isClient() then
        sendClientCommand(player, R.MODULE, command, args)
    elseif R.Server then
        R.Server.command(R.MODULE, command, player, args)
    end
end

function Client.of(vehicle)
    local snap = seen[vehicle:getId()]
    if snap and snap.kind == R.kindOf(vehicle) then return snap end
    return nil
end

-- Asks for a vehicle's state; the answer is there by the next look at it
function Client.ask(player, vehicle)
    local id, ms = vehicle:getId(), getTimestampMs()
    if not R.kindOf(vehicle) or ms - (asked[id] or -ASK_MS) < ASK_MS then return end
    asked[id] = ms
    Client.send(player, "look", vehicle)
end

function Client.receiveLog(args)
    logs[args.id] = args
end

-- The vehicle's service log. Asks for it again whenever a line has been added; nil until the first answer
function Client.log(player, vehicle)
    local id, ms = vehicle:getId(), getTimestampMs()
    local log, snap = logs[id], Client.of(vehicle)
    if log and log.kind ~= R.kindOf(vehicle) then log = nil end
    local stale = not log or snap and snap.logged ~= log.logged
    if stale and ms - (asked["log" .. id] or -ASK_MS) >= ASK_MS then
        asked["log" .. id] = ms
        Client.send(player, "log", vehicle)
        log = logs[id]
    end
    return log and log.lines
end

local powers = {}

local function apply(vehicle, snap)
    if snap.power and isClient() then
        powers[vehicle:getId()] = powers[vehicle:getId()] or {}
        R.setPower(vehicle, powers[vehicle:getId()], snap.power)
    end
    if RVFRW_setBrakes then RVFRW_setBrakes(vehicle, snap.pedal, snap.springs, snap.towed) end
    if RVFRW_setLimit then RVFRW_setLimit(vehicle, snap.def and snap.def.crawls and R.Exhaust.CRAWL_KMH or 0) end
end

local function heard(vehicle, before, snap)
    if not before then return end
    if snap.parked and not before.parked then vehicle:playSound("RVFAirBrakeSet") end
    if before.parked and not snap.parked then vehicle:playSound("RVFAirBrakeRelease") end
    if (snap.purges or 0) > (before.purges or 0) then vehicle:playSound("RVFAirDryerPurge") end
end

-- Online, the engine a swap has put in is news to this client
local function fitted(vehicle, snap)
    if not isClient() or not snap.fitted then return end
    local data = vehicle:getModData()
    data.RVFRoadworthy = data.RVFRoadworthy or {}
    local engine = data.RVFRoadworthy.engine
    if engine and engine.id == snap.fitted then return end
    data.RVFRoadworthy.engine = { id = snap.fitted, diesel = R.KINDS[snap.kind].diesel }
    if RVFVehicles then RVFVehicles.refresh(vehicle) end
end

function Client.receive(args)
    local vehicle = getVehicleById(args.id)
    if not vehicle then return end
    local before = Client.of(vehicle)
    fitted(vehicle, args.snap)
    seen[args.id] = args.snap
    apply(vehicle, args.snap)
    heard(vehicle, before, args.snap)
end

function Client.command(module, command, args)
    if module ~= R.MODULE then return end
    if command == "snapshot" then Client.receive(args) elseif command == "log" then Client.receiveLog(args) end
end

local function say(player, key, ...)
    HaloTextHelper.addText(player, getText(key, ...))
end

local function release(player, vehicle, snap)
    local ms = getTimestampMs()
    if ms - triedRelease < RELEASE_MS then return end
    triedRelease = ms
    if math.min(snap.front, snap.rear) >= Air.LOW then
        Client.send(player, "release", vehicle)
    elseif ms - toldRefused > REFUSED_MS then
        toldRefused = ms
        say(player, "IGUI_RVFRoadworthy_BuildAir", tostring(math.min(snap.front, snap.rear)))
    end
end

local function buzz(vehicle, on)
    if on and not buzzer then
        buzzer = { vehicle = vehicle, sound = vehicle:getEmitter():playSound("RVFLowAirBuzzer") }
    elseif buzzer and (not on or buzzer.vehicle ~= vehicle) then
        buzzer.vehicle:getEmitter():stopSound(buzzer.sound)
        buzzer = nil
    end
end

-- Once for every time the engine stands still with air in its fuel
local function tellAirInFuel(player, vehicle, snap)
    if vehicle:isEngineRunning() or not snap.airInFuel then
        toldAir = nil
    elseif toldAir ~= vehicle then
        toldAir = vehicle
        say(player, "IGUI_RVFRoadworthy_AirInFuel")
    end
end

local EXHAUST = { "crawls", "empty", "low" }

local function tellExhaustFluid(player, vehicle, snap)
    local now
    for i = #EXHAUST, 1, -1 do if snap.def and snap.def[EXHAUST[i]] then now = EXHAUST[i] end end
    if now and (toldExhaust.vehicle ~= vehicle or toldExhaust.word ~= now) then say(player, "IGUI_RVFRoadworthy_Exhaust_" .. now) end
    toldExhaust.vehicle, toldExhaust.word = vehicle, now
end

-- Once a drive, as soon as the engine burns what it shouldn't
local function tellWrongFuel(player, vehicle, snap)
    if not snap.wrongFuel then
        toldFuel = nil
    elseif toldFuel ~= vehicle and vehicle:isEngineRunning() then
        toldFuel = vehicle
        say(player, R.KINDS[snap.kind].diesel and "IGUI_RVFRoadworthy_GasInDiesel" or "IGUI_RVFRoadworthy_DieselInGas")
    end
end

function Client.tick()
    local player = getSpecificPlayer(0)
    local vehicle = player and player:getVehicle()
    if not vehicle or not vehicle:isDriver(player) then
        if buzzer then buzz(buzzer.vehicle, false) end
        return
    end
    local snap = Client.of(vehicle)
    if not snap then return Client.ask(player, vehicle) end
    tellAirInFuel(player, vehicle, snap)
    tellWrongFuel(player, vehicle, snap)
    tellExhaustFluid(player, vehicle, snap)
    if not snap.front then return end
    buzz(vehicle, snap.lowAir and vehicle:isEngineRunning())
    if snap.parked and RVFRW_onThrottle and RVFRW_onThrottle(vehicle) and vehicle:isEngineRunning() then
        release(player, vehicle, snap)
    end
end

function Client.volts(vehicle)
    local charging = vehicle:isEngineRunning() and (Client.of(vehicle) or {}).charging or 1
    if vehicle:isEngineRunning() and charging >= R.Parts.COVERS then return 11.8 + 2.3 * charging end
    return 11.8 + 0.9 * vehicle:getBatteryCharge()
end

function Client.oilPsi(vehicle)
    if not vehicle:isEngineRunning() then return 0 end
    local engine = vehicle:getPartById("Engine")
    local health = engine and engine:getCondition() / 100 or 1
    local revs = math.max(0, math.min(1, (vehicle:getEngineSpeed() - 700) / 1100))
    local holds = (Client.of(vehicle) or {}).oilHolds or 1
    return math.floor((20 + 35 * revs) * (0.5 + 0.5 * health) * holds + 0.5)
end

-- For dashboards. Read-only; nil when this mod has nothing to say about the vehicle yet
function R.readings(vehicle)
    local snap = Client.of(vehicle)
    if not snap then
        local player = getSpecificPlayer(0)
        if player then Client.ask(player, vehicle) end
        return nil
    end
    return {
        kind = snap.kind, front = snap.front, rear = snap.rear, trailer = snap.trailer, lowAir = snap.lowAir,
        parked = snap.parked, springs = snap.springs, miles = snap.miles, engineHours = snap.engineHours,
        boost = snap.boost or 1, oil = Client.oilPsi(vehicle), lamps = snap.lamps, power = snap.power, coolant = snap.coolant, volts = Client.volts(vehicle), def = snap.def,
        codes = snap.codes, due = snap.due,
    }
end

-- Shares from 0 to 1 for mods that move the car themselves. The game's braking force and engine power already hold them; slip is part of power
function R.driving(vehicle)
    local snap = Client.of(vehicle)
    return snap and { pedal = snap.pedal, springs = snap.springs, towed = snap.towed, power = snap.power or 1, slip = snap.slip or 0,
        crawls = snap.def and snap.def.crawls and R.Exhaust.CRAWL_KMH or nil }
end

local function entered(player)
    local vehicle = player and player:getVehicle()
    if vehicle and player:isLocalPlayer() then
        asked[vehicle:getId()] = nil
        Client.ask(player, vehicle)
    end
end

Events.OnServerCommand.Add(Client.command)
Events.OnTick.Add(Client.tick)
Events.OnEnterVehicle.Add(entered)
print("[RVFRoadworthy] " .. R.VERSION .. " ready, brakes " .. tostring(RVFRW_brakesVersion and RVFRW_brakesVersion() or "missing"))
