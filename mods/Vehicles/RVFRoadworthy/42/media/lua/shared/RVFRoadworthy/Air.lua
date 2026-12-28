require "RVFRoadworthy/Kinds"

local R = RVFRW
local Air = {}
R.Air = Air

Air.CUT_IN = 100
Air.CUT_OUT = 125
Air.LOW = 60
Air.SPRINGS_DRAG = 45
Air.SPRINGS_LOCK = 20
Air.VALVE_POPS = 30
Air.FULL_PEDAL = 90
Air.BUILD_DRIVING = 25
Air.BUILD_IDLE = 9
Air.HEALTHY_LEAK = 0.02
Air.TRAILER_VOLUME = 1.2
Air.TRAILER_FLOW = 1.5
Air.PRESS = 3
Air.WATER_FULL_HOURS = 60
Air.WATER_DUE = 0.5
Air.DRYER_KEEPS_OUT = 0.9
Air.TRAILER_WATER = 0.5

local function clamp(x, low, high)
    return math.max(low, math.min(high, x))
end

function Air.springs(psi)
    return clamp((Air.SPRINGS_DRAG - psi) / (Air.SPRINGS_DRAG - Air.SPRINGS_LOCK), 0, 1)
end

local function room(state)
    return 1 - 0.5 * clamp(state.water or 0, 0, 1)
end

local function leaked(psi, leak, minutes, state)
    return psi * math.exp(-(Air.HEALTHY_LEAK + (leak or 0)) / 100 / room(state) * minutes)
end

function Air.dryer(state, now)
    if not R.SERVICES.dryer.on[state.kind] then return 0 end
    return 1 - R.State.late(state, "dryer", now)
end

function Air.dampen(state, minutes, dryer, trailer)
    local wet = minutes / 60 / Air.WATER_FULL_HOURS * (1 - Air.DRYER_KEEPS_OUT * clamp(dryer, 0, 1))
    state.water = math.min(1, (state.water or 0) + wet)
    if trailer then trailer.water = math.min(1, (trailer.water or 0) + wet * Air.TRAILER_WATER) end
end

function Air.waterDue(state)
    return (state.water or 0) / Air.WATER_DUE
end

function Air.step(state, minutes, env, trailer)
    if minutes <= 0 then return end
    state.front = leaked(state.front, state.leakFront, minutes, state)
    state.rear = leaked(state.rear, state.leakRear, minutes, state)
    if trailer then Air.feedTrailer(state, trailer, minutes) end
    if not env.running then return end
    Air.dampen(state, minutes, env.dryer, trailer)
    if math.min(state.front, state.rear) < Air.CUT_IN then state.pumping = true end
    if not state.pumping then return end
    local rate = Air.BUILD_IDLE + (Air.BUILD_DRIVING - Air.BUILD_IDLE) * clamp(env.revs, 0, 1)
    local air = rate * clamp(env.compressor, 0, 1) * minutes / room(state) * 2
    local gap = state.rear - state.front
    local first = math.min(air, math.abs(gap))
    if gap > 0 then state.front = state.front + first else state.rear = state.rear + first end
    air = air - first
    state.front = state.front + air / 2
    state.rear = state.rear + air / 2
    if math.min(state.front, state.rear) >= Air.CUT_OUT then
        state.pumping = false
        state.purges = (state.purges or 0) + 1
    end
    state.front = math.min(state.front, Air.CUT_OUT)
    state.rear = math.min(state.rear, Air.CUT_OUT)
end

function Air.supply(state)
    if state.parked then return 0 end
    local psi = math.min(state.front, state.rear)
    return psi > Air.SPRINGS_DRAG and psi or 0
end

function Air.feedTrailer(state, trailer, minutes)
    if Air.supply(state) <= 0 or trailer.rear >= state.rear then return end
    local gap = state.rear - trailer.rear
    local moved = gap * (1 - math.exp(-Air.TRAILER_FLOW * minutes))
    local v = Air.TRAILER_VOLUME
    trailer.rear = trailer.rear + moved * 2 / (2 + v)
    state.front = state.front - moved * v / (2 + v)
    state.rear = state.rear - moved * v / (2 + v)
    state.front = math.max(state.front, 0)
end

function Air.leakTrailer(trailer, minutes)
    trailer.rear = leaked(trailer.rear, trailer.leakRear, minutes, trailer)
end

function Air.press(state, trailer, slack)
    local used = Air.PRESS * (slack or 1)
    state.front = math.max(0, state.front - used / room(state))
    state.rear = math.max(0, state.rear - used / room(state))
    if trailer then trailer.rear = math.max(0, trailer.rear - used / room(trailer)) end
end

function Air.valve(state)
    if state.parked or math.min(state.front, state.rear) > Air.VALVE_POPS then return false end
    state.parked = true
    return true
end

function Air.canRelease(state)
    return math.min(state.front, state.rear) >= Air.LOW
end

function Air.pedal(psi)
    return clamp(psi / Air.FULL_PEDAL, 0, 1)
end
