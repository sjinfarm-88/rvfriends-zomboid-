require "Items/ProceduralDistributions"
require "Vehicles/VehicleDistributions"
require "RVFRoadworthy/Kinds"

local LOOT = {
    MechanicShelfTools = { Multimeter = 5, CodeReader = 0.7, GreaseGun = 8, CaulkingGun = 1 },
    MechanicShelfMisc = { GreaseTube = 10, GearOil = 8, DryerCartridge = 2, BearingSet = 3, CompressorKit = 1,
        WinterAdditive = 4, StartingFluid = 4, GlowPlugs = 1.5, EngineWarmer = 1,
        DieselOil = 4, OilFilter = 5, FuelFilter = 5, AirFilter = 2, CoolantConditioner = 3, Coolant = 8, BeltSet = 4,
        CarOil = 8, CarOilFilter = 8, CarFuelFilter = 6, CarAirFilter = 5, SparkPlugs = 7, IgnitionKit = 4, TimingBelt = 2, GearboxFluid = 6, GearboxFilter = 3,
        Alternator = 2, Starter = 2, WaterPump = 2, FuelPump = 2, Radiator = 0.7, BrushKit = 2 },
    MechanicShelfBrakes = { BrakePads = 12, DryerCartridge = 4, BearingSet = 8, GreaseTube = 4 },
    MechanicShelfSuspension = { GreaseTube = 8, BearingSet = 4 },
    MechanicSpecial = { FloorJack = 3, AirCompressor = 2, ImpactWrench = 3, Creeper = 3, WorkLight = 4, OilDrain = 3, Multimeter = 3, BrakePads = 4, EngineHoist = 3, EngineKit = 2, CodeReader = 2, GreaseGun = 4, DryerCartridge = 3, BearingSet = 4, CompressorKit = 2,
        GlowPlugs = 2, EngineWarmer = 2,
        AirFilter = 3, BeltSet = 3, TurboKit = 1,
        SparkPlugs = 4, IgnitionKit = 4, TimingBelt = 3, GearboxFilter = 3, GearboxKit = 1.5,
        Alternator = 3, Starter = 3, WaterPump = 3, FuelPump = 3, Radiator = 2, BrushKit = 3 },
    ToolCabinetMechanics = { ImpactWrench = 4, WorkLight = 3, Multimeter = 4, EngineKit = 1, CodeReader = 1.5, GreaseGun = 6, GreaseTube = 6 },
    CrateMechanics = { FloorJack = 3, AirCompressor = 2, ImpactWrench = 3, Creeper = 3, WorkLight = 4, OilDrain = 3, BrakePads = 4, EngineHoist = 1.5, EngineKit = 1.5, CodeReader = 0.7, GreaseGun = 2, GreaseTube = 8, GearOil = 8, DryerCartridge = 3, BearingSet = 5, CompressorKit = 2,
        WinterAdditive = 5, StartingFluid = 4, ExhaustFluid = 3, GlowPlugs = 1.5, EngineWarmer = 1.5,
        DieselCan = 2, DieselOil = 6, OilFilter = 5, FuelFilter = 5, AirFilter = 4, CoolantConditioner = 4, Coolant = 6, BeltSet = 4, TurboKit = 1,
        CarOil = 8, CarOilFilter = 7, CarFuelFilter = 5, CarAirFilter = 5, SparkPlugs = 6, IgnitionKit = 4, TimingBelt = 2, GearboxFluid = 6, GearboxFilter = 3, GearboxKit = 1,
        Alternator = 2, Starter = 2, WaterPump = 2, FuelPump = 2, Radiator = 1.5, BrushKit = 2 },
    StoreShelfMechanics = { BrakePads = 3, EngineKit = 0.7, GreaseGun = 3, GreaseTube = 8, GearOil = 8, BearingSet = 2,
        WinterAdditive = 5, StartingFluid = 6, ExhaustFluid = 2, GlowPlugs = 1, EngineWarmer = 1,
        DieselOil = 3, OilFilter = 4, FuelFilter = 4, CoolantConditioner = 3, Coolant = 8, BeltSet = 2,
        CarOil = 10, CarOilFilter = 8, CarFuelFilter = 6, CarAirFilter = 6, SparkPlugs = 8, IgnitionKit = 4, TimingBelt = 1, GearboxFluid = 8, GearboxFilter = 2,
        Alternator = 1.5, Starter = 1.5, WaterPump = 2, FuelPump = 2, BrushKit = 2 },
    CarSupplyTools = { FloorJack = 2, AirCompressor = 1, ImpactWrench = 3, Creeper = 3, WorkLight = 3, OilDrain = 2, Multimeter = 4, BrakePads = 5, EngineHoist = 0.7, EngineKit = 1, GreaseGun = 6, GreaseTube = 10, GearOil = 8,
        WinterAdditive = 7, StartingFluid = 8, ExhaustFluid = 4, GlowPlugs = 2, EngineWarmer = 2,
        DieselOil = 4, OilFilter = 4, FuelFilter = 4, CoolantConditioner = 4, Coolant = 10, BeltSet = 3,
        CarOil = 12, CarOilFilter = 10, CarFuelFilter = 7, CarAirFilter = 7, SparkPlugs = 9, IgnitionKit = 5, TimingBelt = 2, GearboxFluid = 9, GearboxFilter = 3, GearboxKit = 0.5,
        Alternator = 3, Starter = 3, WaterPump = 3, FuelPump = 3, Radiator = 1, BrushKit = 3 },
    GasStorageMechanics = { GreaseTube = 6, GearOil = 6, GreaseGun = 2,
        WinterAdditive = 10, StartingFluid = 6, ExhaustFluid = 5,
        DieselCan = 5, DieselOil = 8, OilFilter = 5, FuelFilter = 6, CoolantConditioner = 5, Coolant = 8,
        CarOil = 14, CarOilFilter = 8, CarFuelFilter = 5, CarAirFilter = 4, SparkPlugs = 5, GearboxFluid = 9 },
    GarageMechanics = { FloorJack = 2, AirCompressor = 1, ImpactWrench = 1, Creeper = 2, WorkLight = 2, OilDrain = 1, BrakePads = 1.5, EngineHoist = 2, GreaseGun = 3, GreaseTube = 5, GearOil = 4,
        Coolant = 5,
        CarOil = 8, CarOilFilter = 4, SparkPlugs = 3, CarAirFilter = 2, GearboxFluid = 3,
        Alternator = 0.7, Starter = 0.7, WaterPump = 0.5, FuelPump = 0.5, Radiator = 0.4 },
    ArmyHangarMechanics = { FloorJack = 3, AirCompressor = 2, ImpactWrench = 3, Creeper = 3, WorkLight = 4, OilDrain = 3, EngineHoist = 3, EngineKit = 2, GreaseGun = 6, GreaseTube = 10, GearOil = 10, DryerCartridge = 4, BearingSet = 6, CompressorKit = 3,
        WinterAdditive = 8, StartingFluid = 8, EngineWarmer = 2,
        DieselCan = 5, DieselOil = 10, OilFilter = 8, FuelFilter = 8, AirFilter = 6, CoolantConditioner = 6, Coolant = 8, BeltSet = 5, TurboKit = 2,
        Alternator = 4, Starter = 4, WaterPump = 3, Radiator = 2, BrushKit = 3 },
    FireStorageMechanics = { FloorJack = 2, AirCompressor = 2, ImpactWrench = 2, WorkLight = 4, EngineHoist = 1.5, GreaseGun = 4, GreaseTube = 6, DryerCartridge = 5, CompressorKit = 3,
        WinterAdditive = 5, StartingFluid = 6, EngineWarmer = 2,
        DieselCan = 4, DieselOil = 8, OilFilter = 6, FuelFilter = 6, AirFilter = 4, CoolantConditioner = 4, Coolant = 6, BeltSet = 4, TurboKit = 1 },
    ToolStoreMisc = { RoofSealant = 6, CaulkingGun = 5 },
    ToolStorePaint = { RoofSealant = 8, CaulkingGun = 6 },
    ElectronicStoreMisc = { Multimeter = 4 },
    CampingStoreGear = { RoofSealant = 3 },
    GarageTools = { Multimeter = 2, CaulkingGun = 3, RoofSealant = 2, GreaseGun = 1 },
    BarnTools = { EngineHoist = 1, GreaseGun = 6, GreaseTube = 8,
        WinterAdditive = 4, StartingFluid = 4, EngineWarmer = 0.5,
        DieselCan = 4, DieselOil = 4, FuelFilter = 2, Coolant = 3,
        CarOil = 4, SparkPlugs = 2 },
}

