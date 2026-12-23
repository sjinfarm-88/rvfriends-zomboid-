RVFRoadPhysics = RVFRoadPhysics or {}

-- The real cars the base game's look like: kg, metres, rpm, lb-ft. HOW-IT-WORKS.md says what is measured and what estimated.
-- `tested` is the road test each kind was checked against: 0 to 60 mph in s, quarter mile in s and mph.
local AUTO_GM = { ratios = { 3.06, 1.63, 1.00, 0.70 }, reverse = 2.29 }
local AUTO_FORD = { ratios = { 2.40, 1.47, 1.00, 0.67 }, reverse = 2.00 }
local AUTO_LIGHT = { ratios = { 2.74, 1.57, 1.00 }, reverse = 2.07 }
local AUTO_FRONT_GM = { ratios = { 2.92, 1.57, 1.00, 0.70 }, reverse = 2.39 }
local AUTO_FRONT_FORD = { ratios = { 2.77, 1.54, 1.00, 0.69 }, reverse = 2.26 }
local AUTO_CHRYSLER = { ratios = { 2.74, 1.54, 1.00, 0.69 }, reverse = 2.21 }
local AUTO_HEAVY = { ratios = { 2.48, 1.48, 1.00 }, reverse = 2.08 }

RVFRoadPhysics.kinds = {
    sedan = {
        like = "1991 Chevrolet Caprice 5.0", tested = { 10.3, 17.4, 79 },
        kg = 1770, front = 0.56, height = 0.56, wheelbase = 2.944, drives = "rear", drag = 0.80, tire = 0.335,
        torque = { 800, 190, 1500, 235, 2400, 255, 3300, 238, 4200, 213, 4900, 165 }, best = 4200, idle = 600, redline = 4900,
        gearbox = AUTO_GM, axle = 3.08, automatic = true,
    },
    police = {
        like = "1987 Chevrolet Caprice 5.7 police", tested = { 10.3, 17.9, 78 },
        kg = 1791, front = 0.56, height = 0.56, wheelbase = 2.946, drives = "rear", drag = 0.95, tire = 0.335,
        torque = { 800, 205, 1500, 255, 2400, 275, 3300, 250, 4000, 222, 4700, 165 }, best = 4000, idle = 600, redline = 4700,
        gearbox = AUTO_GM, axle = 3.08, automatic = true,
    },
    wagon = {
        like = "1991 Chevrolet Caprice wagon 5.0", tested = { 10.5, 17.7, 77 },
        kg = 1905, front = 0.52, height = 0.59, wheelbase = 2.944, drives = "rear", drag = 0.85, tire = 0.345,
        torque = { 800, 190, 1500, 235, 2400, 255, 3300, 238, 4200, 213, 4900, 165 }, best = 4200, idle = 600, redline = 4900,
        gearbox = AUTO_GM, axle = 3.23, automatic = true,
    },
    luxury = {
        like = "1990 Lincoln Town Car 5.0", tested = { 11.0, 18.0, 76 },
        kg = 1828, front = 0.56, height = 0.56, wheelbase = 2.982, drives = "rear", drag = 0.88, tire = 0.345,
        torque = { 800, 215, 1500, 258, 2000, 270, 2800, 258, 3200, 246, 4000, 195, 4600, 145 }, best = 3700, idle = 600, redline = 4600,
        gearbox = AUTO_FORD, axle = 3.08, automatic = true,
    },
    family = {
        like = "1986 Ford Taurus 3.0", tested = { 9.8, 17.4, 79 },
        kg = 1452, front = 0.64, height = 0.55, wheelbase = 2.692, drives = "front", drag = 0.68, tire = 0.318,
        torque = { 800, 110, 1500, 138, 3000, 160, 4000, 158, 4800, 153, 5500, 125 }, best = 4800, idle = 700, redline = 5500,
        gearbox = AUTO_FRONT_FORD, axle = 3.37, automatic = true,
    },
    familyV6 = {
        like = "1990 Chevrolet Lumina 3.1", tested = { 9.8, 17.9, 80 },
        kg = 1479, front = 0.64, height = 0.55, wheelbase = 2.731, drives = "front", drag = 0.70, tire = 0.318,
        torque = { 800, 130, 1500, 158, 2500, 176, 3600, 185, 4500, 163, 5200, 128 }, best = 4500, idle = 700, redline = 5200,
        gearbox = AUTO_FRONT_GM, axle = 2.84, automatic = true,
    },
    small = {
        like = "1977 Chevrolet Chevette 1.6", tested = { 15.0, 19.8, 66 },
        kg = 953, front = 0.53, height = 0.53, wheelbase = 2.395, drives = "rear", drag = 0.75, tire = 0.287,
        torque = { 800, 55, 1500, 68, 2400, 76, 3600, 75, 4800, 66, 5300, 57, 6000, 38 }, best = 5000, idle = 800, redline = 6000,
        gearbox = { ratios = { 3.75, 2.16, 1.38, 1.00 }, reverse = 3.82 }, axle = 3.70, automatic = false,
    },
    hatchback = {
        like = "1987 Plymouth Horizon 2.2", tested = { 10.0, 17.5 },
        kg = 1030, front = 0.62, height = 0.54, wheelbase = 2.517, drives = "front", drag = 0.76, tire = 0.290,
        torque = { 800, 82, 1500, 105, 2400, 117, 3200, 119, 4200, 112, 5200, 97, 5800, 78 }, best = 5200, idle = 800, redline = 5800,
        gearbox = { ratios = { 3.29, 2.08, 1.45, 1.04, 0.72 }, reverse = 3.14 }, axle = 2.78, automatic = false,
    },
    sports = {
        like = "1986 Chevrolet Corvette 5.7", tested = { 6.0 },
        kg = 1500, front = 0.51, height = 0.46, wheelbase = 2.443, drives = "rear", drag = 0.62, tire = 0.328, grip = 1.16,
        torque = { 800, 260, 1500, 310, 2400, 335, 3200, 340, 4000, 322, 4600, 270, 5200, 200 }, best = 4500, idle = 650, redline = 5200,
        gearbox = AUTO_GM, axle = 3.07, automatic = true, antilock = true,
    },
    jeep = {
        like = "1997 Jeep Wrangler 4.0", tested = { 9.1, 16.9, 80 },
        kg = 1447, front = 0.52, height = 0.66, wheelbase = 2.372, drives = "part4", drag = 1.35, tire = 0.355,
        torque = { 800, 170, 1500, 192, 2400, 210, 3200, 217, 4000, 220, 4750, 199, 5200, 165 }, best = 4750, idle = 700, redline = 5200,
        gearbox = { ratios = { 3.83, 2.33, 1.44, 1.00, 0.79 }, reverse = 4.22 }, axle = 3.07, automatic = false,
    },
    suv = {
        like = "1991 Ford Explorer 4.0 4x4", tested = { 11.0, 18.0, 75 },
        kg = 1860, front = 0.54, height = 0.69, wheelbase = 2.842, drives = "part4", drag = 1.15, tire = 0.348,
        torque = { 800, 172, 1500, 204, 2400, 220, 3300, 214, 4200, 194, 5000, 158 }, best = 4200, idle = 750, redline = 5000,
        gearbox = { ratios = { 2.47, 1.47, 1.00, 0.75 }, reverse = 2.11 }, axle = 3.55, automatic = true,
    },
    pickup = {
        like = "1989 Chevrolet C1500 4.3 V6", tested = { 10.1, 18.1, 75 },
        kg = 1724, front = 0.58, height = 0.65, wheelbase = 2.985, drives = "rear", drag = 1.15, tire = 0.360,
        torque = { 800, 185, 1500, 220, 2400, 235, 3200, 228, 4000, 210, 4800, 165 }, best = 4000, idle = 600, redline = 4800,
        gearbox = AUTO_GM, axle = 3.42, automatic = true,
    },
    bigPickup = {
        like = "1994 Dodge Ram 1500 5.9", tested = { 9.3, 17.1 },
        kg = 2087, front = 0.58, height = 0.69, wheelbase = 3.015, drives = "rear", drag = 1.35, tire = 0.375,
        torque = { 800, 255, 1500, 298, 2400, 322, 3200, 330, 4000, 302, 4800, 230 }, best = 4000, idle = 650, redline = 4800,
        gearbox = AUTO_CHRYSLER, axle = 3.55, automatic = true,
    },
    van = {
        like = "1992 Ford E-150 5.0, empty",
        kg = 2121, front = 0.56, height = 0.76, wheelbase = 3.505, drives = "rear", drag = 1.55, tire = 0.362,
        torque = { 800, 205, 1500, 248, 2400, 270, 3000, 266, 3800, 256, 4600, 200 }, best = 3900, idle = 600, redline = 4600,
        gearbox = AUTO_FORD, axle = 3.55, automatic = true,
    },
    bus = {
        like = "1991 Ford Club Wagon 5.8", tested = { 10.7, 17.9 },
        kg = 2400, front = 0.52, height = 0.78, wheelbase = 3.505, drives = "rear", drag = 1.55, tire = 0.362,
        torque = { 800, 240, 1500, 285, 2400, 310, 3000, 300, 3800, 263, 4500, 200 }, best = 3900, idle = 600, redline = 4500,
        gearbox = AUTO_FORD, axle = 3.55, automatic = true,
    },
    ambulance = {
        like = "Ford E-350 ambulance 7.3 diesel",
        kg = 3900, front = 0.42, height = 0.98, wheelbase = 3.505, drives = "rear", drag = 2.60, tire = 0.375, grip = 0.94,
        torque = { 700, 270, 1400, 338, 2200, 335, 3000, 324, 3300, 200 }, best = 3000, idle = 675, redline = 3300,
        gearbox = AUTO_FORD, axle = 4.10, automatic = true, brakes = 0.85,
    },
    stepVan = {
        like = "Chevrolet P30 Step-Van 5.7, weight estimated",
        kg = 3300, front = 0.45, height = 1.05, wheelbase = 3.378, drives = "rear", drag = 3.00, tire = 0.385, grip = 0.90,
        torque = { 800, 235, 1500, 280, 2400, 300, 3200, 283, 4000, 256, 4600, 195 }, best = 4000, idle = 600, redline = 4600,
        gearbox = AUTO_HEAVY, axle = 4.10, automatic = true, brakes = 0.80,
    },
}

