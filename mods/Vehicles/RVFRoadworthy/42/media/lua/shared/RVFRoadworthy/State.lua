require "RVFRoadworthy/Kinds"
require "RVFRoadworthy/Air"
require "RVFRoadworthy/Schedule"
require "RVFRoadworthy/Log"
require "RVFRoadworthy/Engine"
require "RVFRoadworthy/Petrol"

local R = RVFRoadworthy
local Air = R.Air
local State = {}
R.State = State

local HOURS_A_DAY = 24
local VERSION = 3

local function chance(share)
    return ZombRandFloat(0, 1) < share
end

local function between(range)
    return range[1] + (range[2] - range[1]) * ZombRandFloat(0, 1)
end

local function clamp(x, low, high)
    return math.max(low, math.min(high, x))
end

function State.now()
    return getGameTime():getWorldAgeHours()
end

-- Engine work comes and goes with the mod that is in charge of engines
local function version()
    return VERSION + (R.enginesOurs() and 0.5 or 0)
end

local function planOf(service, kind)
    if service.engine and not R.enginesOurs() then return nil end
    return service.on[kind]
end

-- A vehicle's past, made up once when somebody first uses it: real mileage, and services that are partly late
local function found(kind, name, now)
    local state = { v = version(), kind = kind, miles = between(R.FOUND_MILES[kind]), engineHours = 0, at = now, done = {}, codes = {} }
    state.engineHours = R.KINDS[kind].engine and state.miles / 35 or 0
    for id, service in pairs(R.SERVICES) do
        local plan = planOf(service, kind)
        if plan then
            local ago = R.FOUND_LATE_UP_TO * ZombRandFloat(0, 1)
            if plan.life then
                state[service.wears] = ZombRandFloat(0, 0.95)
            else
                state.done[id] = {
                    miles = state.miles - ago * (plan.miles or 0),
                    engineHours = state.engineHours - ago * (plan.engineHours or 0),
                    at = now - ago * (plan.days or 0) * HOURS_A_DAY,
                }
            end
        end
    end
    if R.hasAir(kind) then
        state.front, state.rear, state.parked = 0, 0, R.KINDS[kind].brakes == "spring"
        state.water = ZombRandFloat(0, 0.6)
        if chance(R.FOUND_WITH_A_LEAK) then State.splitHose(state) end
    end
    if R.engineOf(kind) then R.engineOf(kind).found(state, name) end
    if R.SERVICES.waste.on[kind] then state.waste = R.WASTE_TANK * ZombRandFloat(0, 0.8) end
    state.hotHub = R.SERVICES.bearings.on[kind] and State.late(state, "bearings", now) > 0 and chance(R.FOUND_WITH_A_HOT_HUB) or nil
    R.Log.found(state, now)
    return state
end

function State.splitHose(state)
    local where = not R.KINDS[state.kind].trailer and chance(0.5) and "leakFront" or "leakRear"
    state[where] = between(R.HOSE_LEAK_PSI_A_MINUTE)
end

-- Work this vehicle did not know when it was first used counts from today
local function catchUp(state, now)
    for id, service in pairs(R.SERVICES) do
        if planOf(service, state.kind) and not state.done[id] then
            state.done[id] = { miles = state.miles, engineHours = state.engineHours, at = now }
        end
    end
    state.v = version()
end

function State.of(vehicle)
    local kind = R.kindOf(vehicle)
    if not kind then return nil end
    local data = vehicle:getModData()
    if not data.RVFRoadworthy then data.RVFRoadworthy = found(kind, vehicle:getScript():getName(), State.now()) end
    if data.RVFRoadworthy.v ~= version() then catchUp(data.RVFRoadworthy, State.now()) end
    return data.RVFRoadworthy
end

