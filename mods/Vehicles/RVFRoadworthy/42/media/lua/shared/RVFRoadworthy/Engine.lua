require "RVFRoadworthy/Kinds"

-- Diesel engines: what neglect does to their fuel, heat, power and life. State has the services, this has the consequences
local R = RVFRoadworthy
local Engine = {}
R.Engine = Engine

-- Temperatures in degrees Fahrenheit, times in minutes of the game's clock, miles as driven
Engine.OUTSIDE_TO_WARM = 190
Engine.HOT = 215
Engine.DAMAGE = 235
Engine.DRY_RUNS_TO = 275
Engine.NO_BELT_RUNS_TO = 260
Engine.OLD_COOLANT_ADDS = 20
Engine.WARM_UP, Engine.COOL_DOWN, Engine.RUN_HOT = 12, 90, 5
Engine.HOSE_EMPTIES_IN = 10
Engine.WATER_MILES, Engine.WATER_DAYS = 1500, 60
Engine.MILES_BETWEEN = { splitHoses = 120000, neglectedHoses = 15000, neglectedBelts = 5000 }
Engine.MILES_A_POINT = { oldOil = 300, unprotected = 1500, waterInFuel = 200 }
Engine.HOT_POINTS_A_MINUTE = 1
Engine.DIRTY_OIL_WEARS_TURBO = 4
Engine.LOW_OIL_PSI = 12
Engine.STALLS_EVERY = 3
Engine.LAMP_AT = 0.9

local function clamp(x, low, high)
    return math.max(low, math.min(high, x))
end

local function chance(share)
    return ZombRandFloat(0, 1) < share
end

local function late(state, id, now)
    return R.State.late(state, id, now)
end

function Engine.hasComputer(state)
    return R.KINDS[state.kind].computer == true
end

function Engine.found(state)
    state.fuelWater = ZombRandFloat(0, 1.1)
    state.coolantLevel = 1
end

-- Belts and hoses go without warning, the later their service the sooner
function Engine.wearBelts(state, miles, now)
    local between = Engine.MILES_BETWEEN
    if not state.beltGone and chance(miles * late(state, "belts", now) / between.neglectedBelts) then state.beltGone = true end
    if not state.splitCoolant and chance(miles * (1 / between.splitHoses + late(state, "coolant", now) / between.neglectedHoses)) then
        state.splitCoolant = true
    end
end

function Engine.drive(state, miles, now)
    local point = Engine.MILES_A_POINT
    local oil = late(state, "engineOil", now)
    state.fuelWater = (state.fuelWater or 0) + miles / Engine.WATER_MILES
    state.turboWorn = math.min(1, (state.turboWorn or 0) + miles / R.SERVICES.turbo.on[state.kind].life * (1 + Engine.DIRTY_OIL_WEARS_TURBO * oil))
    Engine.wearBelts(state, miles, now)
    state.engineWear = (state.engineWear or 0) + miles * (oil / point.oldOil + late(state, "coolantTest", now) / point.unprotected
        + Engine.waterPasses(state) / point.waterInFuel)
end

function Engine.waterPasses(state)
    return clamp((state.fuelWater or 0) - 1, 0, 1)
end

function Engine.coolant(state)
    return state.coolantLevel or 1
end

local function runsAt(state, now)
    local goal = Engine.OUTSIDE_TO_WARM + Engine.OLD_COOLANT_ADDS * late(state, "coolant", now)
    goal = goal + (Engine.DRY_RUNS_TO - goal) * clamp((0.7 - Engine.coolant(state)) / 0.5, 0, 1)
    return state.beltGone and math.max(goal, Engine.NO_BELT_RUNS_TO) or goal
end

function Engine.step(state, running, minutes, outside, now)
    state.fuelWater = (state.fuelWater or 0) + minutes / 1440 / Engine.WATER_DAYS
    if running and state.splitCoolant then state.coolantLevel = math.max(0, Engine.coolant(state) - minutes / Engine.HOSE_EMPTIES_IN) end
    local goal = running and runsAt(state, now) or outside
    local pace = not running and Engine.COOL_DOWN or goal > Engine.HOT and Engine.RUN_HOT or Engine.WARM_UP
    state.heat = goal + ((state.heat or outside) - goal) * math.exp(-minutes / pace)
    if running and state.heat >= Engine.DAMAGE then
        state.engineWear = (state.engineWear or 0) + math.min(minutes, 5) * Engine.HOT_POINTS_A_MINUTE
    end
