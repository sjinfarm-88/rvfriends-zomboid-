require "Items/ProceduralDistributions"
require "Vehicles/VehicleDistributions"
require "RVFRoadworthy/Kinds"

local LOOT = {
    MechanicShelfTools = { GreaseGun = 8, CaulkingGun = 1 },
    MechanicShelfMisc = { GreaseTube = 10, GearOil = 8, DryerCartridge = 2, BearingSet = 3, CompressorKit = 1,
        DieselOil = 4, OilFilter = 5, FuelFilter = 5, AirFilter = 2, CoolantConditioner = 3, Coolant = 8, BeltSet = 4,
        CarOil = 8, CarOilFilter = 8, CarFuelFilter = 6, CarAirFilter = 5, SparkPlugs = 7, IgnitionKit = 4, TimingBelt = 2, GearboxFluid = 6, GearboxFilter = 3 },
    MechanicShelfBrakes = { DryerCartridge = 4, BearingSet = 8, GreaseTube = 4 },
    MechanicShelfSuspension = { GreaseTube = 8, BearingSet = 4 },
    MechanicSpecial = { GreaseGun = 4, DryerCartridge = 3, BearingSet = 4, CompressorKit = 2,
        AirFilter = 3, BeltSet = 3, TurboKit = 1,
        SparkPlugs = 4, IgnitionKit = 4, TimingBelt = 3, GearboxFilter = 3, GearboxKit = 1.5 },
    ToolCabinetMechanics = { GreaseGun = 6, GreaseTube = 6 },
    CrateMechanics = { GreaseGun = 2, GreaseTube = 8, GearOil = 8, DryerCartridge = 3, BearingSet = 5, CompressorKit = 2,
        DieselOil = 6, OilFilter = 5, FuelFilter = 5, AirFilter = 4, CoolantConditioner = 4, Coolant = 6, BeltSet = 4, TurboKit = 1,
        CarOil = 8, CarOilFilter = 7, CarFuelFilter = 5, CarAirFilter = 5, SparkPlugs = 6, IgnitionKit = 4, TimingBelt = 2, GearboxFluid = 6, GearboxFilter = 3, GearboxKit = 1 },
    StoreShelfMechanics = { GreaseGun = 3, GreaseTube = 8, GearOil = 8, BearingSet = 2,
        DieselOil = 3, OilFilter = 4, FuelFilter = 4, CoolantConditioner = 3, Coolant = 8, BeltSet = 2,
        CarOil = 10, CarOilFilter = 8, CarFuelFilter = 6, CarAirFilter = 6, SparkPlugs = 8, IgnitionKit = 4, TimingBelt = 1, GearboxFluid = 8, GearboxFilter = 2 },
    CarSupplyTools = { GreaseGun = 6, GreaseTube = 10, GearOil = 8,
        DieselOil = 4, OilFilter = 4, FuelFilter = 4, CoolantConditioner = 4, Coolant = 10, BeltSet = 3,
        CarOil = 12, CarOilFilter = 10, CarFuelFilter = 7, CarAirFilter = 7, SparkPlugs = 9, IgnitionKit = 5, TimingBelt = 2, GearboxFluid = 9, GearboxFilter = 3, GearboxKit = 0.5 },
    GasStorageMechanics = { GreaseTube = 6, GearOil = 6, GreaseGun = 2,
        DieselOil = 8, OilFilter = 5, FuelFilter = 6, CoolantConditioner = 5, Coolant = 8,
        CarOil = 14, CarOilFilter = 8, CarFuelFilter = 5, CarAirFilter = 4, SparkPlugs = 5, GearboxFluid = 9 },
    GarageMechanics = { GreaseGun = 3, GreaseTube = 5, GearOil = 4,
        Coolant = 5,
        CarOil = 8, CarOilFilter = 4, SparkPlugs = 3, CarAirFilter = 2, GearboxFluid = 3 },
    ArmyHangarMechanics = { GreaseGun = 6, GreaseTube = 10, GearOil = 10, DryerCartridge = 4, BearingSet = 6, CompressorKit = 3,
        DieselOil = 10, OilFilter = 8, FuelFilter = 8, AirFilter = 6, CoolantConditioner = 6, Coolant = 8, BeltSet = 5, TurboKit = 2 },
    FireStorageMechanics = { GreaseGun = 4, GreaseTube = 6, DryerCartridge = 5, CompressorKit = 3,
        DieselOil = 8, OilFilter = 6, FuelFilter = 6, AirFilter = 4, CoolantConditioner = 4, Coolant = 6, BeltSet = 4, TurboKit = 1 },
    ToolStoreMisc = { RoofSealant = 6, CaulkingGun = 5 },
    ToolStorePaint = { RoofSealant = 8, CaulkingGun = 6 },
    CampingStoreGear = { RoofSealant = 3 },
    GarageTools = { CaulkingGun = 3, RoofSealant = 2, GreaseGun = 1 },
    BarnTools = { GreaseGun = 6, GreaseTube = 8,
        DieselOil = 4, FuelFilter = 2, Coolant = 3,
        CarOil = 4, SparkPlugs = 2 },
}

