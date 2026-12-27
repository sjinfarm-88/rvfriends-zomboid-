require("Items/ProceduralDistributions")

local KIT, OIL, SPRINGS = "RVFGuns.CleaningKit", "RVFGuns.GunOil", "RVFGuns.SpringKit"
local BLUING, M9_MANUAL, M16_MANUAL = "RVFGuns.BluingKit", "RVFGuns.Manual_M9", "RVFGuns.Manual_M16A2"

local armoury = { [KIT] = 10, [OIL] = 10, [SPRINGS] = 4 }
local hunting = { [KIT] = 8, [OIL] = 10 }

local careItems = {
    GunStoreAccessories = { [KIT] = 20, [OIL] = 20, [SPRINGS] = 4, [BLUING] = 4 },
    ArmyStorageGuns = { [KIT] = 10, [OIL] = 10, [SPRINGS] = 4, [BLUING] = 2, [M9_MANUAL] = 4, [M16_MANUAL] = 4 },
    PoliceStorageGuns = armoury,
    SWATStorageGuns = armoury,
    PrisonStorageGuns = armoury,
    RangerStorageGuns = armoury,
    GarageFirearms = hunting,
    Hunter = hunting,
    HuntingLockers = hunting,
    PawnShopGunsSpecial = { [KIT] = 4, [OIL] = 4, [BLUING] = 2, [M9_MANUAL] = 2, [M16_MANUAL] = 2 },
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

Events.OnPostDistributionMerge.Add(require("RVFGuns/LootSwap").swapAll)
