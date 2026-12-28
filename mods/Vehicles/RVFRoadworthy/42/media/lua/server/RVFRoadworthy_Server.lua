if isClient() then return end

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
require "RVFRoadworthy/Codes"
require "RVFRoadworthy/Lift"

local R = RVFRW
local State, Air = R.State, R.Air
local Server = {}
R.Server = Server

local LOOK_MS = 250
local STEP_MS = 1000
local RESEND_MS = 10000
local NEAR = 60
local JUMP_TILES = 100

local active = {}
local lastLook, lastStep = 0, 0

local function players()
    local list = {}
    if isServer() then
        local online = getOnlinePlayers()
        for i = 0, online:size() - 1 do list[#list + 1] = online:get(i) end
    else
        for i = 0, getNumActivePlayers() - 1 do
            local player = getSpecificPlayer(i)
            if player then list[#list + 1] = player end
        end
    end
    return list
end

local function near(player, vehicle)
    return math.abs(player:getX() - vehicle:getX()) < NEAR and math.abs(player:getY() - vehicle:getY()) < NEAR
end

local function runtime(vehicle)
    local id = vehicle:getId()
    if not active[id] then active[id] = { x = vehicle:getX(), y = vehicle:getY() } end
    return active[id]
end

local function towerState(vehicle)
    local tower = vehicle:getVehicleTowedBy()
    if not tower then return nil end
    local state = State.of(tower)
    return state and state.front and not R.KINDS[state.kind].trailer and state or false
end

local function airTrailer(vehicle)
    local towed = vehicle:getVehicleTowing()
    local state = towed and State.of(towed)
    return state and state.front and state or nil
end

local function snapshot(vehicle, state)
    local now = State.now()
    return State.snapshot(state, now, vehicle:isEngineRunning(), State.brakes(state, now, towerState(vehicle)), airTrailer(vehicle))
end

local function send(player, vehicle, snap)
    local args = { id = vehicle:getId(), snap = snap }
    if isServer() then sendServerCommand(player, R.MODULE, "snapshot", args) else R.Client.receive(args) end
end

local function show(vehicle, state, force)
    local run = runtime(vehicle)
    local snap = snapshot(vehicle, state)
    local key = State.key(snap)
    local ms = getTimestampMs()
    if not force and key == run.key and ms - (run.sentAt or 0) < RESEND_MS then return end
    run.key, run.sentAt = key, ms
    for _, player in ipairs(players()) do
        if near(player, vehicle) then send(player, vehicle, snap) end
    end
end

local function driven(vehicle, state, now)
    local run = runtime(vehicle)
    local x, y = vehicle:getX(), vehicle:getY()
    local far = math.sqrt((x - run.x) ^ 2 + (y - run.y) ^ 2)
    run.x, run.y = x, y
    local miles = far < JUMP_TILES and far / R.TILES_PER_MILE or 0
    State.drive(state, miles, now)
    return miles
end

local SUSPENSION = { "SuspensionFrontLeft", "SuspensionFrontRight", "SuspensionRearLeft", "SuspensionRearRight" }

local function wearSuspension(vehicle, state)
    local points = State.dryWear(state)
    if points <= 0 then return end
    for _, id in ipairs(SUSPENSION) do
        local part = vehicle:getPartById(id)
        if part and part:getInventoryItem() then
            part:setCondition(math.max(0, part:getCondition() - points))
            vehicle:transmitPartCondition(part)
        end
    end
end

local function soak(vehicle, state, minutes, now)
    local climate = getClimateManager()
    local gap = State.roofGap(state, now)
    if gap <= 0 or not climate:isRaining() then return end
    local wetter = gap * 100 * math.min(minutes, 60) / 60 / R.ROOF_SOAKS_HOURS * climate:getRainIntensity()
    for i = 0, vehicle:getPartCount() - 1 do
        local container = vehicle:getPartByIndex(i):getItemContainer()
        local items = container and container:getItems()
        for j = 0, items and items:size() - 1 or -1 do
            local item = items:get(j)
            if instanceof(item, "Clothing") then
                item:setWetness(math.min(100, item:getWetness() + wetter))
                item:syncItemFields()
            end
        end
    end
end

local WARM, WARM_UP, COOL_DOWN = 190, 12, 90

local function heat(vehicle, state, running, minutes)
    if not R.KINDS[state.kind].engine then return end
    local outside = getClimateManager():getTemperature() * 9 / 5 + 32
    R.Cold.checkCord(state, vehicle, running)
    if R.engineOf(state.kind) then return R.engineOf(state.kind).step(state, running, minutes, outside, State.now()) end
    local goal, pace = running and WARM or outside, running and WARM_UP or COOL_DOWN
    state.heat = goal + ((state.heat or outside) - goal) * math.exp(-minutes / pace)
end

local function stepAir(vehicle, state, running, minutes)
    local trailer = airTrailer(vehicle)
    local revs = (vehicle:getEngineSpeed() - 700) / 1100
    if math.abs(vehicle:getCurrentSpeedKmHour()) > 10 then revs = math.max(revs, 0.7) end
    local now = State.now()
    local env = { running = running, revs = revs, compressor = 1 - R.WORN_COMPRESSOR_LOSES * State.late(state, "compressor", now),
        dryer = Air.dryer(state, now) }
    local steps = running and math.min(30, math.ceil(minutes)) or 1
    for _ = 1, steps do Air.step(state, minutes / steps, env, trailer) end
    if R.KINDS[state.kind].brakes ~= "spring" then return end
    if not vehicle:getDriver() then state.parked = true end
    if Air.valve(state) then print("[RVFRoadworthy] low air set the parking brake of " .. vehicle:getScript():getName()) end
end

local function wearEngine(vehicle, state)
    local points, engine = R.Engine.wear(state), vehicle:getPartById("Engine")
    if points <= 0 or not engine then return end
    engine:setCondition(math.max(0, engine:getCondition() - points))
    vehicle:transmitPartCondition(engine)
end

local function burnMore(vehicle, state, tank, share, running, minutes)
    local run, litres = runtime(vehicle), tank:getContainerContentAmount()
    local used = (run.litres or litres) - litres
    if R.Exhaust.fitted(state) then
        local still = math.abs(vehicle:getCurrentSpeedKmHour()) < 1
        R.Exhaust.step(state, running and used < 1 and math.max(0, used) or 0, math.max(0, -used), still and minutes or 0, tank:getContainerCapacity())
    end
    if used > 0 and used < 1 and share > 0 and running then
        litres = math.max(0, litres - used * share)
        tank:setContainerContentAmount(litres)
    end
    run.litres = litres
end

local function stepBattery(vehicle, state, minutes)
    local part = vehicle:getPartById("Battery")
    local battery = part and part:getInventoryItem()
    if not battery or not R.Parts.short(state) then return false end
    local charge = R.Parts.battery(state, battery:getCurrentUsesFloat(), minutes, vehicle:getHeadlightsOn())
    battery:setUsedDelta(charge)
    vehicle:transmitPartUsedDelta(part)
    return R.Parts.goesDark(state, charge)
end

local function stepEngine(vehicle, state, rules, running, minutes, now)
    local tank, engine = vehicle:getPartById("GasTank"), vehicle:getPartById("Engine")
    if tank and tank:getContainerContentAmount() <= 0 then
        if running or state.ran ~= false then rules.ranDry(state) end
        state.diesel = nil
    end
    state.ran = running
    if tank then burnMore(vehicle, state, tank, rules.thirst(state, now), running, minutes) end
    state.towing = vehicle:getVehicleTowing() ~= nil or nil
    state.oilPsi = running and rules.oilPsi(state, (vehicle:getEngineSpeed() - 700) / 1100, engine and engine:getCondition() or 100, now) or nil
    if tank and R.KINDS[state.kind].diesel then
        R.Cold.step(state, running, minutes, (vehicle:getEngineSpeed() - 700) / 1100, tank:getContainerContentAmount(), tank:getContainerCapacity())
    end
    wearEngine(vehicle, state)
    R.Swap.keepOff(vehicle, state)
    if running then R.Fuel.running(state, minutes) end
    if not isServer() then R.setPower(vehicle, state, rules.power(state, now)) end
    local dark = running and stepBattery(vehicle, state, minutes)
    if dark or running and rules.stalls(state, minutes, now) then vehicle:engineDoStalling() end
end

local COACH_SHELL = "TRV_Shell"

local function freshWater(vehicle)
    local shell = vehicle:getPartById(COACH_SHELL)
    return shell and tonumber(shell:getModData().water)
end

function Server.step(vehicle)
    local state = State.of(vehicle)
    if not state then return nil end
    local now = State.now()
    local minutes = math.max(0, (now - state.at) * 60)
    state.at = now
    local running = vehicle:isEngineRunning()
    if running then state.engineHours = state.engineHours + minutes / 60 end
    heat(vehicle, state, running, minutes)
    local rules = R.engineOf(state.kind)
    if rules then stepEngine(vehicle, state, rules, running, minutes, now) end
    if state.front then
        if R.KINDS[state.kind].trailer then
            Air.leakTrailer(state, minutes)
        else
            stepAir(vehicle, state, running, minutes)
        end
    end
    State.readCodes(state, running, now)
    local litres = state.waste and freshWater(vehicle)
    if litres then State.water(state, litres) end
    R.Gear.step(vehicle, state, driven(vehicle, state, now), minutes, now)
    wearSuspension(vehicle, state)
    soak(vehicle, state, minutes, now)
    return state
end

local function pedalWatched(vehicle)
    local state = State.of(vehicle)
    if not state or not state.front or R.KINDS[state.kind].trailer then return end
    local run, lights = runtime(vehicle), vehicle:getStoplightsOn()
    if lights and not run.lights then
        local _, slack = State.brakeHealth(state, State.now())
        Air.press(state, airTrailer(vehicle), slack)
    end
    run.lights = lights
end

local function stepRig(vehicle, seen)
    local rig = {}
    while vehicle and not seen[vehicle:getId()] do
        seen[vehicle:getId()] = true
        rig[#rig + 1] = vehicle
        vehicle = vehicle:getVehicleTowing()
    end
    local states = {}
    for i, part in ipairs(rig) do states[i] = Server.step(part) end
    for i, part in ipairs(rig) do
        if states[i] then show(part, states[i]) end
    end
end

local function front(vehicle)
    for _ = 1, 8 do
        local tower = vehicle:getVehicleTowedBy()
        if not tower then return vehicle end
        vehicle = tower
    end
    return vehicle
end

local function gather()
    for _, player in ipairs(players()) do
        local vehicle = player:getVehicle()
        if vehicle then runtime(front(vehicle)) end
    end
end

local function occupied(vehicle)
    for _, player in ipairs(players()) do
        if player:getVehicle() == vehicle then return true end
    end
    return false
end

local function stepAll()
    local ids, seen = {}, {}
    for id in pairs(active) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        local vehicle = getVehicleById(id)
        if not vehicle then
            active[id] = nil
        elseif not seen[id] and front(vehicle) == vehicle then
            stepRig(vehicle, seen)
            if not vehicle:isEngineRunning() and not occupied(vehicle) then active[id] = nil end
        elseif not active[front(vehicle):getId()] then
            active[id] = nil
        end
    end
end

function Server.tick()
    local ms = getTimestampMs()
    if ms - lastLook < LOOK_MS then return end
    lastLook = ms
    gather()
    for id in pairs(active) do
        local vehicle = getVehicleById(id)
        if vehicle then pedalWatched(vehicle) end
    end
    if ms - lastStep < STEP_MS then return end
    lastStep = ms
    stepAll()
    R.Jobs.finishShared()
end

local function lookAtHouses()
    local vehicles = getCell():getVehicles():iterator()
    while vehicles:hasNext() do
        local vehicle = vehicles:next()
        local kind = R.kindOf(vehicle)
        if kind and (R.SERVICES.waste.on[kind] or R.SERVICES.roof.on[kind]) then
            local state = Server.step(vehicle)
            show(vehicle, state)
        end
    end
end

function Server.changed(vehicle)
    local state = Server.step(vehicle)
    if state then show(vehicle, state, true) end
end

function Server.tellLift(vehicle, up)
    local args = { id = vehicle:getId(), up = up }
    if not isServer() then return R.Posts.receive(args) end
    for _, player in ipairs(players()) do
        if near(player, vehicle) then sendServerCommand(player, R.MODULE, "lift", args) end
    end
end

local COMMANDS = {}

function COMMANDS.look(player, vehicle)
    for _ = 1, 8 do
        local state = Server.step(vehicle)
        if state then send(player, vehicle, snapshot(vehicle, state)) end
        vehicle = vehicle:getVehicleTowing()
        if not vehicle then return end
    end
end

function COMMANDS.log(player, vehicle)
    local state = State.of(vehicle)
    if not state then return end
    local args = { id = vehicle:getId(), kind = state.kind, lines = state.log or {}, logged = state.logged }
    if isServer() then sendServerCommand(player, R.MODULE, "log", args) else R.Client.receiveLog(args) end
end

function COMMANDS.release(player, vehicle)
    local state = State.of(vehicle)
    if not state or not state.parked or player:getVehicle() ~= vehicle or not vehicle:isDriver(player) then return end
    if Air.canRelease(state) then
        state.parked = false
        Server.changed(vehicle)
    end
end

function COMMANDS.park(player, vehicle)
    local state = State.of(vehicle)
    if not state or not state.front or state.parked or not vehicle:isDriver(player) then return end
    state.parked = true
    Server.changed(vehicle)
end

function COMMANDS.clearCodes(player, vehicle)
    local state = State.of(vehicle)
    if not state or not vehicle:isDriver(player) or not R.Codes.hasReader(player, vehicle) then return end
    if R.Codes.clear(state, vehicle:isEngineRunning(), State.now()) > 0 then Server.changed(vehicle) end
end

function COMMANDS.planSwap(_, vehicle, args)
    local state = State.of(vehicle)
    if state and R.Swap.plan(state, vehicle, args.engine) then Server.changed(vehicle) end
end

function COMMANDS.cancelSwap(_, vehicle)
    local state = State.of(vehicle)
    if state and R.Swap.cancel(state) then Server.changed(vehicle) end
end

function COMMANDS.raiseLift(_, vehicle)
    R.Lift.raise(vehicle)
end

function COMMANDS.lowerLift(_, vehicle)
    R.Lift.lower(vehicle)
end

function Server.command(module, command, player, args)
    if module ~= R.MODULE or not COMMANDS[command] then return end
    local vehicle = args and args.id and getVehicleById(args.id)
    if vehicle and near(player, vehicle) then COMMANDS[command](player, vehicle, args) end
end

Events.OnTick.Add(Server.tick)
Events.EveryOneMinute.Add(lookAtHouses)
Events.OnClientCommand.Add(Server.command)
print("[RVFRoadworthy] " .. R.VERSION .. " server side ready")