local BOOKS = {
    BookstoreAutomotive = 6, CarSupplyLiterature = 10, CarSupplyMagazines = 5, MechanicShelfBooks = 12, MechanicSpecial = 3, CrateMechanics = 2,
    StoreShelfMechanics = 3, GasStorageMechanics = 3, GarageMechanics = 2, ToolStoreBooks = 3, CarDealerDesk = 1, LibraryBooks = 0.5,
    ArmyHangarMechanics = 3, FireStorageMechanics = 3,
}

local TRUCKS = {
    MechanicGloveBox = { CodeReader = 2, ManualAirBrakes = 6, ManualTrailers = 4, ManualDiesel = 6, ManualPetrol = 6, ManualSwaps = 3, ManualShop = 2 },
    TrunkHeavy = { ManualAirBrakes = 1, ManualTrailers = 1, ManualDiesel = 1, ManualPetrol = 1, DieselCan = 3, Coolant = 1, CarOil = 1 },
    MechanicTruckBed = { BrakePads = 2, EngineHoist = 1.5, GreaseGun = 6, GreaseTube = 8, GearOil = 6, BearingSet = 3, DryerCartridge = 2, CompressorKit = 1,
        WinterAdditive = 5, StartingFluid = 4, ExhaustFluid = 3,
        DieselCan = 5, DieselOil = 5, OilFilter = 4, FuelFilter = 4, AirFilter = 2, CoolantConditioner = 3, Coolant = 5, BeltSet = 3, TurboKit = 0.5,
        CarOil = 6, CarOilFilter = 4, SparkPlugs = 4, IgnitionKit = 2, GearboxFluid = 3,
        Alternator = 1, Starter = 1, WaterPump = 1, FuelPump = 0.7, BrushKit = 1 },
}

