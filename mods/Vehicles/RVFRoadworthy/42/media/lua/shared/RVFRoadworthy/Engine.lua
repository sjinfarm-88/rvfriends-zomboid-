require "RVFRoadworthy/Kinds"
require "RVFRoadworthy/Cold"
require "RVFRoadworthy/Exhaust"
require "RVFRoadworthy/Parts"

-- Diesel engines: what neglect does to their fuel, heat, power and life. State has the services, this has the consequences
local R = RVFRW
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
Engine.SLIP = { from = 0.85, power = 0.6 }
Engine.OLD_FLUID_WEARS = 4
Engine.TOWING_ADDS = 10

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

function Engine.found(state, _, id)
    state.noTurbo = id == "d8_73" or nil
    state.fuelWater = ZombRandFloat(0, 1.1)
    state.coolantLevel = 1
    state.def = R.Exhaust.fitted(state) and ZombRandFloat(0.15, 1) or nil
end

-- Belts and hoses go without warning, the later their service the sooner
function Engine.wearBelts(state, miles, now)
    local between = Engine.MILES_BETWEEN
    if not state.beltGone and chance(miles * late(state, "belts", now) / between.neglectedBelts) then state.beltGone = true end
    if not state.splitCoolant and chance(miles * (1 / between.splitHoses + late(state, "coolant", now) / between.neglectedHoses)) then
        state.splitCoolant = true
    end
end

function Engine.wearPlugs(state, miles)
    if R.Cold.aid(state) ~= "plugs" then return end
    state.glowWorn = math.min(1, (state.glowWorn or 0) + miles / R.SERVICES.glowPlugs.on[state.kind].life)
end

function Engine.wearGears(state, miles, now)
    local plan = R.SERVICES.gearbox.on[state.kind]
    if not plan then return end
    local pace = 1 + Engine.OLD_FLUID_WEARS * late(state, "gearboxFluid", now) + (state.mountCracked and R.Swap.CRACKED_WEARS_GEARS or 0)
    state.gearWorn = math.min(1, (state.gearWorn or 0) + miles / plan.life * pace)
end

function Engine.slip(state)
    return math.max(0, (state.gearWorn or 0) - Engine.SLIP.from) / (1 - Engine.SLIP.from)
end

function Engine.drive(state, miles, now)
    local point = Engine.MILES_A_POINT
    local oil = late(state, "engineOil", now)
    state.fuelWater = (state.fuelWater or 0) + miles / Engine.WATER_MILES
    if not state.noTurbo then
        state.turboWorn = math.min(1, (state.turboWorn or 0) + miles / R.SERVICES.turbo.on[state.kind].life * (1 + Engine.DIRTY_OIL_WEARS_TURBO * oil))
    end
    Engine.wearPlugs(state, miles)
    Engine.wearGears(state, miles, now)
    Engine.wearBelts(state, miles, now)
    R.Parts.drive(state, miles, now)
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
    if state.heats then goal = goal + state.heats + (state.towing and Engine.TOWING_ADDS or 0) end
    goal = goal + (Engine.DRY_RUNS_TO - goal) * clamp((0.7 - Engine.coolant(state)) / 0.5, 0, 1)
    return (state.beltGone or R.Parts.seized(state)) and math.max(goal, Engine.NO_BELT_RUNS_TO) or goal
end

function Engine.step(state, running, minutes, outside, now)
    state.outside = outside
    state.fuelWater = (state.fuelWater or 0) + minutes / 1440 / Engine.WATER_DAYS
    if running and state.splitCoolant then state.coolantLevel = math.max(0, Engine.coolant(state) - minutes / Engine.HOSE_EMPTIES_IN) end
    if running then R.Parts.leak(state, minutes) end
    local goal = running and runsAt(state, now) or outside + R.Cold.warmerAdds(state)
    local pace = not running and (state.warmerOn and R.Cold.WARMER.takes or Engine.COOL_DOWN) or goal > Engine.HOT and Engine.RUN_HOT or Engine.WARM_UP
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
    local fuel = (1 - 0.4 * late(state, "fuelFilter", now)) * (1 - 0.5 * Engine.waterPasses(state)) * R.Fuel.power(state) * R.Cold.power(state) * R.Exhaust.power(state)
    return clamp(fuel * (0.4 + 0.6 * Engine.boost(state, now)) * (1 - Engine.SLIP.power * Engine.slip(state)), 0.2, 1)
end