-- How much of the service's interval is used up: 1 = due now, nil = this vehicle never needs it
function State.used(state, id, now)
    local service = R.SERVICES[id]
    if service.engine and not R.engineOf(state.kind) then return nil end
    if service.faulty then return service.faulty(state) and R.OVERDUE or nil end
    if service.fitted and not service.fitted(state) then return nil end
    if service.offered then return service.offered(state) and 0 or nil end
    local plan = service.on[state.kind]
    if not plan then return nil end
    if service.broken and service.broken(state) then return R.OVERDUE end
    if plan.life then return state[service.wears] or 0 end
    if service.share then return service.share(state) end
    local done = state.done[id]
    if not done then return 0 end
    local used = 0
    if plan.miles then used = math.max(used, (state.miles - done.miles) / plan.miles) end
    if plan.engineHours then used = math.max(used, (state.engineHours - done.engineHours) / plan.engineHours) end
    if plan.days then used = math.max(used, (now - done.at) / (plan.days * HOURS_A_DAY)) end
    return used / (done.lasts or 1)
end

-- 0 until the service is due, 1 when a whole interval has passed since then
function State.late(state, id, now)
    return clamp((State.used(state, id, now) or 0) - 1, 0, 1)
end

function State.word(used)
    if not used or used < R.SOON then return nil end
    return used < 1 and "soon" or used < R.OVERDUE and "due" or "overdue"
end