-- Every car of the base game by its script name; burnt wrecks are left out.
local NAMES = {
    sedan = "CarNormal CarNormalSmashedFront CarNormalSmashedLeft CarNormalSmashedRear CarNormalSmashedRight CarTaxi CarTaxi2",
    police = [[
        CarLightsBulletinSheriff CarLightsKST CarLightsLouisvilleCounty CarLightsMuldraughPolice CarLightsPolice
        CarLightsRanger CarLightsSmashedFront CarLightsSmashedLeft CarLightsSmashedRear CarLightsSmashedRight
    ]],
    wagon = [[
        CarStationWagon CarStationWagon2 CarStationWagonSmashedFront CarStationWagonSmashedLeft CarStationWagonSmashedRear
        CarStationWagonSmashedRight
    ]],
    luxury = "CarLuxury CarLuxurySmashedFront CarLuxurySmashedLeft CarLuxurySmashedRear CarLuxurySmashedRight",
    family = [[
        ModernCar ModernCarLightsCityLouisvillePD ModernCarLightsMeadeSheriff ModernCarLightsWestPoint ModernCarSmashedFront
        ModernCarSmashedLeft ModernCarSmashedRear ModernCarSmashedRight ModernCar_Martin
    ]],
    familyV6 = "ModernCar02 ModernCar02SmashedFront ModernCar02SmashedLeft ModernCar02SmashedRear ModernCar02SmashedRight",
    small = "CarSmallSmashedFront CarSmallSmashedLeft CarSmallSmashedRear CarSmallSmashedRight SmallCar",
    hatchback = "CarSmall02SmashedFront CarSmall02SmashedLeft CarSmall02SmashedRear CarSmall02SmashedRight SmallCar02",
    sports = "RaceCar12 RaceCar34 RaceCar58 SportsCar SportsCar_ez",
    jeep = "OffRoad OffRoadSmashedFront OffRoadSmashedLeft OffRoadSmashedRear OffRoadSmashedRight",
    suv = "SUV SUVSmashedFront SUVSmashedLeft SUVSmashedRear SUVSmashedRight",
    pickup = [[
        PickUpTruck PickUpTruckJPLandscaping PickUpTruckLightsAirport PickUpTruckLightsAirportSecurity PickUpTruckLightsFire
        PickUpTruckLightsFossoil PickUpTruckLightsRanger PickUpTruckLightsSmashedFront PickUpTruckLightsSmashedLeft
        PickUpTruckLightsSmashedRear PickUpTruckLightsSmashedRight PickUpTruckMccoy PickUpTruckSmashedFront
        PickUpTruckSmashedLeft PickUpTruckSmashedRear PickUpTruckSmashedRight PickUpTruck_Camo
    ]],
    bigPickup = [[
        PickUpVan PickUpVanBrickingIt PickUpVanBuilder PickUpVanCallowayLandscaping PickUpVanHeltonMetalWorking
        PickUpVanKimbleKonstruction PickUpVanLightsCarpenter PickUpVanLightsFire PickUpVanLightsFossoil
        PickUpVanLightsKentuckyLumber PickUpVanLightsLouisvilleCounty PickUpVanLightsPolice PickUpVanLightsRanger
        PickUpVanLightsSmashedFront PickUpVanLightsSmashedLeft PickUpVanLightsSmashedRear PickUpVanLightsSmashedRight
        PickUpVanLightsStatePolice PickUpVanMarchRidgeConstruction PickUpVanMccoy PickUpVanMetalworker PickUpVanSmashedFront
        PickUpVanSmashedLeft PickUpVanSmashedRear PickUpVanSmashedRight PickUpVanWeldingbyCamille PickUpVanYingsWood
        PickUpVan_Camo
    ]],
    van = [[
        Van VanBeckmans VanBrewsterHarbin VanBuilder VanCarpenter VanCoastToCoast VanDeerValley VanFossoil VanGardenGods
        VanGardener VanGreenes VanJohnMcCoy VanJonesFabrication VanKerrHomes VanKnobCreekGas VanKnoxCom VanKorshunovs
        VanLouisvilleLandscaping VanMail VanMccoy VanMechanic VanMeltingPointMetal VanMetalheads VanMetalworker VanMicheles
        VanMobileMechanics VanMooreMechanics VanOldMill VanOvoFarm VanPennSHam VanPlattAuto VanPluggedInElectrics
        VanRiversideFabrication VanRosewoodworking VanSchwabSheetMetal VanSpiffo VanTreyBaines VanUncloggers VanUtility
        VanWPCarpentry Van_Blacksmith Van_BugWipers Van_Charlemange_Beer Van_CraftSupplies Van_Glass Van_HeritageTailors
        Van_KnoxDisti Van_Leather Van_LectroMax Van_Locksmith Van_Masonry Van_MassGenFac Van_Perfick_Potato Van_Transit
        Van_VoltMojo
    ]],
    bus = [[
        VanRadio VanRadio_3N VanSeats VanSeatsAirportShuttle VanSeats_Creature VanSeats_LadyDelighter VanSeats_Mural
        VanSeats_Prison VanSeats_Space VanSeats_Trippy VanSeats_Valkyrie
    ]],
    ambulance = "VanAmbulance",
    stepVan = [[
        StepVan StepVanAirportCatering StepVanMail StepVanMailSmashedFront StepVanMailSmashedLeft StepVanMailSmashedRear
        StepVanMailSmashedRight StepVanSmashedFront StepVanSmashedLeft StepVanSmashedRear StepVanSmashedRight
        StepVan_Blacksmith StepVan_Butchers StepVan_Cereal StepVan_Citr8 StepVan_CompleteRepairShop StepVan_Florist
        StepVan_Genuine_Beer StepVan_Glass StepVan_Heralds StepVan_HuangsLaundry StepVan_Jorgensen StepVan_LouisvilleMotorShop
        StepVan_LouisvilleSWAT StepVan_MarineBites StepVan_Masonry StepVan_Mechanic StepVan_MobileLibrary StepVan_Plonkies
        StepVan_Propane StepVan_RandisPlants StepVan_Scarlet StepVan_SmartKut StepVan_SouthEasternHosp
        StepVan_SouthEasternPaint StepVan_USL StepVan_Zippee
    ]],
}

RVFRoadPhysics.cars = {}
for kind, names in pairs(NAMES) do
    for name in string.gmatch(names, "%S+") do RVFRoadPhysics.cars["Base." .. name] = kind end
end
