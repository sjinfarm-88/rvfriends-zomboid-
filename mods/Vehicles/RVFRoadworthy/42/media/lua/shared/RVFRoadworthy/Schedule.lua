require "RVFRoadworthy/Kinds"

local R = RVFRoadworthy

-- Every figure that decides when something is due, how long it lasts and how long the work takes.
-- miles = driven, engineHours = engine running, days = calendar. The first to run out makes the service due.
-- life = miles or days until the part is worn out. hours = shop time on the game's clock, best and slowest.
R.TILES_PER_MILE = 1609

local A = "https://dds.georgia.gov/section-62"
local PREVOST = "https://techpub.prevostcar.com"
local GREAT_DANE = "trailer owner's manual, on the plan page"
local SEMI = "1990s tractor service books, on the plan page"
local SHOES = "https://www.jittruckparts.com/blog/how-long-do-brake-shoes-last"

R.SERVICES = {
    airDrain = {
        name = "Drain the air tanks", icon = "Item_MetalBucket",
        on = { semi = { days = 1 }, truck = { days = 1 }, bus = { days = 1 }, armytruck = { days = 1 },
            semitrailer = { days = 1 }, coach = { days = 180 } },
        source = A .. " and " .. PREVOST,
        place = "tanks",
        hours = { 0.05, 0.1 },
    },
    brakeAdjust = {
        name = "Adjust the brakes", icon = "Item_Wrench",
        on = { semi = { miles = 15000 }, truck = { miles = 15000 }, bus = { miles = 15000 }, coach = { miles = 15000 },
            semitrailer = { miles = 15000, days = 180 }, camper = { miles = 3000, days = 90 },
            bigtrailer = { miles = 3000, days = 90 } },
        source = SEMI .. ", " .. GREAT_DANE .. ", Dexter trailer schedule",
        place = "wheel",
        hours = { 0.5, 1.5 },
        tools = { "Wrench" },
        skill = "Mechanics", xp = 6,
    },
    airLines = {
        name = "Replace a leaking air hose", icon = "Item_RubberHose",
        on = {},
        faulty = function(state) return (state.leakFront or 0) + (state.leakRear or 0) > 0 end,
        source = "by condition: a leak test loses more than 2 psi a minute",
        place = "tanks",
        hours = { 0.5, 1.5 },
        tools = { "Wrench" },
        items = { { "Base.RubberHose", 1 }, { "Base.NutsBolts", 1 } },
        skill = "Mechanics", xp = 8,
    },
    linings = {
        name = "Replace the brake linings", icon = "Item_CarBrakes",
        on = { semi = { life = 300000 }, truck = { life = 110000 }, bus = { life = 110000 }, coach = { life = 200000 },
            semitrailer = { life = 300000 }, camper = { life = 50000 }, bigtrailer = { life = 50000 } },
        source = SHOES .. "; the coach and the small trailers are our estimate",
        place = "wheel",
        hours = { 2, 4 },
        tools = { "Wrench", "LugWrench", "Jack" },
        items = { { "Base.NormalBrake2", 2 } },
        skill = "Mechanics", xp = 20,
        level = 3,
    },
    cage = {
        name = "Wind back the spring brakes by hand", icon = "Item_Wrench",
        on = {},
        offered = function(state) return R.KINDS[state.kind].brakes == "spring" and not state.caged end,
        source = "https://www.gov.nl.ca/airbrakemanual/how-the-basic-system-works/mechanical-release/",
        place = "wheel",
        hours = { 0.25, 0.75 },
        tools = { "Wrench" },
        skill = "Mechanics", xp = 3,
    },
    uncage = {
        name = "Let the spring brakes work again", icon = "Item_Wrench",
        on = {},
        offered = function(state) return state.caged == true end,
        source = "https://www.gov.nl.ca/airbrakemanual/how-the-basic-system-works/mechanical-release/",
        place = "wheel",
        hours = { 0.25, 0.75 },
        tools = { "Wrench" },
        skill = "Mechanics", xp = 3,
    },
}

R.SERVICE_ORDER = { "airLines", "airDrain", "brakeAdjust", "linings", "cage", "uncage" }

-- share of the interval used up: "soon" from here, "overdue" from here. Overdue work wears parts faster.
R.SOON = 0.9
R.OVERDUE = 1.25
R.OVERDUE_WEAR = 2

R.HOSE_LEAK_PSI_A_MINUTE = { 3, 10 }
R.MILES_BETWEEN_SPLIT_HOSES = 60000

R.FOUND_MILES = {
    semi = { 200000, 800000 }, truck = { 20000, 120000 }, bus = { 60000, 180000 }, coach = { 100000, 500000 },
    armytruck = { 10000, 60000 }, semitrailer = { 80000, 400000 }, camper = { 5000, 40000 },
    bigtrailer = { 2000, 30000 }, motorhome = { 20000, 90000 },
}
R.FOUND_WITH_A_LEAK = 0.15
R.FOUND_LATE_UP_TO = 1.4
