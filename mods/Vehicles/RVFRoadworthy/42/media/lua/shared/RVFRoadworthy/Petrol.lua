require "RVFRoadworthy/Engine"

-- Petrol engines and their gearboxes. Heat, oil and wear work as in a diesel; spark, fuel and gears are their own
local R = RVFRoadworthy
local Engine = R.Engine
local Petrol = setmetatable({}, { __index = Engine })
R.Petrol = Petrol

Petrol.FIRST_WITH_COMPUTER = 1981
Petrol.MISFIRE = { power = 0.35, thirst = 0.3, stallsFrom = 0.7 }
Petrol.MILES_BETWEEN_SNAPS = 5000
Petrol.BENT_VALVES = 60
Petrol.LOW_OIL_PSI = 8

-- Engines whose camshaft hangs on a belt; "bends" = the valves then hit the pistons
local TIMING_BELTS = {
    { "volvo200", "bends" }, { "vwGolf", "bends" }, { "geoMetro", "stops" }, { "lancerEVO", "stops" }, { "impreza", "stops" },
    { "toyotaMR2", "stops" }, { "toyotaCorolla", "stops" }, { "lexusLS400", "stops" }, { "trooper", "stops" }, { "bmwE30", "stops" },
    { "92nissanGTR", "stops" }, { "stagea", "stops" }, { "^SmallCar", "stops" }, { "^CarSmall", "stops" },
}

local function chance(share)
    return ZombRandFloat(0, 1) < share
end

local function late(state, id, now)
    return R.State.late(state, id, now)
end

Petrol.BELT_ENGINES = { i4_23 = "stops" }

function Petrol.yearOf(name)
    local digits = string.match(name, "^(%d%d)%a")
    return digits and 1900 + tonumber(digits) or nil
end

function Petrol.timingBelt(name)
    for _, entry in ipairs(TIMING_BELTS) do
        if string.find(name, entry[1]) then return entry[2] end
    end
    return nil
end

function Petrol.found(state, name, id)
    state.coolantLevel = 1
    state.noComputer = (Petrol.yearOf(name) or Petrol.FIRST_WITH_COMPUTER) < Petrol.FIRST_WITH_COMPUTER or nil
    state.timing = Petrol.BELT_ENGINES[id] or Petrol.timingBelt(name)
end

function Petrol.hasComputer(state)
    return not state.noComputer
end

function Petrol.drive(state, miles, now)
    Engine.wearGears(state, miles, now)
    Engine.wearBelts(state, miles, now)
    R.Parts.drive(state, miles, now)
    state.engineWear = (state.engineWear or 0) + miles * late(state, "engineOil", now) / Engine.MILES_A_POINT.oldOil
    if state.timing and not state.timingGone and chance(miles * late(state, "timingBelt", now) / Petrol.MILES_BETWEEN_SNAPS) then
        state.timingGone = true
        if state.timing == "bends" then state.engineWear = state.engineWear + Petrol.BENT_VALVES end
    end
end

function Petrol.ranDry() end

function Petrol.thirst(state, now)
    return Petrol.MISFIRE.thirst * math.max(late(state, "ignition", now), R.Fuel.wrong(state)) + 0.1 * late(state, "engineAir", now)
end

function Petrol.boost()
    return 1
end

function Petrol.power(state, now)
    local engine = (1 - Petrol.MISFIRE.power * late(state, "ignition", now)) * (1 - 0.4 * late(state, "fuelFilter", now))
        * (1 - 0.1 * late(state, "engineAir", now)) * (1 - R.Parts.WEAK_PUMP * R.Parts.fuelLost(state)) * R.Fuel.power(state)
    return math.max(0.2, engine * (1 - Petrol.SLIP.power * Petrol.slip(state)))
end

function Petrol.stalls(state, minutes, now)
    if state.timingGone or R.Fuel.dead(state) or R.Parts.fuelLost(state) >= 1 then return true end
    local starved = math.max(late(state, "fuelFilter", now) - 0.5, late(state, "ignition", now) - Petrol.MISFIRE.stallsFrom, R.Fuel.starves(state), R.Parts.fuelLost(state) - 0.5)
    return starved > 0 and chance(1 - math.exp(-minutes * starved / Engine.STALLS_EVERY))
end

-- As a 1982 to 1995 computer counts them out; it takes a misfire for a lean mixture
Petrol.CODES = {
    { pid = 44, fmi = 0, flash = 44, text = "Oxygen sensor: lean", bad = function(s, now) return late(s, "fuelFilter", now) >= 0.5 or late(s, "ignition", now) >= 0.5 or R.Fuel.starves(s) > 0 or R.Parts.fuelLost(s) >= 0.5 end },
    { pid = 45, fmi = 0, flash = 45, text = "Oxygen sensor: rich", bad = function(s, now) return late(s, "engineAir", now) >= 0.5 end },
    { pid = 14, fmi = 0, flash = 14, text = "Coolant sensor: hot", bad = function(s) return (s.heat or 0) >= Engine.DAMAGE end },
}

function Petrol.lamps(state, now)
    local lamps = { oil = (state.oilPsi or 99) < Petrol.LOW_OIL_PSI, temp = (state.heat or 0) >= Engine.HOT }
    if not Petrol.hasComputer(state) then return lamps end
    lamps.check = false
    for _, code in ipairs(Petrol.CODES) do
        if code.bad(state, now) then lamps.check = true end
    end
    return lamps
end

Petrol.DONE = {
    coolant = Engine.DONE.coolant,
    coolantHose = Engine.DONE.coolantHose,
    belts = Engine.DONE.belts,
    timingBelt = function(state) state.timingGone = nil end,
    ignition = function(state) state.fouled = nil end,
    gearbox = Engine.DONE.gearbox,
}
for id, done in pairs(R.Parts.DONE) do Petrol.DONE[id] = done end