end

function Engine.wear(state)
    local points = math.floor(state.engineWear or 0)
    state.engineWear = (state.engineWear or 0) - points
    return points
end

function Engine.boost(state, now)
    local turbo = clamp(((state.turboWorn or 0) - 0.85) / 0.15, 0, 1)
    return (1 - 0.6 * turbo) * (1 - 0.3 * late(state, "engineAir", now))
end

function Engine.power(state, now)
    local fuel = (1 - 0.4 * late(state, "fuelFilter", now)) * (1 - 0.5 * Engine.waterPasses(state))
    return clamp(fuel * (0.4 + 0.6 * Engine.boost(state, now)), 0.2, 1)
end

function Engine.stalls(state, minutes, now)
    if state.airInFuel then return true end
    local starved = math.max(late(state, "fuelFilter", now) - 0.5, Engine.waterPasses(state) - 0.3, 0)
    return starved > 0 and chance(1 - math.exp(-minutes * starved / Engine.STALLS_EVERY))
end

function Engine.ranDry(state)
    state.airInFuel = true
end

function Engine.thirst()
    return 0
end

function Engine.oilPsi(state, revs, condition, now)
    return (20 + 35 * clamp(revs, 0, 1)) * (0.5 + 0.5 * condition / 100) * (1 - 0.45 * late(state, "engineOil", now))
end

-- Flash numbers as on a 1990s Detroit diesel; the stop lamp is for what kills an engine in minutes
Engine.CODES = {
    { pid = 100, fmi = 1, flash = 45, stop = true, text = "Low oil pressure", bad = function(s) return (s.oilPsi or 99) < Engine.LOW_OIL_PSI end },
    { pid = 110, fmi = 0, flash = 44, stop = true, text = "Engine overheating", bad = function(s) return (s.heat or 0) >= Engine.HOT end },
    { pid = 111, fmi = 1, flash = 43, stop = true, text = "Low coolant level", bad = function(s) return Engine.coolant(s) < 0.7 end },
    { pid = 94, fmi = 1, text = "Low fuel pressure", bad = function(s, now) return s.airInFuel == true or late(s, "fuelFilter", now) >= 0.5 end },
    { pid = 97, fmi = 0, text = "Water in fuel", bad = function(s) return (s.fuelWater or 0) >= Engine.LAMP_AT end },
    { pid = 102, fmi = 1, text = "Low turbo boost", bad = function(s, now) return Engine.boost(s, now) < 0.75 end },
}

function Engine.lamps(state, now)
    local lamps = { water = (state.fuelWater or 0) >= Engine.LAMP_AT, check = false, stop = false }
    for _, code in ipairs(Engine.CODES) do
        if code.pid ~= 97 and code.bad(state, now) then
            if code.stop then lamps.stop = true elseif Engine.hasComputer(state) then lamps.check = true end
        end
    end
    lamps.check = lamps.check or state.beltGone == true
    return lamps
end

Engine.DONE = {
    fuelWater = function(state) state.fuelWater = 0 end,
    fuelFilter = function(state) state.fuelWater, state.airInFuel = 0, nil end,
    bleed = function(state) state.airInFuel = nil end,
    coolant = function(state) state.coolantLevel = 1 end,
    coolantHose = function(state) state.splitCoolant, state.coolantLevel = nil, 1 end,
    belts = function(state) state.beltGone = nil end,
    turbo = function(state) state.turboWorn = 0 end,
}

local LOUDNESS_KEPT = 0.37037036

-- memory remembers the full power, so that this can be called again and again. Another mod that sets the power sets a new full power
function R.setPower(vehicle, memory, share)
    local power = vehicle:getEnginePower()
    if power ~= memory.powerSet then memory.powerFull = power end
    local wanted = math.floor(memory.powerFull * share + 0.5)
    memory.powerSet = wanted
    if wanted == power then return end
    vehicle:setEngineFeature(vehicle:getEngineQuality(), math.floor((vehicle:getEngineLoudness() + 0.5) / LOUDNESS_KEPT), wanted)
end
