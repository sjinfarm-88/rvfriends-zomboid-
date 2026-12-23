require "RVFRoadworthy/Schedule"

-- Engine swaps. Each recipe is a list of jobs like the services, in any order that the real work allows
local R = RVFRoadworthy
local Swap = {}
R.Swap = Swap

local STATION = "https://www.therangerstation.com/"
local DRIVE = "https://www.thedrive.com/gear-up/5081/the-build-part-vii-an-fj62-v-8-swap-labor-guide"
local HOURS = "; hours are our estimate from " .. DRIVE

-- hours: shop time of a level 5 mechanic. skills: what the hardest work takes. A step without hours is not part of the job
Swap.RECIPES = {
    same = { hours = { out = 6, fit = 5, cooling = 1, exhaust = 1, start = 1 }, skills = { mechanics = 4 },
        source = "the same engine again, https://engineerfix.com" .. HOURS },
    stock = { hours = { out = 7, mounts = 4, gearbox = 4, fit = 5, cooling = 2, exhaust = 2, fuel = 2, wiring = 4, start = 1 },
        skills = { mechanics = 5, welding = 2, electricity = 2 }, source = "back to what the factory fitted" .. HOURS },
    v6 = { hours = { out = 7, mounts = 2, gearbox = 4, fit = 6, cooling = 2, exhaust = 2, fuel = 1, wiring = 4, start = 1 },
        skills = { mechanics = 5, electricity = 2 }, source = "Ford fitted these itself, so all of it bolts on" .. HOURS },
    v8 = { hours = { out = 7, mounts = 8, firewall = 2, gearbox = 10, springs = 4, fit = 7, cooling = 5, exhaust = 4, fuel = 2, wiring = 14, start = 2 },
        skills = { mechanics = 7, welding = 3, electricity = 4 }, heats = 20, sags = 0.2,
        source = STATION .. "tech/explorer-5-0-engine-swap/" .. HOURS },
    d4 = { hours = { out = 7, mounts = 20, firewall = 4, gearbox = 12, springs = 10, fit = 8, cooling = 5, exhaust = 4, fuel = 6, wiring = 4, start = 2 },
        skills = { mechanics = 8, welding = 6, electricity = 2 }, heats = 25, sags = 0.65,
        source = STATION .. "cummins-4bt-ranger/" .. HOURS },
    d8 = { hours = { out = 7, mounts = 24, firewall = 20, gearbox = 14, springs = 16, fit = 9, cooling = 6, exhaust = 6, fuel = 6, wiring = 6, start = 2 },
        skills = { mechanics = 9, welding = 7, electricity = 3 }, heats = 30, sags = 1,
        source = "https://www.ford-trucks.com/forums/326050-7-3-in-a-ranger.html" .. HOURS },
}

local RECIPE_OF = { v6_29 = "v6", v6_30 = "v6", v6_40 = "v6", v8_50 = "v8", d4_39 = "d4", d8_73 = "d8" }

local WRENCHES = { "Wrench", "Ratchet" }
local WELDER = { "WeldingMask" }

-- after: what has to be finished first. optional: the engine runs without it, and suffers
Swap.STEPS = {
    { id = "out", place = "engine", hoist = "lifts", tools = { "Wrench", "Ratchet", "Screwdriver", "Base.Bucket" } },
    { id = "mounts", place = "engine", after = { "out" }, weld = true, bolts = 4 },
    { id = "firewall", place = "cooling", after = { "out" }, weld = true, sheet = 2 },
    { id = "gearbox", place = "gearbox", after = { "out" }, tools = { "Wrench", "Ratchet", "Jack" }, bolts = 2 },
    { id = "springs", place = "engine", after = {}, optional = true, tools = { "Wrench", "Ratchet", "Jack" }, items = { { "Base.NormalSuspension2", 2 } } },
    { id = "fit", place = "engine", after = { "mounts", "firewall", "gearbox" }, hoist = "brings", tools = WRENCHES, bolts = 2 },
    { id = "cooling", place = "cooling", after = { "fit" }, optional = true, tools = { "Screwdriver" }, items = { { "Base.RubberHose", 2 } },
        fill = { "RVFRoadworthy.Coolant", 8 } },
    { id = "exhaust", place = "engine", after = { "fit" }, tools = { "Wrench", "Hacksaw" }, items = { { "Base.MetalPipe", 2 } } },
    { id = "fuel", place = "fuel", after = { "fit" }, tools = { "Wrench" }, items = { { "Base.RubberHose", 1 } } },
    { id = "wiring", place = "engine", after = { "fit" }, wire = true, tools = { "Pliers", "Screwdriver" }, items = { { "Base.ElectricWire", 3 } } },
    { id = "start", place = "engine", after = { "fit", "exhaust", "fuel", "wiring" }, tools = WRENCHES },
}