function State.due(state, now)
    local list = {}
    for _, id in ipairs(R.SERVICE_ORDER) do
        local word = State.word(State.used(state, id, now))
        if word then list[#list + 1] = { id = id, name = R.SERVICES[id].name, state = word } end
    end
    return list
end

-- Brakes backed off to the limit need up to 75 % more road (SGI air brake manual); worn linings lose the rest
function State.brakeHealth(state, now)
    local slack = clamp(((State.used(state, "brakeAdjust", now) or 0) - 0.5) / 1.5, 0, 1)
    local worn = clamp(((state.lining or 0) - 0.9) / 0.1, 0, 1)
    return (1 - 0.43 * slack) * (1 - 0.7 * worn), 1 + slack
end

local function hubFails(state, miles, now)
    if not R.SERVICES.bearings.on[state.kind] or state.hotHub then return false end
    local between = R.MILES_BETWEEN_HOT_HUBS
    local risk = 1 / between.cared + State.late(state, "bearings", now) / between.unserviced + State.late(state, "hubOil", now) / between.dry
    return chance(miles * risk)
end

function State.drive(state, miles, now)
    if miles <= 0 then return end
    state.miles = state.miles + miles
    local plan = R.SERVICES.linings.on[state.kind]
    if plan then
        local late = (State.used(state, "brakeAdjust", now) or 0) >= R.OVERDUE
        state.lining = math.min(1, (state.lining or 0) + miles / plan.life * (late and R.OVERDUE_WEAR or 1))
    end
    if R.hasAir(state.kind) and (state.leakFront or 0) + (state.leakRear or 0) == 0
        and chance(miles / R.MILES_BETWEEN_SPLIT_HOSES) then
        State.splitHose(state)
    end
    if hubFails(state, miles, now) then state.hotHub = true end
    if R.engineOf(state.kind) then R.engineOf(state.kind).drive(state, miles, now) end
    state.dryMiles = (state.dryMiles or 0) + miles * State.late(state, "chassis", now)
end

-- Condition points the suspension has lost to dry joints since the last call
function State.dryWear(state)
    local points = math.floor((state.dryMiles or 0) / R.DRY_CHASSIS_MILES_A_POINT)
    state.dryMiles = (state.dryMiles or 0) - points * R.DRY_CHASSIS_MILES_A_POINT
    return points
end

function State.roofLeaks(state, now)
    return State.late(state, "roof", now) > 0 or State.late(state, "slideSeals", now) > 0
end

-- What leaves the fresh water tank ends up in the waste tank
function State.water(state, litres)
    if state.fresh and litres < state.fresh then state.waste = math.min(R.WASTE_TANK, (state.waste or 0) + state.fresh - litres) end
    state.fresh = litres
end

-- What the upkeep of a coach's rooms means for its power and water; nil for anything without such rooms
function State.house(state, now)
    if not R.SERVICES.waste.on[state.kind] then return nil end
    return {
        climateDraw = 1 + R.DIRTY_FILTERS_DRAW * State.late(state, "airFilters", now),
        chargeRate = 1 - R.DIRTY_TERMINALS_LOSE * State.late(state, "houseBatteries", now),
        tainted = State.used(state, "freshTank", now) >= R.OVERDUE 
            or state.bleached ~= nil and now - state.bleached < R.BLEACH_STANDS_HOURS,
        wasteFull = (state.waste or 0) >= R.WASTE_TANK,
    }
end

local CODES = {
    { pid = 118, fmi = 1, text = "Front brake air low", bad = function(s) return s.front < Air.LOW end },
    { pid = 117, fmi = 1, text = "Rear brake air low", bad = function(s) return s.rear < Air.LOW end },
}

local function codesOf(state)
    local engine, list = R.engineOf(state.kind), {}
    for _, code in ipairs(state.front and CODES or {}) do list[#list + 1] = code end
    for _, code in ipairs(engine and engine.hasComputer(state) and engine.CODES or {}) do list[#list + 1] = code end
    return list
end

function State.readCodes(state, running, now)
    if not running then return end
    for _, code in ipairs(codesOf(state)) do
        if code.bad(state, now) then state.codes[tostring(code.pid)] = now end
    end
end

function State.codeList(state, running, now)
    local active, stored = {}, {}
    for _, code in ipairs(codesOf(state)) do
        local seen = state.codes[tostring(code.pid)]
        if seen then
            local isActive = running and code.bad(state, now)
            local list = isActive and active or stored
            list[#list + 1] = { pid = code.pid, fmi = code.fmi, flash = code.flash, text = code.text, active = isActive, lastSeen = seen }
        end
    end
    for _, code in ipairs(stored) do active[#active + 1] = code end
    return active
end

-- What the brakes of this vehicle do right now. tower = the state of what pulls it, false when that has no air to give
function State.brakes(state, now, tower)
    local brakes = R.KINDS[state.kind].brakes
    local health = State.brakeHealth(state, now)
    local drag = state.hotHub and tower ~= nil and R.HOT_HUB_DRAG or 0
    if brakes == "electric" then
        local wired = 1 - 0.6 * State.late(state, "magnets", now)
        return { pedal = 1, springs = drag, towed = tower ~= nil and 0.8 * health * wired or 0 }
    end
    if brakes == "assisted" then
        return { pedal = (0.35 + 0.65 * Air.pedal(math.min(state.front, state.rear))) * health, springs = 0, towed = 0 }
    end
    if brakes ~= "spring" then return { pedal = 1, springs = 0, towed = 0 } end
    if tower ~= nil then
        local line = tower and math.min(Air.supply(tower), state.rear) or 0
        local springs = state.caged and 0 or Air.springs(line)
        return { pedal = 1, springs = math.max(springs, drag), towed = line > 0 and Air.pedal(line) * health or 0 }
    end
    local psi = math.min(state.front, state.rear)
    local springs = state.caged and 0 or state.parked and 1 or Air.springs(psi)
    return { pedal = Air.pedal((state.front + state.rear) / 2) * health, springs = springs, towed = 0 }
end

local DONE = {
    airDrain = function(state)
        state.water, state.front, state.rear = 0, 0, 0
        if R.KINDS[state.kind].brakes == "spring" then state.parked = true end
    end,
    airLines = function(state) state.leakFront, state.leakRear = nil, nil end,
    linings = function(state) state.lining = 0 end,
    hub = function(state) state.hotHub = nil end,
    waste = function(state) state.waste = 0 end,
    freshTank = function(state, now) state.bleached = now end,
    cage = function(state) state.caged = true end,
    uncage = function(state) state.caged = nil end,
}

function State.finish(state, id, now, lasts)
    local engine = R.engineOf(state.kind)
    local done = DONE[id] or engine and engine.DONE[id]
    if done then done(state, now) end
    if state.work then state.work[id] = nil end
    state.done[id] = { miles = state.miles, engineHours = state.engineHours, at = now, lasts = lasts }
end

function State.bank(state, id, share)
    state.work = state.work or {}
    state.work[id] = math.min(0.99, (state.work[id] or 0) + math.max(0, share))
end

local function round(x, step)
    return math.floor(x / step + 0.5) * step
end

-- What a client gets to see of a vehicle. trailer = the state of the air trailer behind it, if any
function State.snapshot(state, now, running, brakes, trailer)
    local snap = {
        logged = state.logged,
        kind = state.kind, miles = round(state.miles, 0.1), engineHours = round(state.engineHours, 0.1),
        pedal = round(brakes.pedal, 0.01), springs = round(brakes.springs, 0.01), towed = round(brakes.towed, 0.01),
        codes = State.codeList(state, running, now), due = State.due(state, now), used = {}, since = {}, work = state.work,
        caged = state.caged, hotHub = state.hotHub, roofLeaks = State.roofLeaks(state, now) or nil, coolant = state.heat and round(state.heat, 1),
    }
    local engine = R.engineOf(state.kind)
    if engine then
        snap.power, snap.boost = round(engine.power(state, now), 0.02), round(engine.boost(state, now), 0.02)
        snap.oil, snap.lamps = state.oilPsi and round(state.oilPsi, 1), engine.lamps(state, now)
        snap.fuelWater, snap.coolantLevel = round(math.min(state.fuelWater or 0, 2), 0.02), round(engine.coolant(state), 0.05)
        snap.airInFuel = state.airInFuel
    end
    snap.house, snap.waste = State.house(state, now), state.waste and round(state.waste, 5)
    for _, id in ipairs(R.SERVICE_ORDER) do
        local used = State.used(state, id, now)
        snap.used[id] = used and round(used, 0.01)
        local done = state.done[id]
        if used and done then
            snap.since[id] = { miles = round(state.miles - done.miles, 1), days = round((now - done.at) / HOURS_A_DAY, 0.1),
                lasts = done.lasts }
        end
    end
    if state.front then
        local front = R.KINDS[state.kind].trailer and state.rear or state.front
        snap.front, snap.rear = round(front, 1), round(state.rear, 1)
        snap.trailer = trailer and round(trailer.rear, 1) or nil
        snap.parked = state.parked == true
        snap.lowAir = math.min(front, state.rear) < Air.LOW
        snap.purges = state.purges or 0
        snap.leakFront = state.leakFront and round(state.leakFront, 0.1)
        snap.leakRear = state.leakRear and round(state.leakRear, 0.1)
    end
    return snap
end

function State.lampKey(lamps)
    return (lamps.water and "w" or "") .. (lamps.oil and "o" or "") .. (lamps.temp and "t" or "") .. (lamps.check and "c" or "")
        .. (lamps.stop and "s" or "")
end

-- Two snapshots with the same key look the same on a dash
function State.key(snap)
    local parts = { snap.front or "", snap.rear or "", snap.trailer or "", tostring(snap.parked), round(snap.springs, 0.05),
        round(snap.pedal, 0.05), round(snap.towed, 0.05), #snap.codes, #snap.due, snap.purges or 0, tostring(snap.caged),
        tostring(snap.hotHub), snap.waste or "", snap.house and tostring(snap.house.tainted) or "",
        snap.coolant or "", math.floor(snap.miles), snap.power or "", snap.lamps and State.lampKey(snap.lamps) or "", tostring(snap.airInFuel) }
    for i, part in ipairs(parts) do parts[i] = tostring(part) end
    return table.concat(parts, "|")
end

-- For the coach, on the server and on clients. nil while there is nothing to say about the vehicle
function R.house(vehicle)
    if not isClient() then
        local state = State.of(vehicle)
        return state and State.house(state, State.now())
    end
    local snap, player = R.Client.of(vehicle), getSpecificPlayer(0)
    if not snap and player then R.Client.ask(player, vehicle) end
    return snap and snap.house
end
