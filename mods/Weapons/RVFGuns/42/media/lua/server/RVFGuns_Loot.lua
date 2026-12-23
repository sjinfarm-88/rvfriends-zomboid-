require("Items/ProceduralDistributions")

local KIT, OIL, SPRINGS = "RVFGuns.CleaningKit", "RVFGuns.GunOil", "RVFGuns.SpringKit"

local armoury = { [KIT] = 10, [OIL] = 10, [SPRINGS] = 4 }
local hunting = { [KIT] = 8, [OIL] = 10 }

local careItems = {
    GunStoreAccessories = { [KIT] = 20, [OIL] = 20, [SPRINGS] = 4 },
    ArmyStorageGuns = armoury,
    PoliceStorageGuns = armoury,
    SWATStorageGuns = armoury,
    PrisonStorageGuns = armoury,
    RangerStorageGuns = armoury,
    GarageFirearms = hunting,
    Hunter = hunting,
    HuntingLockers = hunting,
    PawnShopGunsSpecial = { [KIT] = 4, [OIL] = 4 },
    FirearmWeapons_Mid = { [KIT] = 4, [OIL] = 6 },
    FirearmWeapons_Late = { [KIT] = 4, [OIL] = 6 },
}

for list, weights in pairs(careItems) do
    local target = ProceduralDistributions.list[list]
    if target then
        for item, weight in pairs(weights) do
            table.insert(target.items, item)
            table.insert(target.items, weight)
        end
    end
end
