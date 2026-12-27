require "Items/ProceduralDistributions"

local LOOT = {
    MedicalClinicTools = { cyber = 0.3, bio = 0.2 },
    MedicalStorageTools = { cyber = 0.4, bio = 0.3 },
    MorgueTools = { cyber = 0.2, bio = 0.3 },
    LaboratoryLockers = { cyber = 0.6, bio = 0.6 },
    TestingLab = { cyber = 0.6, bio = 0.6 },
    ArmyStorageMedical = { cyber = 0.4, bio = 0.1 },
    ArmyBunkerMedical = { cyber = 0.5, bio = 0.15 },
    ArmyStorageElectronics = { cyber = 0.2, bio = 0 },
}

local EXTRA_LOOT = {
    AntiRejectionPills = { MedicalClinicDrugs = 1, MedicalStorageDrugs = 2, HospitalRoomShelves = 0.5, StoreShelfMedical = 0.3, TestingLab = 1 },
    BloodBagEmpty = { MedicalClinicTools = 2, MedicalStorageTools = 3, HospitalRoomShelves = 1, ArmyStorageMedical = 2, TestingLab = 1 },
    Halothane = { MedicalStorageDrugs = 2, MedicalClinicDrugs = 0.6, HospitalRoomShelves = 0.4, ArmyStorageMedical = 1, TestingLab = 0.5 },
    ImplantManual = { MedicalOfficeBooks = 2, BookstoreMedical = 2, LibraryMedical = 2, UniversityLibraryMedical = 3, LaboratoryBooks = 4, HospitalRoomShelves = 0.1 },
    ImplantRepairKit = { ArmyStorageElectronics = 1, TestingLab = 0.5, MedicalStorageTools = 0.3, ElectronicStoreMisc = 0.3, CrateElectronics = 0.3 },
}

local function addEntry(listName, fullType, weight)
    local list = ProceduralDistributions.list[listName]
    if not (list and list.items) then
        print("[RVFBody] loot list not found: " .. listName)
        return
    end
    table.insert(list.items, fullType)
    table.insert(list.items, weight)
end

local function addLoot()
    local amount = SandboxVars and SandboxVars.RVFBody and SandboxVars.RVFBody.LootAmount or 1
    if amount <= 0 then return end
    for listName, w in pairs(LOOT) do
        local list = ProceduralDistributions.list[listName]
        if list and list.items then
            for fullType, def in pairs(RVFBody.implants) do
                local weight = def.legend and 0 or (def.kind == "bio" and w.bio or w.cyber) * amount
                if weight > 0 then
                    table.insert(list.items, fullType)
                    table.insert(list.items, weight)
                end
            end
        else
            print("[RVFBody] loot list not found: " .. listName)
        end
    end
    for itemType, lists in pairs(EXTRA_LOOT) do
        for listName, w in pairs(lists) do addEntry(listName, "RVFBody." .. itemType, w * amount) end
    end
end

local function rollTier(roomName)
    local room = string.lower(tostring(roomName or ""))
    local r = ZombRand(100)
    if room:find("army") or room:find("military") or room:find("bunker") then
        return r < 15 and "prototype" or "military"
    elseif room:find("lab") then
        return r < 35 and "prototype" or "medical"
    end
    return r < 15 and "crude" or r < 60 and "replacement" or "medical"
end

local function onFill(roomName, containerType, container)
    if not instanceof(container, "ItemContainer") then return end
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local def = RVFBody.implants[item:getFullType()]
        if def and def.kind == "cyber" and not def.legend and not item:getModData()[RVFBody.TIER_ITEM_KEY] then
            RVFBody.markTier(item, rollTier(roomName))
        end
    end
end

require "RVFBody/Content"
Events.OnPreDistributionMerge.Add(addLoot)
Events.OnFillContainer.Add(onFill)
