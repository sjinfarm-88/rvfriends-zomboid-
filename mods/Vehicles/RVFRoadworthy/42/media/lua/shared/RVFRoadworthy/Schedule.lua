require "RVFRoadworthy/Kinds"

local R = RVFRoadworthy

-- on: miles driven, engineHours run or calendar days between services, whichever comes first. life: until worn out.
-- hours: shop time on the game's clock, best and slowest mechanic.
R.TILES_PER_MILE = 1609

local A = "https://dds.georgia.gov/section-62"
local PREVOST = "https://techpub.prevostcar.com"
local TU_FLO = "Bendix Tu-Flo 550 compressor, https://manualmachine.com/bendix/tuflo550/1963467-user-manual"
local GREAT_DANE = "trailer owner's manual, on the plan page"
local SEMI = "1990s tractor service books, on the plan page"
local BENDIX = "Bendix service bulletin, NHTSA number SB-10055257"
local DEXTER = "Dexter trailer axle schedule, on the plan page"
local GM_VAN = "https://www.manualowl.com/am/GMC/1996-Savana%20Van/Manual/580?page=302"
local TIFFIN = "https://knowledge.tiffinmotorhomes.com"
local BUSES = "North Carolina school bus maintenance manual, https://itre.ncsu.edu/ncbussurplus/wp-content/uploads/sites/6/2020/09/PMMANUAL.pdf"
local ARMY = "Army lubrication order LO 9-2320-272-12, https://trucks5ton.tpub.com"
local OVERDRIVE = "https://www.overdriveonline.com/business/article/"
local HAYNES = "https://haynes.com/en-us/tips-tutorials/1988-1996-ford-f-150-f-250-f-350-pickup-truck-routine-maintenance-faq"
local IDI = "https://www.dieselhub.com/maintenance/6.9-7.3-idi-maintenance-schedule.html"
local AA1 = "https://www.aa1car.com/library/timing_belts_interference_engines.htm"
local SHOES = "https://www.jittruckparts.com/blog/how-long-do-brake-shoes-last"

