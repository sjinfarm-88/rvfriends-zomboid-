require "RVFRoadworthy/Schedule"

-- What wears out around an engine without a service of its own: alternator, starter, water pump, radiator, fuel pump
local R = RVFRoadworthy
local Parts = {}
R.Parts = Parts

local PLAN = "tables of real part lives on the plan page"
local DRIVE = "https://www.thedrive.com/maintenance-repair/39330/how-long-do-alternators-last (80,000 to 150,000 miles)"
local RICK = "https://ricksfreeautorepairadvice.com/how-to-rebuild-an-alternator-yourself-and-save-big-money/"
local PETROL = { "car", "pickup", "van", "motorhome" }
local ALL = { "semi", "truck", "bus", "coach", "armytruck", "dieselpickup", "dieselvan", "car", "pickup", "van", "motorhome" }
local WRENCHES = { "Wrench", "Ratchet" }

Parts.FAILS_FROM = 0.85
Parts.BATTERY_LASTS = 45
Parts.LIGHTS_TAKE = 1.5
Parts.FLAT = 0.02
Parts.COVERS = 0.5
Parts.GAME_CHARGES = 0.001
Parts.RADIATOR_EMPTIES_IN, Parts.PUMP_EMPTIES_IN = 30, 180
Parts.MILES_BETWEEN = { leaks = 150000, neglected = 20000 }
Parts.OLD_COOLANT_WEARS = 3
Parts.WEAK_PUMP = 0.5
Parts.LOW_COOLANT, Parts.TOP_UP = 0.7, 0.9
Parts.CRUST_CLICKS = 0.4

local function lives(kinds, miles)
    local on = {}
    for _, kind in ipairs(kinds) do on[kind] = { life = miles } end
    return on
end

local function add(id, before, service)
    service.engine, service.manual, service.on = true, service.manual or "diesel", service.on or {}
    service.skill = service.skill or "Mechanics"
    R.addService(id, before, service)
end

local function cooled(count) return { spring = { "RVFRoadworthy.Coolant", 2 * count }, assisted = { "RVFRoadworthy.Coolant", 2 * count }, hydraulic = { "RVFRoadworthy.Coolant", count } } end

local function rebuild(worn)
    return function(state) return (state[worn] or 0) >= Parts.FAILS_FROM end, function(state) return state[worn] end
end

add("alternator", "ignition", {
    name = "Replace the alternator", icon = "Item_RVFRoadworthy_Alternator", on = lives(ALL, 115000), wears = "altWorn", source = DRIVE,
    place = "engine", hours = { 2, 4 }, tools = WRENCHES, items = { { "RVFRoadworthy.Alternator", 1 } }, xp = 10,
})
add("starter", "ignition", {
    name = "Replace the starter", icon = "Item_RVFRoadworthy_Starter", on = lives(ALL, 125000), wears = "starterWorn",
    source = "https://www.fabheavyparts.com/blogs/buyers-guide/how-long-do-car-starters-last (100,000 miles and more); " .. PLAN,
    place = "engine", hours = { 1, 3 }, tools = WRENCHES, items = { { "RVFRoadworthy.Starter", 1 } }, xp = 10,
})
add("waterPump", "coolantTest", {
    name = "Replace the water pump", icon = "Item_RVFRoadworthy_WaterPump", on = lives(ALL, 115000), wears = "pumpWorn", exact = true,
    source = "https://www.brakeandfrontend.com/diagnostic-solutions-replacing-water-pumps-as-preventive-maintenance/ (100,000 miles and more); " .. PLAN,
    place = "cooling", hours = { 2, 4 }, tools = WRENCHES, items = { { "RVFRoadworthy.WaterPump", 1 } }, fill = cooled(4), xp = 14,
})
add("fuelPump", "ignition", {
    name = "Replace the fuel pump", icon = "Item_RVFRoadworthy_FuelPump", manual = "petrol", on = lives(PETROL, 125000), wears = "fuelPumpWorn",
    source = "https://www.yourmechanic.com/article/how-long-does-a-fuel-pump-usually-last (100,000 to 200,000 miles)",
    place = "fuel", hours = { 1.5, 3 }, tools = { "Wrench", "Ratchet", "Screwdriver" }, items = { { "RVFRoadworthy.FuelPump", 1 } }, xp = 12,
})

local leaks = function(state) return state.radiatorLeak == true end
add("radiatorSolder", "airLines", {
    name = "Solder the leaking radiator", icon = "Item_BlowTorch", faulty = leaks, exact = true,
    source = "https://fatboysoffroad.com/how-to-solder-radiator/",
    place = "cooling", hours = { 1.5, 3 }, tools = { "WeldingMask", "Screwdriver" }, items = { { "Base.CopperScrap", 1 }, { "Base.SteelWool", 1 } },
    fills = { { "Base.BlowTorch", 2 } }, fill = cooled(4), skill = "MetalWelding", level = 4, xp = 12, anim = "BlowTorch",
})
add("radiator", "airLines", {
    name = "Replace the radiator", icon = "Item_RVFRoadworthy_Radiator", faulty = leaks, exact = true, source = PLAN,
    place = "cooling", hours = { 2, 5 }, tools = { "Wrench", "Screwdriver" }, items = { { "RVFRoadworthy.Radiator", 1 } }, fill = cooled(6), xp = 12,
})
add("tapStarter", "fuelWater", {
    name = "Tap the starter", icon = "Item_BallPeenHammer", exact = true,
    offered = function(state) return state.starterStuck == true end, pressing = function() return R.OVERDUE end,
    source = "https://haynes.com/en-au/tips-tutorials/5-ways-your-starter-motor-can-fail-and-how-deal-it",
    place = "engine", hours = { 0.05, 0.1 }, tools = { "Hammer" }, xp = 1,
})
add("topUp", "fuelWater", {
    name = "Top up the coolant", icon = "Item_RVFRoadworthy_Coolant", exact = true,
    offered = function(state) return (state.coolantLevel or 1) < Parts.TOP_UP end,
    pressing = function(state) return state.coolantLevel < Parts.LOW_COOLANT and R.OVERDUE or 1 end,
    source = "the lamp for low coolant lights at " .. Parts.LOW_COOLANT, place = "cooling", hours = { 0.05, 0.15 }, fill = cooled(3), xp = 1,
})

