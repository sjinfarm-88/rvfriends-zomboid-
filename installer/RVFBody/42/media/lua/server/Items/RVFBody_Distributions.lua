require "Items/ProceduralDistributions"

local LOOT = {
    MedicalClinicTools = { cyber = 0.3, bio = 0.2 },
    MedicalStorageTools = { cyber = 0.4, bio = 0.3 },
    MorgueTools = { cyber = 0.2, bio = 0.3 },
    LaboratoryLockers = { cyber = 0.6, bio = 0.6 },
    TestingLab = { cyber = 0.6, bio = 0.6 },
    ArmyStorageMedical = { cyber = 0.8, bio = 0.2 },
    ArmyBunkerMedical = { cyber = 1.0, bio = 0.3 },
    ArmyStorageElectronics = { cyber = 0.4, bio = 0 },
}

local function addLoot()
    local amount = SandboxVars and SandboxVars.RVFBody and SandboxVars.RVFBody.LootAmount or 1
    if amount <= 0 then return end
    for listName, w in pairs(LOOT) do
        local list = ProceduralDistributions.list[listName]
        if list and list.items then
            for fullType, def in pairs(RVFBody.implants) do
                local weight = (def.kind == "bio" and w.bio or w.cyber) * amount
                if weight > 0 then
                    table.insert(list.items, fullType)
                    table.insert(list.items, weight)
                end
            end
        else
            print("[RVFBody] loot list not found: " .. listName)
        end
    end
end

require "RVFBody/Content"
Events.OnPreDistributionMerge.Add(addLoot)