R.SERVICES = {
    airDrain = {
        name = "Drain the air tanks", icon = "Item_MetalBucket",
        manual = "airBrakes",
        on = { semi = { days = 1 }, truck = { days = 1 }, bus = { days = 1 }, armytruck = { days = 1 },
            semitrailer = { days = 1 }, coach = { days = 180 } },
        source = A .. " and " .. PREVOST,
        place = "tanks",
        hours = { 0.05, 0.1 },
    },
    brakeAdjust = {
        name = "Adjust the brakes", icon = "Item_Wrench",
        manual = "airBrakes",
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
        manual = "airBrakes",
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
        manual = "airBrakes", big = true,
        on = { semi = { life = 300000 }, truck = { life = 110000 }, bus = { life = 110000 }, coach = { life = 200000 }, armytruck = { life = 110000 },
            semitrailer = { life = 300000 }, camper = { life = 50000 }, bigtrailer = { life = 50000 } },
        source = SHOES .. "; the coach, the army trucks and the small trailers are our estimate",
        wears = "lining",
        place = "wheel",
        hours = { 2, 4 },
        tools = { "Wrench", "LugWrench", "Jack" },
        items = { { "Base.NormalBrake2", 2 } },
        skill = "Mechanics", xp = 20,
    },
    hub = {
        name = "Replace a failed wheel bearing", icon = "Item_RVFRoadworthy_BearingSet",
        manual = "trailers", big = true,
        on = {},
        faulty = function(state) return state.hotHub == true end,
        source = "by condition: the hub runs hot and drags",
        place = "wheel",
        hours = { 1.5, 3 },
        tools = { "Wrench", "LugWrench", "Jack", "Hammer" },
        items = { { "RVFRoadworthy.BearingSet", 1 } },
        fill = { spring = { "RVFRoadworthy.GearOil", 1 }, electric = { "RVFRoadworthy.GreaseTube", 1 } },
        skill = "Mechanics", xp = 15,
    },
    bearings = {
        name = "Service the wheel bearings", icon = "Item_RVFRoadworthy_BearingSet",
        manual = "trailers", big = true,
        on = { semitrailer = { miles = 100000, days = 365 }, camper = { miles = 12000, days = 365 },
            bigtrailer = { miles = 12000, days = 365 } },
        source = GREAT_DANE .. ", " .. DEXTER,
        place = "wheel",
        hours = { 2, 5 },
        tools = { "Wrench", "LugWrench", "Jack" },
        fill = { spring = { "RVFRoadworthy.GearOil", 4 }, electric = { "RVFRoadworthy.GreaseTube", 3 } },
        skill = "Mechanics", xp = 15,
    },
    hubOil = {
        name = "Check the hub oil", icon = "Item_RVFRoadworthy_GearOil",
        manual = "trailers",
        on = { semitrailer = { miles = 1000 } },
        source = GREAT_DANE,
        place = "wheel",
        hours = { 0.1, 0.25 },
        fill = { spring = { "RVFRoadworthy.GearOil", 1 } },
        skill = "Mechanics", xp = 1,
    },
    magnets = {
        name = "Check the brake magnets and wiring", icon = "Item_ElectricWire",
        manual = "trailers",
        on = { camper = { miles = 6000, days = 180 }, bigtrailer = { miles = 6000, days = 180 } },
        source = DEXTER,
        place = "wheel",
        hours = { 0.5, 1.5 },
        tools = { "Screwdriver", "Pliers" },
        items = { { "Base.ElectricWire", 1 } },
        skill = "Electricity", xp = 8,
    },
    legs = {
        name = "Grease the landing legs", icon = "Item_RVFRoadworthy_GreaseGun",
        manual = "trailers",
        on = { semitrailer = { days = 180 } },
        source = GREAT_DANE,
        place = "legs",
        hours = { 0.15, 0.3 },
        tools = { "RVFRoadworthy.GreaseGun" },
        fill = { spring = { "RVFRoadworthy.GreaseTube", 1 } },
        skill = "Mechanics", xp = 2,
    },
    chassis = {
        name = "Grease the steering and suspension", icon = "Item_RVFRoadworthy_GreaseGun",
        manual = "airBrakes",
        on = { semi = { miles = 15000 }, truck = { miles = 15000 }, bus = { miles = 15000 }, coach = { days = 180 },
            motorhome = { miles = 7500, days = 365 } },
        source = PREVOST .. "; motorhomes " .. GM_VAN .. "; the trucks and buses get it with the brake adjustment, our estimate",
        place = "chassis",
        hours = { 0.5, 1 },
        tools = { "RVFRoadworthy.GreaseGun" },
        fill = { spring = { "RVFRoadworthy.GreaseTube", 2 }, hydraulic = { "RVFRoadworthy.GreaseTube", 1 } },
        skill = "Mechanics", xp = 5,
    },
    dryer = {
        name = "Replace the air dryer cartridge", icon = "Item_RVFRoadworthy_DryerCartridge",
        manual = "airBrakes",
        on = { semi = { miles = 300000, days = 1095 }, truck = { miles = 200000, days = 730 }, bus = { miles = 100000, days = 365 },
            coach = { days = 730 } },
        source = BENDIX .. " (1 to 3 years by use), " .. PREVOST,
        place = "dryer",
        hours = { 0.5, 1 },
        tools = { "Wrench" },
        items = { { "RVFRoadworthy.DryerCartridge", 1 } },
        skill = "Mechanics", xp = 8,
    },
    compressor = {
        name = "Rebuild the air compressor", icon = "Item_RVFRoadworthy_CompressorKit",
        manual = "airBrakes",
        on = { semi = { miles = 200000, engineHours = 7200, days = 730 }, truck = { miles = 200000, engineHours = 7200, days = 730 },
            bus = { miles = 200000, engineHours = 7200, days = 730 }, coach = { miles = 200000, engineHours = 7200, days = 730 } },
        source = TU_FLO .. " (24 months, 7,200 hours or 200,000 miles)",
        place = "compressor",
        hours = { 3, 6 },
        tools = { "Wrench", "Screwdriver" },
        items = { { "RVFRoadworthy.CompressorKit", 1 } },
        skill = "Mechanics", xp = 25,
    },
    roof = {
        name = "Reseal the roof", icon = "Item_RVFRoadworthy_RoofSealant",
        manual = "house",
        on = { coach = { days = 365 }, camper = { days = 365 }, motorhome = { days = 365 } },
        source = "motorhome and trailer owner's manuals, on the plan page",
        place = "roof",
        hours = { 3, 6 },
        tools = { "RVFRoadworthy.CaulkingGun" },
        items = { { "RVFRoadworthy.RoofSealant", 2 } },
        dry = true,
        skill = "Maintenance", xp = 10,
    },
    slideSeals = {
        name = "Wash the slide-out seals", icon = "Item_Sponge",
        manual = "house",
        on = { coach = { days = 180 } },
        source = TIFFIN .. " (every 3 to 6 months)",
        place = "slides",
        hours = { 0.5, 1 },
        tools = { "Sponge" },
        fill = { spring = { "Base.Soap2", 2 } },
        skill = "Maintenance", xp = 4,
    },
    waste = {
        name = "Empty the waste tank", icon = "Item_RubberHose",
        manual = "house",
        on = { coach = {} },
        share = function(state) return (state.waste or 0) / R.WASTE_TANK / 0.75 end,
        source = TIFFIN .. " (from three quarters full); tank size: a 1999 bus conversion holds as much waste as fresh water",
        place = "waste",
        hours = { 0.25, 0.5 },
        tools = { "RubberHose" },
        skill = "Maintenance", xp = 1,
    },
    freshTank = {
        name = "Disinfect the fresh water tank", icon = "Item_Bleach",
        manual = "house",
        on = { coach = { days = 90 } },
        source = "1996 motorhome owner's manual, https://www.manualslib.com/manual/805410/Fleetwood-1996.html?page=122",
        place = "freshTank",
        hours = { 0.5, 1 },
        tools = { "Funnel" },
        fluid = { "Base.Bleach", "Bleach", 0.4 },
        skill = "Maintenance", xp = 4,
    },
    airFilters = {
        name = "Wash the air conditioning filters", icon = "Item_Soap",
        manual = "house",
        on = { coach = { days = 60 } },
        source = "https://support.dometic.com, roof air conditioners (every 2 months when lived in)",
        place = "units",
        hours = { 0.2, 0.5 },
        fill = { spring = { "Base.Soap2", 1 } },
        skill = "Maintenance", xp = 2,
    },
    houseBatteries = {
        name = "Clean and top up the house batteries", icon = "Item_CarBattery",
        manual = "house",
        on = { coach = { days = 30 } },
        source = "https://www.trojanbattery.com/battery-maintenance (every month)",
        place = "batteries",
        hours = { 0.5, 1 },
        tools = { "Wrench" },
        fill = { spring = { "Base.BakingSoda", 1 } },
        skill = "Electricity", xp = 3,
    },
    engineOil = {
        name = "Change the engine oil and filter", icon = "Item_RVFRoadworthy_DieselOil",
        manual = "diesel", engine = true, exact = true,
        on = { semi = { miles = 15000 }, truck = { miles = 6000, days = 365 }, bus = { miles = 6000, days = 365 },
            armytruck = { miles = 6000, days = 180 }, coach = { miles = 40000, days = 365 },
            car = { miles = 5000, days = 180 }, pickup = { miles = 5000, days = 180 }, van = { miles = 5000, days = 180 }, motorhome = { miles = 5000, days = 180 },
            dieselpickup = { miles = 5000, days = 180 } },
        source = SEMI .. "; " .. BUSES .. "; " .. ARMY .. "; " .. PREVOST .. "; diesel pickups " .. IDI .. "; 40 quarts: Detroit Series 60 manual, page 149",
        place = "engine",
        hours = { 0.75, 1.5 },
        tools = { "Wrench", "Base.Bucket" },
        items = { { "RVFRoadworthy.OilFilter", 1 } },
        fill = { semi = { "RVFRoadworthy.DieselOil", 10 }, coach = { "RVFRoadworthy.DieselOil", 10 }, truck = { "RVFRoadworthy.DieselOil", 7 },
            bus = { "RVFRoadworthy.DieselOil", 7 }, armytruck = { "RVFRoadworthy.DieselOil", 5 }, dieselpickup = { "RVFRoadworthy.DieselOil", 3 },
            car = { "RVFRoadworthy.CarOil", 5 }, pickup = { "RVFRoadworthy.CarOil", 6 },
            van = { "RVFRoadworthy.CarOil", 5 }, motorhome = { "RVFRoadworthy.CarOil", 7 } },
        skill = "Mechanics", xp = 6,
        petrol = { icon = "Item_RVFRoadworthy_CarOil", items = { { "RVFRoadworthy.CarOilFilter", 1 } } },
    },
    fuelWater = {
        name = "Drain the water separator", icon = "Item_MetalBucket",
        manual = "diesel", engine = true,
        on = { semi = {}, truck = {}, bus = {}, armytruck = {}, coach = {}, dieselpickup = {} },
        share = function(state) return state.fuelWater or 0 end,
        source = "https://www.overdriveonline.com (drained before shutting down, or when the lamp lights)",
        place = "fuel",
        hours = { 0.05, 0.1 },
        skill = "Mechanics", xp = 1,
    },
    fuelFilter = {
        name = "Replace the fuel filter", icon = "Item_RVFRoadworthy_FuelFilter",
        manual = "diesel", engine = true,
        on = { semi = { miles = 15000 }, truck = { miles = 12000 }, bus = { miles = 12000 }, armytruck = { miles = 3000, days = 90 },
            coach = { miles = 40000, days = 365 },
            car = { miles = 15000 }, pickup = { miles = 15000 }, van = { miles = 15000 }, motorhome = { miles = 30000 },
            dieselpickup = { miles = 15000 } },
        source = SEMI .. "; " .. BUSES .. "; " .. ARMY .. "; the coach gets it with its oil",
        place = "fuel",
        hours = { 0.25, 0.75 },
        tools = { "Wrench" },
        items = { { "RVFRoadworthy.FuelFilter", 1 } },
        skill = "Mechanics", xp = 5,
        broken = function(state) return state.spoiltFilter == true end,
        petrol = { icon = "Item_RVFRoadworthy_CarFuelFilter", items = { { "RVFRoadworthy.CarFuelFilter", 1 } } },
    },
    drainFuel = {
        name = "Drain the wrong fuel", icon = "Item_MetalBucket",
        manual = "diesel", engine = true,
        on = {},
        faulty = function(state) return R.Fuel.wrong(state) > 0 end,
        source = "https://www.engineerfix.com (gas in a diesel, diesel in a gas engine), on the diesel page",
        place = "fuel",
        hours = { 0.5, 1 },
        tools = { "Wrench", "Base.Bucket", "RubberHose" },
        skill = "Mechanics", xp = 5,
    },
    clearWax = {
        name = "Clear waxed fuel", icon = "Item_RVFRoadworthy_WinterAdditive",
        manual = "diesel", engine = true, winter = true,
        on = {},
        faulty = function(state) return R.Cold.clogged(state) end,
        source = "https://uti.edu/blog/diesel/how-to-ungel-diesel-fuel-5-tips-and-tricks (treat the tank, a new filter filled with treatment)",
        place = "fuel",
        hours = { 0.5, 1 },
        tools = { "Wrench" },
        items = { { "RVFRoadworthy.WinterAdditive", 2 }, { "RVFRoadworthy.FuelFilter", 1 } },
        skill = "Mechanics", xp = 5,
    },
    exhaustFluid = {
        name = "Top up the exhaust fluid", icon = "Item_RVFRoadworthy_ExhaustFluid",
        manual = "diesel", engine = true, unlogged = true,
        on = {},
        offered = function(state) return R.Exhaust.offered(state) end,
        pressing = function(state) return R.Exhaust.pressing(state) end,
        source = "https://techpub.prevostcar.com/content/media/14681/view (pages 45 and 49: lamp at 12%, less power when empty, then 5 mph)",
        place = "fuel",
        hours = { 0.05, 0.1 },
        items = { { "RVFRoadworthy.ExhaustFluid", 1 } },
    },
    treatFuel = {
        name = "Treat the fuel for the winter", icon = "Item_RVFRoadworthy_WinterAdditive",
        manual = "diesel", engine = true, winter = true, unlogged = true,
        on = {},
        offered = function(state) return R.Cold.OFFERS.treatFuel(state) end,
        source = "one bottle a tank, before filling up: the design page Trevor picked",
        place = "fuel",
        hours = { 0.02, 0.02 },
        items = { { "RVFRoadworthy.WinterAdditive", 1 } },
    },
    glowPlugs = {
        name = "Replace the glow plugs", icon = "Item_RVFRoadworthy_GlowPlugs",
        manual = "diesel", engine = true, winter = true,
        on = { dieselpickup = { life = 100000 } },
        wears = "glowWorn",
        fitted = function(state) return R.Cold.aid(state) == "plugs" end,
        source = "https://dieselhub.com/maintenance/idi-glow-plugs.html (always all eight); 100,000 miles: https://www.ford-trucks.com/forums/1011053-glow-plug-life.html",
        place = "engine",
        hours = { 1, 2 },
        tools = { "Wrench" },
        items = { { "RVFRoadworthy.GlowPlugs", 1 } },
        skill = "Mechanics", xp = 6,
    },
    fitWarmer = {
        name = "Fit an engine warmer", icon = "Item_RVFRoadworthy_EngineWarmer",
        manual = "diesel", engine = true, winter = true, exact = true,
        on = {},
        offered = function(state) return R.Cold.OFFERS.fitWarmer(state) end,
        source = "https://answers.jegs.com/blog/51120-29-installation-instructions-for-freeze-plug-core-plug-block-heaters",
        place = "engine",
        hours = { 1, 2 },
        tools = { "Wrench", "Base.Bucket" },
        items = { { "RVFRoadworthy.EngineWarmer", 1 } },
        fill = { spring = { "RVFRoadworthy.Coolant", 4 }, assisted = { "RVFRoadworthy.Coolant", 4 }, hydraulic = { "RVFRoadworthy.Coolant", 3 } },
        skill = "Mechanics", xp = 8,
    },
    plugIn = {
        name = "Plug in the engine warmer", icon = "Item_RVFRoadworthy_EngineWarmer",
        manual = "diesel", engine = true, winter = true, unlogged = true, cord = true,
        on = {},
        offered = function(state) return R.Cold.OFFERS.plugIn(state) end,
        source = "https://www.slashgear.com/2322974/how-long-can-you-leave-diesel-truck-plugged-into-block-heater/ (20 F or lower, 2 to 4 hours)",
        place = "engine",
        hours = { 0.02, 0.02 },
    },
    fluidHolder = {
        name = "Clip in a can of starting fluid", icon = "Item_RVFRoadworthy_StartingFluid",
        manual = "diesel", engine = true, winter = true, exact = true,
        on = {},
        offered = function(state) return R.Cold.OFFERS.fluidHolder(state) end,
        source = "Detroit Diesel owner's manual, page 132 (starting aid); shots in a can are our own number",
        place = "engine",
        hours = { 0.05, 0.1 },
        fill = { spring = { "RVFRoadworthy.StartingFluid", 20 }, assisted = { "RVFRoadworthy.StartingFluid", 20 }, hydraulic = { "RVFRoadworthy.StartingFluid", 20 } },
        skill = "Mechanics", xp = 1,
    },
    sprayFluid = {
        name = "Spray starting fluid into the intake", icon = "Item_RVFRoadworthy_StartingFluid",
        manual = "diesel", engine = true, winter = true, exact = true, danger = true,
        on = {},
        offered = function(state) return R.Cold.OFFERS.sprayFluid(state) end,
        source = "Ford 7.3 owner's manual: starting fluid can cause explosive damage, https://manualmachine.com/ford/powerstroke73ldit/22882294-user-manual",
        place = "intake",
        hours = { 0.02, 0.02 },
        fill = { spring = { "RVFRoadworthy.StartingFluid", 1 }, assisted = { "RVFRoadworthy.StartingFluid", 1 }, hydraulic = { "RVFRoadworthy.StartingFluid", 1 } },
    },
    bleed = {
        name = "Bleed the air out of the fuel system", icon = "Item_Wrench",
        manual = "diesel", engine = true,
        on = {},
        faulty = function(state) return state.airInFuel == true end,
        source = "https://highwayandheavyparts.com (after running dry)",
        place = "fuel",
        hours = { 0.25, 0.75 },
        tools = { "Wrench" },
        skill = "Mechanics", xp = 6,
    },
    engineAir = {
        name = "Replace the engine air filter", icon = "Item_RVFRoadworthy_AirFilter",
        manual = "diesel", engine = true,
        on = { semi = { miles = 150000 }, coach = { miles = 150000 }, truck = { miles = 30000 }, bus = { miles = 30000 }, armytruck = { miles = 30000 },
            car = { miles = 30000 }, pickup = { miles = 30000 }, van = { miles = 30000 }, motorhome = { miles = 30000 },
            dieselpickup = { miles = 30000 } },
        source = OVERDRIVE .. "14878038/clean-air (standard filters at 150,000 miles); the smaller diesels: Ford 6.9 and 7.3 schedule, dieselhub.com",
        place = "intake",
        hours = { 0.2, 0.4 },
        items = { { "RVFRoadworthy.AirFilter", 1 } },
        skill = "Mechanics", xp = 3,
        petrol = { icon = "Item_RVFRoadworthy_CarAirFilter", items = { { "RVFRoadworthy.CarAirFilter", 1 } } },
    },
    coolantTest = {
        name = "Test the coolant and add conditioner", icon = "Item_RVFRoadworthy_CoolantConditioner",
        manual = "diesel", engine = true,
        on = { semi = { miles = 15000 }, truck = { miles = 12000 }, bus = { miles = 12000 }, armytruck = { days = 180 }, coach = { days = 365 },
            dieselpickup = { days = 365 } },
        source = OVERDRIVE .. "14878759/be-really-cool (every 15,000 to 20,000 miles); " .. BUSES .. "; " .. PREVOST,
        place = "cooling",
        hours = { 0.1, 0.25 },
        fill = { spring = { "RVFRoadworthy.CoolantConditioner", 1 }, assisted = { "RVFRoadworthy.CoolantConditioner", 1 },
            hydraulic = { "RVFRoadworthy.CoolantConditioner", 1 } },
        skill = "Mechanics", xp = 2,
    },
    coolant = {
        name = "Change the coolant", icon = "Item_RVFRoadworthy_Coolant",
        manual = "diesel", engine = true, exact = true,
        on = { semi = { miles = 150000 }, truck = { miles = 48000 }, bus = { miles = 48000 }, armytruck = { days = 1095 }, coach = { miles = 150000 },
            car = { miles = 30000, days = 900 }, pickup = { miles = 30000, days = 900 }, van = { miles = 30000, days = 900 }, motorhome = { miles = 30000, days = 900 },
            dieselpickup = { days = 1095 } },
        source = OVERDRIVE .. "14878759/be-really-cool (150,000 to 240,000 miles); " .. BUSES,
        place = "cooling",
        hours = { 1, 2 },
        tools = { "Screwdriver", "Base.Bucket" },
        fill = { semi = { "RVFRoadworthy.Coolant", 20 }, coach = { "RVFRoadworthy.Coolant", 24 }, truck = { "RVFRoadworthy.Coolant", 12 },
            bus = { "RVFRoadworthy.Coolant", 12 }, armytruck = { "RVFRoadworthy.Coolant", 12 },
            car = { "RVFRoadworthy.Coolant", 7 }, pickup = { "RVFRoadworthy.Coolant", 8 },
            van = { "RVFRoadworthy.Coolant", 8 }, motorhome = { "RVFRoadworthy.Coolant", 12 },
            dieselpickup = { "RVFRoadworthy.Coolant", 10 } },
        skill = "Mechanics", xp = 6,
        petrol = {},
    },
    coolantHose = {
        name = "Replace a split coolant hose", icon = "Item_RubberHose",
        manual = "diesel", engine = true, exact = true,
        on = {},
        faulty = function(state) return state.splitCoolant == true end,
        source = "by condition: coolant under the truck, the needle climbs",
        place = "cooling",
        hours = { 0.5, 1.5 },
        tools = { "Screwdriver" },
        items = { { "Base.RubberHose", 1 } },
        fill = { spring = { "RVFRoadworthy.Coolant", 8 }, assisted = { "RVFRoadworthy.Coolant", 8 },
            hydraulic = { "RVFRoadworthy.Coolant", 4 } },
        skill = "Mechanics", xp = 8,
        petrol = {},
    },
    belts = {
        name = "Replace the engine belts", icon = "Item_RVFRoadworthy_BeltSet",
        manual = "diesel", engine = true,
        on = { semi = { miles = 200000 }, coach = { miles = 100000 }, truck = { miles = 100000 }, bus = { miles = 100000 }, armytruck = { miles = 100000 },
            car = { miles = 60000 }, pickup = { miles = 60000 }, van = { miles = 60000 }, motorhome = { miles = 60000 },
            dieselpickup = { miles = 60000 } },
        broken = function(state) return state.beltGone == true end,
        source = "https://www.ccjdigital.com/business/article/14939866 (100,000 miles in hard service, up to 300,000 on the highway)",
        place = "cooling",
        hours = { 0.5, 1.5 },
        tools = { "Wrench" },
        items = { { "RVFRoadworthy.BeltSet", 1 } },
        skill = "Mechanics", xp = 8,
        petrol = {},
    },
    turbo = {
        name = "Rebuild the turbocharger", icon = "Item_RVFRoadworthy_TurboKit",
        manual = "diesel", engine = true,
        on = { semi = { life = 800000 }, coach = { life = 800000 }, truck = { life = 300000 }, bus = { life = 300000 }, armytruck = { life = 300000 },
            dieselpickup = { life = 300000 } },
        wears = "turboWorn",
        fitted = function(state) return not state.noTurbo end,
        source = "https://www.4statetrucks.com (800,000 miles and more with clean oil); the smaller diesels are our estimate",
        place = "intake",
        hours = { 4, 8 },
        tools = { "Wrench", "Ratchet", "Screwdriver" },
        items = { { "RVFRoadworthy.TurboKit", 1 } },
        skill = "Mechanics", xp = 30,
    },
    ignition = {
        name = "Tune up the ignition", icon = "Item_RVFRoadworthy_SparkPlugs",
        manual = "petrol", engine = true,
        on = { car = { miles = 30000, days = 900 }, pickup = { miles = 30000, days = 900 }, van = { miles = 30000, days = 900 }, motorhome = { miles = 30000, days = 900 } },
        source = HAYNES .. " (plugs, wires, cap and rotor at 30,000 miles or 30 months)",
        place = "engine",
        hours = { 0.75, 2 },
        tools = { "Wrench", "Ratchet" },
        items = { { "RVFRoadworthy.SparkPlugs", 1 }, { "RVFRoadworthy.IgnitionKit", 1 } },
        broken = function(state) return state.fouled == true end,
        skill = "Mechanics", xp = 8,
    },
    timingBelt = {
        name = "Replace the timing belt", icon = "Item_RVFRoadworthy_TimingBelt",
        manual = "petrol", engine = true,
        on = { car = { miles = 60000 }, pickup = { miles = 60000 }, van = { miles = 60000 } },
        fitted = function(state) return state.timing ~= nil end,
        broken = function(state) return state.timingGone == true end,
        source = AA1 .. " (about 60,000 miles for older engines)",
        place = "engine",
        hours = { 3, 6 },
        tools = { "Wrench", "Ratchet", "Screwdriver" },
        items = { { "RVFRoadworthy.TimingBelt", 1 } },
        skill = "Mechanics", xp = 20,
    },
    gearboxFluid = {
        name = "Change the gearbox fluid and filter", icon = "Item_RVFRoadworthy_GearboxFluid",
        manual = "petrol", engine = true, exact = true,
        on = { car = { miles = 30000 }, pickup = { miles = 30000 }, van = { miles = 30000 }, motorhome = { miles = 50000 },
            dieselpickup = { miles = 30000 } },
        source = HAYNES .. " (30,000 miles in hard use); motorhomes " .. GM_VAN,
        place = "gearbox",
        hours = { 1, 2 },
        tools = { "Wrench", "Base.Bucket" },
        items = { { "RVFRoadworthy.GearboxFilter", 1 } },
        fill = { car = { "RVFRoadworthy.GearboxFluid", 4 }, pickup = { "RVFRoadworthy.GearboxFluid", 5 },
            van = { "RVFRoadworthy.GearboxFluid", 5 }, motorhome = { "RVFRoadworthy.GearboxFluid", 6 },
            dieselpickup = { "RVFRoadworthy.GearboxFluid", 6 } },
        skill = "Mechanics", xp = 8,
    },
    gearbox = {
        name = "Rebuild the gearbox", icon = "Item_RVFRoadworthy_GearboxKit",
        manual = "petrol", engine = true, exact = true,
        on = { car = { life = 160000 }, pickup = { life = 160000 }, van = { life = 160000 }, motorhome = { life = 160000 },
            dieselpickup = { life = 160000 } },
        wears = "gearWorn",
        source = "120,000 to 200,000 miles, 8 to 15 hours: tables on the plan page",
        place = "gearbox",
        hours = { 8, 15 },
        tools = { "Wrench", "Ratchet", "Screwdriver", "Hammer", "Jack" },
        items = { { "RVFRoadworthy.GearboxKit", 1 }, { "RVFRoadworthy.GearboxFilter", 1 } },
        fill = { hydraulic = { "RVFRoadworthy.GearboxFluid", 11 } },
        skill = "Mechanics", xp = 60,
    },
    cage = {
        name = "Wind back the spring brakes by hand", icon = "Item_Wrench",
        manual = "airBrakes",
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
        manual = "airBrakes",
        on = {},
        offered = function(state) return state.caged == true end,
        source = "https://www.gov.nl.ca/airbrakemanual/how-the-basic-system-works/mechanical-release/",
        place = "wheel",
        hours = { 0.25, 0.75 },
        tools = { "Wrench" },
        skill = "Mechanics", xp = 3,
    },
}