Swap.BEST, Swap.SLOWEST = 0.65, 1.35
Swap.XP_AN_HOUR = 4
Swap.MILES_BETWEEN_CRACKS = 3000
Swap.CRACKED_WEARS_GEARS = 3

local function hard(step, level)
    return (step.id == "gearbox" or step.id == "fit" or step.id == "start") and level or math.max(2, level - 3)
end

function Swap.id(recipe, step)
    return "swap_" .. recipe .. "_" .. step
end

local function offered(recipe, step)
    return function(state) return state.swap ~= nil and state.swap.recipe == recipe and Swap.open(state, step) end
end

local function itemsOf(step, welded)
    local items = {}
    for _, item in ipairs(step.items or {}) do items[#items + 1] = item end
    if welded then items[#items + 1] = step.sheet and { "Base.SheetMetal", step.sheet } or { "Base.MetalBar", 4 } end
    if step.bolts then items[#items + 1] = { "Base.NutsBolts", step.bolts } end
    return items
end

local function skillOf(step, skills)
    if step.weld and skills.welding then return "MetalWelding", 1 end
    if step.wire then return "Electricity", skills.electricity end
    return "Mechanics", hard(step, skills.mechanics)
end

local function fills(step, hours, skill)
    if skill == "MetalWelding" then return { { "Base.BlowTorch", hours }, { "Base.WeldingRods", hours } } end
    return step.fill and { step.fill } or nil
end

for name, recipe in pairs(Swap.RECIPES) do
    for _, step in ipairs(Swap.STEPS) do
        local hours = recipe.hours[step.id]
        if hours then
            local skill, level = skillOf(step, recipe.skills)
            local id = Swap.id(name, step.id)
            R.SERVICES[id] = {
                name = "Engine swap, " .. step.id, icon = "Item_EngineParts", words = "swap_" .. step.id, manual = "swaps",
                on = {}, engine = true, exact = true, swap = step.id, hoist = step.hoist, source = recipe.source, place = step.place,
                offered = offered(name, step), hours = { hours * Swap.BEST, hours * Swap.SLOWEST },
                tools = skill == "MetalWelding" and WELDER or step.tools or WRENCHES, items = itemsOf(step, skill == "MetalWelding"), fills = fills(step, hours, skill),
                skill = skill, level = level, xp = hours * Swap.XP_AN_HOUR, anim = skill == "MetalWelding" and "BlowTorch" or nil,
            }
        end
    end
end

for _, name in ipairs({ "same", "stock", "v6", "v8", "d4", "d8" }) do
    for _, step in ipairs(Swap.STEPS) do
        if Swap.RECIPES[name].hours[step.id] then R.SERVICE_ORDER[#R.SERVICE_ORDER + 1] = Swap.id(name, step.id) end
    end
end

R.SERVICES.mountWeld = {
    name = "Weld the cracked engine mounts", icon = "Item_WeldingRods", words = "mountWeld", manual = "swaps", engine = true,
    on = {}, faulty = function(state) return state.mountCracked == true end,
    source = "by condition: the engine knocks and rocks",
    place = "engine", hours = { 1, 3 }, tools = WELDER, fills = { { "Base.BlowTorch", 3 }, { "Base.WeldingRods", 3 } },
    skill = "MetalWelding", xp = 10, anim = "BlowTorch",
}
table.insert(R.SERVICE_ORDER, 1, "mountWeld")

-- Any other vehicle can give up its engine, and take one of the same kind back
R.SERVICES.pullEngine = {
    name = "Pull the engine", icon = "Item_EngineParts", manual = "swaps", engine = true, exact = true, on = {},
    offered = function(state) return state.donor and not Swap.isOut(state) end,
    source = "the first step of a swap" .. HOURS, place = "engine", hours = { 4.5, 9.5 }, hoist = "lifts",
    tools = { "Wrench", "Ratchet", "Screwdriver", "Base.Bucket" }, skill = "Mechanics", xp = 20,
}
R.SERVICES.refitEngine = {
    name = "Fit an engine", icon = "Item_EngineParts", manual = "swaps", engine = true, exact = true, on = {},
    offered = function(state) return state.donor and Swap.isOut(state) end,
    source = "the same engine again" .. HOURS, place = "engine", hours = { 5, 11 }, hoist = "brings",
    tools = WRENCHES, items = { { "Base.NutsBolts", 2 }, { "Base.RubberHose", 1 } }, fills = { { "RVFRoadworthy.Coolant", 8 } },
    skill = "Mechanics", xp = 30,
}
R.SERVICE_ORDER[#R.SERVICE_ORDER + 1] = "pullEngine"
R.SERVICE_ORDER[#R.SERVICE_ORDER + 1] = "refitEngine"

function Swap.recipeFor(built, factory, to)
    if to == built then return "same" end
    return to == factory and "stock" or RECIPE_OF[to]
end

-- Whether this step can be worked on now
function Swap.open(state, step)
    local swap = state.swap
    if swap.done[step.id] then return false end
    local hours = Swap.RECIPES[swap.recipe].hours
    for _, id in ipairs(step.after or {}) do
        if hours[id] and not swap.done[id] then return false end
    end
    return true
end

function Swap.hours(recipe)
    local total = 0
    for _, hours in pairs(Swap.RECIPES[recipe].hours) do total = total + hours end
    return total
end

local function carries(state, vehicle)
    return state.engine and state.engine.id or RVFVehicles.factoryEngine(vehicle)
end

-- Only our own rebuilt vehicles: we know what fits in them and can show it
function Swap.engines(vehicle)
    local factory = RVFVehicles and R.enginesOurs() and RVFVehicles.factoryEngine(vehicle)
    return factory and RVFVehicles.engines or nil, factory
end

function Swap.plan(state, vehicle, to)
    local engines, factory = Swap.engines(vehicle)
    if not engines or not engines[to] then return false end
    if state.swap and (state.swap.old or Swap.begun(state.swap)) then return false end
    local recipe = Swap.recipeFor(state.built or carries(state, vehicle), factory, to)
    if not recipe then return false end
    state.swap = { to = to, recipe = recipe, done = { out = Swap.isOut(state) or nil } }
    return true
end

-- With only the old engine out, another one can still be chosen
function Swap.begun(swap)
    for step in pairs(swap.done) do
        if step ~= "out" then return true end
    end
    return false
end

function Swap.cancel(state)
    if not state.swap or state.swap.done.out or Swap.begun(state.swap) then return false end
    state.swap = nil
    return true
end

-- Engines are { id, miles, hours, condition }, wherever they are: under a hood, on a hoist or on a pallet
function Swap.bring(state, engine)
    local swap = state.swap
    if not swap or swap.engine or swap.done.fit or engine.id ~= swap.to then return false end
    swap.engine = engine
    return true
end

function Swap.collect(state)
    local swap = state.swap
    local old = swap and swap.old
    if old then swap.old = nil end
    return old
end

function Swap.isOut(state)
    return state.engine ~= nil and state.engine.id == "none"
end

-- Miles and hours of the engine itself, which may have seen another vehicle before this one
function Swap.age(state)
    local engine = state.engine
    if not engine then return state.miles, state.engineHours end
    return engine.miles + state.miles - engine.from.miles, engine.hours + state.engineHours - engine.from.hours
end

local function setCondition(vehicle, condition)
    local part = vehicle:getPartById("Engine")
    if not part or part:getCondition() == condition then return end
    part:setCondition(condition)
    vehicle:transmitPartCondition(part)
end

-- An engine part in ruins is what keeps the game from starting a truck without an engine
function Swap.keepOff(vehicle, state)
    if Swap.isOut(state) then setCondition(vehicle, 0) end
end

local function refresh(vehicle)
    if RVFVehicles then RVFVehicles.refresh(vehicle) end
end

local WORKED = {}

local function takeOut(state, vehicle, id)
    local part = vehicle:getPartById("Engine")
    local miles, hours = Swap.age(state)
    state.engine = { id = "none", diesel = R.KINDS[state.kind].diesel, miles = 0, hours = 0, from = { miles = state.miles, hours = state.engineHours } }
    local condition = part and part:getCondition() or 0
    Swap.keepOff(vehicle, state)
    refresh(vehicle)
    return { id = id, miles = miles, hours = hours, condition = condition }
end

local function putIn(state, vehicle, engine)
    state.engine = { id = engine.id, diesel = RVFVehicles.engines[engine.id].fuel == "diesel", miles = engine.miles, hours = engine.hours, from = { miles = state.miles, hours = state.engineHours } }
    Swap.settle(state, vehicle)
    setCondition(vehicle, engine.condition)
    refresh(vehicle)
end

function WORKED.out(state, vehicle)
    state.built = state.built or carries(state, vehicle)
    state.swap.old = takeOut(state, vehicle, carries(state, vehicle))
end

function WORKED.mounts(state, _, level)
    local wanted = Swap.RECIPES[state.swap.recipe].skills.welding or 0
    state.weakMounts = level < wanted and (wanted - level) / wanted or nil
    state.mountCracked = nil
end

function WORKED.springs(state)
    state.swap.sprung = true
end

function WORKED.cooling(state)
    state.swap.cooled, state.radiatorLeak = true, nil
end

function WORKED.start(state, vehicle)
    local swap = state.swap
    local recipe, engine = Swap.RECIPES[swap.recipe], swap.engine
    if swap.recipe ~= "same" then
        state.sags = not swap.sprung and recipe.sags or nil
        state.heats = not swap.cooled and recipe.heats or nil
    end
    state.built, state.swap = engine.id, nil
    putIn(state, vehicle, engine)
end

-- The engine a job with the hoist takes to be done; nil when it takes none
function Swap.takes(state, id)
    if R.SERVICES[id].hoist ~= "brings" then return nil end
    return state.swap and state.swap.to or state.donor
end

local FRESH = { "engineOil", "fuelFilter", "coolant", "coolantTest", "gearboxFluid" }
local OF_THE_ENGINE = { "beltGone", "splitCoolant", "timing", "timingGone", "airInFuel", "fuelWater", "turboWorn", "engineWear", "oilPsi", "heat",
    "fouled", "fouling", "spoiltFilter", "glowWorn", "shots", "warmer", "pluggedIn", "warmerOn", "sprayed" }

-- From here on the vehicle is looked after as what it now is. A swap ends with new oil, filters and coolant
function Swap.settle(state, vehicle)
    local held = R.Fuel.dieselShare(state)
    state.kind, state.codes = R.kindOf(vehicle), {}
    R.Fuel.holds(state, held)
    for _, field in ipairs(OF_THE_ENGINE) do state[field] = nil end
    R.engineOf(state.kind).found(state, vehicle:getScript():getName(), state.engine.id)
    state.fuelWater = state.fuelWater and 0
    R.Parts.cameWith(state, state.engine.miles)
    local now = R.State.now()
    for id, service in pairs(R.SERVICES) do
        if service.engine and service.on[state.kind] and not state.done[id] then
            state.done[id] = { miles = state.miles, engineHours = state.engineHours, at = now }
        end
    end
    for _, id in ipairs(FRESH) do
        if state.done[id] then state.done[id] = { miles = state.miles, engineHours = state.engineHours, at = now } end
    end
end

-- engine = what the hoist has brought. Gives back the engine that now hangs on it
function Swap.finish(state, vehicle, id, level, engine)
    local step = R.SERVICES[id].swap
    if id == "pullEngine" then return takeOut(state, vehicle, state.donor) end
    if id == "refitEngine" then return putIn(state, vehicle, engine) end
    if engine then Swap.bring(state, engine) end
    if step then
        state.done[id] = nil
        state.swap.done[step] = true
        if WORKED[step] then WORKED[step](state, vehicle, level) end
    elseif id == "mountWeld" then
        state.mountCracked = nil
        if level >= Swap.GOOD_WELD then state.weakMounts = nil end
    end
    return Swap.collect(state)
end

Swap.GOOD_WELD = 6

-- What was left out or done badly shows on the road
function Swap.drive(state, miles)
    if state.weakMounts and not state.mountCracked and ZombRandFloat(0, 1) < miles * state.weakMounts / Swap.MILES_BETWEEN_CRACKS then
        state.mountCracked = true
    end
    state.dryMiles = (state.dryMiles or 0) + miles * (state.sags or 0)
end

function Swap.view(state)
    local swap = state.swap
    if not swap then return nil end
    return { to = swap.to, recipe = swap.recipe, done = swap.done, engine = swap.engine, old = swap.old }
end