for id, worn in pairs({ rebuildAlternator = "altWorn", rebuildStarter = "starterWorn" }) do
    local offered, pressing = rebuild(worn)
    add(id, "turbo", {
        name = id == "rebuildStarter" and "Rebuild the starter" or "Rebuild the alternator", icon = "Item_RVFRoadworthy_BrushKit", exact = true,
        offered = offered, pressing = pressing, source = RICK, place = "engine", hours = { 3, 6 }, tools = { "Wrench", "Ratchet", "Screwdriver" },
        items = { { "RVFRoadworthy.BrushKit", 1 } }, skill = "Electricity", level = 6, xp = 24,
    })
end

local function share(worn)
    return math.max(0, math.min(1, ((worn or 0) - Parts.FAILS_FROM) / (1 - Parts.FAILS_FROM)))
end

local function chance(odds)
    return ZombRandFloat(0, 1) < odds
end

-- How much of the current that a running engine uses its alternator still makes
function Parts.charging(state)
    return state.beltGone and 0 or (1 - share(state.altWorn)) * (1 - R.DIRTY_TERMINALS_LOSE * (state.crust or 0))
end

function Parts.short(state)
    return Parts.charging(state) < Parts.COVERS
end

-- What is left in the battery of a running engine, with what the game puts back taken off again
function Parts.battery(state, charge, minutes, lights)
    if not Parts.short(state) then return charge end
    local missing = 1 - Parts.charging(state) / Parts.COVERS
    return math.max(0, charge - minutes * (missing * (lights and Parts.LIGHTS_TAKE or 1) / Parts.BATTERY_LASTS + Parts.GAME_CHARGES))
end

-- Without current the ignition, the fuel solenoid or the computer lets go. An army truck's engine needs none of them
function Parts.goesDark(state, charge)
    return Parts.short(state) and charge <= Parts.FLAT and state.kind ~= "armytruck"
end

-- One turn of the key: false when the starter only clicks. Crusted battery terminals do the same, but tapping doesn't help those
function Parts.cranks(state)
    if state.starterTapped then
        state.starterTapped, state.starterStuck = nil, nil
        return true
    end
    local stuck = chance(share(state.starterWorn))
    if not stuck and not chance(Parts.CRUST_CLICKS * (state.crust or 0)) then return true end
    state.starterStuck, state.clicks = stuck or nil, (state.clicks or 0) + 1
    return false
end

function Parts.seized(state)
    return (state.pumpWorn or 0) >= 1
end

function Parts.leak(state, minutes)
    local lost = share(state.pumpWorn) / Parts.PUMP_EMPTIES_IN + (state.radiatorLeak and 1 / Parts.RADIATOR_EMPTIES_IN or 0)
    if lost > 0 then state.coolantLevel = math.max(0, (state.coolantLevel or 1) - minutes * lost) end
end

function Parts.fuelLost(state)
    return share(state.fuelPumpWorn)
end

function Parts.drive(state, miles, now)
    local oldCoolant = R.State.late(state, "coolant", now)
    local pace = { pumpWorn = 1 + Parts.OLD_COOLANT_WEARS * oldCoolant }
    for _, id in ipairs({ "alternator", "starter", "waterPump", "fuelPump" }) do
        local service = R.SERVICES[id]
        local plan = service.on[state.kind]
        if plan then state[service.wears] = math.min(1, (state[service.wears] or 0) + miles / plan.life * (pace[service.wears] or 1)) end
    end
    local between = Parts.MILES_BETWEEN
    if not state.radiatorLeak and chance(miles * (1 / between.leaks + oldCoolant / between.neglected)) then state.radiatorLeak = true end
end

-- An engine brings its own pump, starter and alternator along, as worn as its miles say
function Parts.cameWith(state, miles)
    for _, id in ipairs({ "alternator", "starter", "waterPump", "fuelPump" }) do
        local plan = R.SERVICES[id].on[state.kind]
        state[R.SERVICES[id].wears] = plan and miles % plan.life / plan.life or nil
    end
    state.starterStuck, state.starterTapped = nil, nil
end

local function filled(state) state.coolantLevel = 1 end
local function mended(state) state.radiatorLeak, state.coolantLevel = nil, 1 end
local function newAlternator(state) state.altWorn = 0 end
local function newStarter(state) state.starterWorn, state.starterStuck, state.starterTapped = 0, nil, nil end

Parts.DONE = {
    alternator = newAlternator, rebuildAlternator = newAlternator, starter = newStarter, rebuildStarter = newStarter,
    waterPump = function(state) state.pumpWorn, state.coolantLevel = 0, 1 end,
    fuelPump = function(state) state.fuelPumpWorn = 0 end,
    radiator = mended, radiatorSolder = mended, topUp = filled,
    tapStarter = function(state) state.starterTapped, state.starterStuck = true, nil end,
}