function Engine.stalls(state, minutes, now)
    if state.airInFuel or R.Fuel.dead(state) then return true end
    local starved = math.max(late(state, "fuelFilter", now) - 0.5, Engine.waterPasses(state) - 0.3, R.Fuel.starves(state), R.Cold.starves(state))
    return starved > 0 and chance(1 - math.exp(-minutes * starved / Engine.STALLS_EVERY))
end

function Engine.ranDry(state)
    state.airInFuel = true
end

function Engine.thirst()
    return 0
end

-- The share of its pressure that old oil still holds
function Engine.oilHolds(state, now)
    return 1 - 0.45 * late(state, "engineOil", now)
end

function Engine.oilPsi(state, revs, condition, now)
    return (20 + 35 * clamp(revs, 0, 1)) * (0.5 + 0.5 * condition / 100) * Engine.oilHolds(state, now)
end

-- Flash numbers as on a 1990s Detroit diesel; the stop lamp is for what kills an engine in minutes
Engine.CODES = {
    { pid = 100, fmi = 1, flash = 45, stop = true, text = "Low oil pressure", bad = function(s) return (s.oilPsi or 99) < Engine.LOW_OIL_PSI end },
    { pid = 110, fmi = 0, flash = 44, stop = true, text = "Engine overheating", bad = function(s) return (s.heat or 0) >= Engine.HOT end },
    { pid = 111, fmi = 1, flash = 43, stop = true, text = "Low coolant level", bad = function(s) return Engine.coolant(s) < 0.7 end },
    { pid = 94, fmi = 1, flash = 48, text = "Low fuel pressure", bad = function(s, now) return s.airInFuel == true or R.Fuel.starves(s) > 0 or R.Cold.clogged(s) or late(s, "fuelFilter", now) >= 0.5 end },
    { pid = 168, fmi = 1, flash = 46, text = "Battery voltage low", bad = function(s) return R.Parts.short(s) end },
    { pid = 97, fmi = 0, text = "Water in fuel", bad = function(s) return (s.fuelWater or 0) >= Engine.LAMP_AT end },
    { pid = 102, fmi = 1, text = "Low turbo boost", bad = function(s, now) return Engine.boost(s, now) < 0.75 end },
    { pid = 1761, fmi = 1, text = "Low exhaust fluid", bad = function(s) return R.Exhaust.isLow(s) end },
}

function Engine.lamps(state, now)
    local lamps = { water = (state.fuelWater or 0) >= Engine.LAMP_AT, check = false, stop = false }
    for _, code in ipairs(Engine.CODES) do
        if code.pid ~= 97 and code.bad(state, now) then
            if code.stop then lamps.stop = true elseif Engine.hasComputer(state) then lamps.check = true end
        end
    end
    lamps.check = lamps.check or state.beltGone == true or R.Cold.clogged(state)
    return lamps
end

Engine.DONE = {
    fuelWater = function(state) state.fuelWater = 0 end,
    fuelFilter = function(state) state.fuelWater, state.airInFuel, state.spoiltFilter = 0, nil, nil end,
    bleed = function(state) state.airInFuel = nil end,
    coolant = function(state) state.coolantLevel = 1 end,
    coolantHose = function(state) state.splitCoolant, state.coolantLevel = nil, 1 end,
    belts = function(state) state.beltGone = nil end,
    exhaustFluid = R.Exhaust.pour,
    turbo = function(state) state.turboWorn = 0 end,
    gearbox = function(state) state.gearWorn = 0 end,
}

for id, done in pairs(R.Cold.DONE) do Engine.DONE[id] = done end
for id, done in pairs(R.Parts.DONE) do Engine.DONE[id] = done end

local LOUDNESS_KEPT = 0.37037036

-- memory remembers the full power, so that this can be called again and again. Another mod that sets the power sets a new full power
function R.setPower(vehicle, memory, share)
    local power = vehicle:getEnginePower()
    if power ~= memory.powerSet then memory.powerFull = power end
    local wanted = math.floor(memory.powerFull * share + 0.5)
    memory.powerSet = wanted
    if wanted == power then return end
    -- RVF Vehicles watches the game's own function, and would take our figure for the power of a new engine
    local set = RVFVehicles and RVFVehicles.setEngineFeature or vehicle.setEngineFeature
    set(vehicle, vehicle:getEngineQuality(), math.floor((vehicle:getEngineLoudness() + 0.5) / LOUDNESS_KEPT), wanted)
end