R.SERVICE_ORDER = { "drainFuel", "clearWax", "bleed", "coolantHose", "airLines", "hub", "fuelWater", "engineOil", "fuelFilter", "engineAir", "ignition", "glowPlugs", "coolantTest", "coolant", "belts",
    "timingBelt", "gearboxFluid", "turbo", "gearbox", "airDrain", "hubOil", "brakeAdjust", "magnets", "linings", "bearings", "chassis", "legs", "dryer",
    "compressor", "roof", "slideSeals", "waste", "freshTank", "airFilters", "houseBatteries", "exhaustFluid", "plugIn", "treatFuel", "fluidHolder", "fitWarmer", "sprayFluid", "cage", "uncage" }

-- share of the interval used up: "soon" from here, "overdue" from here. Overdue work wears parts faster.
R.SOON = 0.9
R.OVERDUE = 1.25
R.OVERDUE_WEAR = 2

-- What a manual teaches is known for good, like a recipe. From this level nobody needs the manual for a big job
R.MANUALS = { airBrakes = "Air Brake Repair", trailers = "Trailer Repair", house = "RV and Coach House Repair",
    diesel = "Diesel Engine Repair", petrol = "Gasoline Engine Repair", swaps = "Engine Swapping" }
R.MANUAL_ITEMS = { airBrakes = "ManualAirBrakes", trailers = "ManualTrailers", house = "ManualHouse", diesel = "ManualDiesel",
    petrol = "ManualPetrol", swaps = "ManualSwaps" }