local FOR_ENGINES = { CodeReader = true, ExhaustFluid = true, WinterAdditive = true, StartingFluid = true, EngineWarmer = true, GlowPlugs = true, DieselCan = true, DieselOil = true, OilFilter = true, FuelFilter = true, AirFilter = true, CoolantConditioner = true, Coolant = true,
    BeltSet = true, TurboKit = true, ManualDiesel = true, CarOil = true, CarOilFilter = true, CarFuelFilter = true, CarAirFilter = true,
    SparkPlugs = true, IgnitionKit = true, TimingBelt = true, GearboxFluid = true, GearboxFilter = true, GearboxKit = true, ManualPetrol = true,
    ManualSwaps = true, ManualShop = true, EngineHoist = true, EngineKit = true,
    Alternator = true, Starter = true, WaterPump = true, FuelPump = true, Radiator = true, BrushKit = true, Multimeter = true, FloorJack = true, AirCompressor = true, ImpactWrench = true, Creeper = true, WorkLight = true, OilDrain = true, BrakePads = true }

local function add(list, name, items)
    if not (list and list.items) then return print("[RVFRoadworthy] loot list not found: " .. name) end
    for item, weight in pairs(items) do
        if RVFRW.enginesOurs() or not FOR_ENGINES[item] then
            table.insert(list.items, "RVFRoadworthy." .. item)
            table.insert(list.items, weight)
        end
    end
end

for name, weight in pairs(BOOKS) do
    add(ProceduralDistributions.list[name], name, { ManualAirBrakes = weight, ManualTrailers = weight, ManualDiesel = weight, ManualPetrol = weight, ManualSwaps = weight * 0.6, ManualShop = weight * 0.6, ManualHouse = weight * 0.6 })
end
for _, name in ipairs({ "CampingStoreBooks", "BookstoreOutdoors", "LibraryOutdoors" }) do
    add(ProceduralDistributions.list[name], name, { ManualHouse = 3, ManualTrailers = 1 })
end
for name, items in pairs(LOOT) do add(ProceduralDistributions.list[name], name, items) end
for name, items in pairs(TRUCKS) do add(VehicleDistributions[name], name, items) end
