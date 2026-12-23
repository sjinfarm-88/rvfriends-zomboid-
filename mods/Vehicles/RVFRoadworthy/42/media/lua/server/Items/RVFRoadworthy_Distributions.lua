require "Items/ProceduralDistributions"
require "Vehicles/VehicleDistributions"

local LOOT = {
    MechanicShelfTools = { GreaseGun = 8, CaulkingGun = 1 },
    MechanicShelfMisc = { GreaseTube = 10, GearOil = 8, DryerCartridge = 2, BearingSet = 3, CompressorKit = 1 },
    MechanicShelfBrakes = { DryerCartridge = 4, BearingSet = 8, GreaseTube = 4 },
    MechanicShelfSuspension = { GreaseTube = 8, BearingSet = 4 },
    MechanicSpecial = { GreaseGun = 4, DryerCartridge = 3, BearingSet = 4, CompressorKit = 2 },
    ToolCabinetMechanics = { GreaseGun = 6, GreaseTube = 6 },
    CrateMechanics = { GreaseGun = 2, GreaseTube = 8, GearOil = 8, DryerCartridge = 3, BearingSet = 5, CompressorKit = 2 },
    StoreShelfMechanics = { GreaseGun = 3, GreaseTube = 8, GearOil = 8, BearingSet = 2 },
    CarSupplyTools = { GreaseGun = 6, GreaseTube = 10, GearOil = 8 },
    GasStorageMechanics = { GreaseTube = 6, GearOil = 6, GreaseGun = 2 },
    GarageMechanics = { GreaseGun = 3, GreaseTube = 5, GearOil = 4 },
    ArmyHangarMechanics = { GreaseGun = 6, GreaseTube = 10, GearOil = 10, DryerCartridge = 4, BearingSet = 6, CompressorKit = 3 },
    FireStorageMechanics = { GreaseGun = 4, GreaseTube = 6, DryerCartridge = 5, CompressorKit = 3 },
    ToolStoreMisc = { RoofSealant = 6, CaulkingGun = 5 },
    ToolStorePaint = { RoofSealant = 8, CaulkingGun = 6 },
    CampingStoreGear = { RoofSealant = 3 },
    GarageTools = { CaulkingGun = 3, RoofSealant = 2, GreaseGun = 1 },
    BarnTools = { GreaseGun = 6, GreaseTube = 8 },
}

local BOOKS = {
    BookstoreAutomotive = 6, CarSupplyLiterature = 10, CarSupplyMagazines = 5, MechanicShelfBooks = 12, MechanicSpecial = 3, CrateMechanics = 2,
    StoreShelfMechanics = 3, GasStorageMechanics = 3, GarageMechanics = 2, ToolStoreBooks = 3, CarDealerDesk = 1, LibraryBooks = 0.5,
    ArmyHangarMechanics = 3, FireStorageMechanics = 3,
}

local TRUCKS = {
    MechanicGloveBox = { ManualAirBrakes = 6, ManualTrailers = 4 },
    TrunkHeavy = { ManualAirBrakes = 1, ManualTrailers = 1 },
    MechanicTruckBed = { GreaseGun = 6, GreaseTube = 8, GearOil = 6, BearingSet = 3, DryerCartridge = 2, CompressorKit = 1 },
}

local function add(list, name, items)
    if not (list and list.items) then return print("[RVFRoadworthy] loot list not found: " .. name) end
    for item, weight in pairs(items) do
        table.insert(list.items, "RVFRoadworthy." .. item)
        table.insert(list.items, weight)
    end
end

for name, weight in pairs(BOOKS) do
    add(ProceduralDistributions.list[name], name, { ManualAirBrakes = weight, ManualTrailers = weight, ManualHouse = weight * 0.6 })
end
for _, name in ipairs({ "CampingStoreBooks", "BookstoreOutdoors", "LibraryOutdoors" }) do
    add(ProceduralDistributions.list[name], name, { ManualHouse = 3, ManualTrailers = 1 })
end
for name, items in pairs(LOOT) do add(ProceduralDistributions.list[name], name, items) end
for name, items in pairs(TRUCKS) do add(VehicleDistributions[name], name, items) end