R.FROM_MEMORY = 8
R.EMPTIES_TANK = { drainFuel = true, swap_fuel = true }

-- From these Mechanics levels a look tells roughly, or exactly, how worn a part is
R.JUDGES_WEAR = { roughly = 3, exactly = 5 }

-- What practice is worth: from this Maintenance level work lasts longer, from the second nothing is spilt
R.CAREFUL = { level = 5, lasts = 1.25, thrifty = 8 }

R.HOSE_LEAK_PSI_A_MINUTE = { 3, 10 }
R.MILES_BETWEEN_SPLIT_HOSES = 60000

-- a neglected bearing fails after a few thousand miles, a cared for one hardly ever
R.MILES_BETWEEN_HOT_HUBS = { cared = 600000, dry = 12000, unserviced = 8000 }
R.HOT_HUB_DRAG = 0.15
R.DRY_CHASSIS_MILES_A_POINT = 500
R.ROOF_SOAKS_HOURS = 12
R.WORN_COMPRESSOR_LOSES = 2 / 3

-- A coach's rooms. The filters' share is the Department of Energy's 5 to 15 %; what dirty terminals cost is our estimate
R.WASTE_TANK = 400
R.DIRTY_FILTERS_DRAW = 0.15
R.DIRTY_TERMINALS_LOSE = 0.3
R.BLEACH_STANDS_HOURS = 4
R.CAR_FORGETS_HOURS = 240