local BOOKS = {
    BookstoreAutomotive = 6, CarSupplyLiterature = 10, CarSupplyMagazines = 5, MechanicShelfBooks = 12, MechanicSpecial = 3, CrateMechanics = 2,
    StoreShelfMechanics = 3, GasStorageMechanics = 3, GarageMechanics = 2, ToolStoreBooks = 3, CarDealerDesk = 1, LibraryBooks = 0.5,
    ArmyHangarMechanics = 3, FireStorageMechanics = 3,
}

local TRUCKS = {
    MechanicGloveBox = { ManualAirBrakes = 6, ManualTrailers = 4, ManualDiesel = 6, ManualPetrol = 6 },
    TrunkHeavy = { ManualAirBrakes = 1, ManualTrailers = 1, ManualDiesel = 1, ManualPetrol = 1, Coolant = 1, CarOil = 1 },
    MechanicTruckBed = { GreaseGun = 6, GreaseTube = 8, GearOil = 6, BearingSet = 3, DryerCartridge = 2, CompressorKit = 1,
        DieselOil = 5, OilFilter = 4, FuelFilter = 4, AirFilter = 2, CoolantConditioner = 3, Coolant = 5, BeltSet = 3, TurboKit = 0.5,
        CarOil = 6, CarOilFilter = 4, SparkPlugs = 4, IgnitionKit = 2, GearboxFluid = 3 },
}

local FOR_ENGINES = { DieselOil = true, OilFilter = true, FuelFilter = true, AirFilter = true, CoolantConditioner = true, Coolant = true,
    BeltSet = true, TurboKit = true, ManualDiesel = true, CarOil = true, CarOilFilter = true, CarFuelFilter = true, CarAirFilter = true,
    SparkPlugs = true, IgnitionKit = true, TimingBelt = true, GearboxFluid = true, GearboxFilter = true, GearboxKit = true, ManualPetrol = true }

local function add(list, name, items)
    if not (list and list.items) then return print("[RVFRoadworthy] loot list not found: " .. name) end
    for item, weight in pairs(items) do
        if RVFRoadworthy.enginesOurs() or not FOR_ENGINES[item] then
            table.insert(list.items, "RVFRoadworthy." .. item)
            table.insert(list.items, weight)
        end
    end
end

for name, weight in pairs(BOOKS) do
    add(ProceduralDistributions.list[name], name, { ManualAirBrakes = weight, ManualTrailers = weight, ManualDiesel = weight, ManualPetrol = weight, ManualHouse = weight * 0.6 })
end
for _, name in ipairs({ "CampingStoreBooks", "BookstoreOutdoors", "LibraryOutdoors" }) do
    add(ProceduralDistributions.list[name], name, { ManualHouse = 3, ManualTrailers = 1 })
end
for name, items in pairs(LOOT) do add(ProceduralDistributions.list[name], name, items) end
for name, items in pairs(TRUCKS) do add(VehicleDistributions[name], name, items) end