R.FOUND_MILES = {
    semi = { 200000, 800000 }, truck = { 20000, 120000 }, bus = { 60000, 180000 }, coach = { 100000, 500000 },
    armytruck = { 10000, 60000 }, semitrailer = { 80000, 400000 }, camper = { 5000, 40000 },
    bigtrailer = { 2000, 30000 }, motorhome = { 20000, 90000 },
    car = { 20000, 180000 }, pickup = { 20000, 180000 }, dieselpickup = { 40000, 220000 }, van = { 30000, 200000 }, dieselvan = { 60000, 260000 },
}
R.FOUND_MILES_A_DAY = {
    semi = 300, truck = 60, bus = 50, coach = 60, armytruck = 10, semitrailer = 200, camper = 10, bigtrailer = 10, motorhome = 20,
    car = 35, pickup = 40, dieselpickup = 40, van = 60, dieselvan = 60,
}
R.FOUND_WITH_A_LOG = 0.6
R.LOG_LINES = 60
R.FOUND_WITH_A_LEAK = 0.15
R.FOUND_WITH_A_HOT_HUB = 0.1
R.FOUND_LATE_UP_TO = 1.4

function R.addService(id, before, service)
    R.SERVICES[id] = service
    for i, other in ipairs(R.SERVICE_ORDER) do
        if other == before then return table.insert(R.SERVICE_ORDER, i, id) end
    end
end

-- Diesel vans have the engines of the diesel pickups
for _, service in pairs(R.SERVICES) do
    service.on.dieselvan = service.on.dieselpickup
    if service.fill then service.fill.dieselvan = service.fill.dieselpickup end
end
