-- Fallout Firearms put its guns, magazines and boxes straight into the loot lists, ammo shelves too; here the guns
-- spawn as kits through Guns of Marz's spawners, which Guns of Tien's loot options also read.
require("Items/ProceduralDistributions")

local okTable, spawnerTable = pcall(require, "MarzWeapons/OnCreate/ItemSpawnerTable")
local spawnerMap = okTable and type(spawnerTable) == "table" and spawnerTable.ItemSpawnerMap
if not spawnerMap or not ScriptManager.instance:getItem("Base.GFF_AK112") then return end

local BOX = {
    ["556"] = "MarzGuns.556x45_Box", ["308"] = "MarzGuns.762x51_Box", ["9mm"] = "MarzGuns.9x19_Box",
    ["45"] = "MarzGuns.45_Box", ["44"] = "MarzGuns.44_Box", ["357"] = "MarzGuns.357_Box",
    ["12g"] = "MarzGuns.12Gauge_Box_Buckshot", ["4570"] = "MarzGuns.4570_Box",
    ["10mm"] = "Base.10mmBox", ["50mg"] = "Base.50MGBox",
}

local GUNS = {
    GFF_9mmPistol = { "9mm", "9mmPistolMag13" },
    GFF_MauserPistol = { "9mm" },
    GFF_10mmPistol = { "10mm", "10mmPistolMag12" },
    GFF_6520 = { "10mm", "10mmPistolMag12" },
    GFF_127Pistol = { "44", "127PistolMag7" },
    GFF_556Pistol = { "556" },
    GFF_PoliceRevolver = { "357" },
    GFF_SAA = { "44" },
    GFF_HuntingRevolver = { "4570" },
    GFF_UZI = { "9mm", "UZIMag25" },
    GFF_Sten = { "9mm", "StenMag32" },
    GFF_Greasegun = { "9mm", "GreasegunMag30" },
    GFF_10mmSMG = { "10mm", "10mmSMGMag30" },
    GFF_Thompson = { "45", "ThompsonMag30" },
    GFF_CaravanShotgun = { "12g" },
    GFF_SingleShotgun = { "12g" },
    GFF_LeverActionShotgun = { "12g" },
    GFF_CombatShotgun = { "12g", "CombatShotgunMag12" },
    GFF_RiotShotgun = { "12g", "RiotShotgunMag12" },
    GFF_BrushRifle = { "4570" },
    GFF_W700 = { "308", "W700Mag5" },
    GFF_AK112 = { "556", "AK112Mag24" },
    GFF_DKS501 = { "556", "DKS501Mag6" },
    GFF_SniperRifle = { "308", "SniperRifleMag5" },
    GFF_FNFAL = { "308", "FNFALMag20" },
    GFF_R91 = { "556", "R91Mag24" },
    GFF_XL70E3 = { "556", "XL70E3Mag30" },
    GFF_CAR = { "556", "CARMag24" },
    GFF_ServiceRifle = { "556", "ServiceRifleMag20" },
    GFF_AutomaticRifle = { "308", "AutomaticRifleMag20" },
    GFF_LMG = { "556", "LMGMag90" },
    GFF_AMR = { "50mg", "AMRMag8" },
}

local SPAWNERS = {
    Zombie_Civilian_Handgun_Spawner = { "GFF_9mmPistol", "GFF_MauserPistol", "GFF_10mmPistol" },
    Zombie_Police_Handgun_Spawner = { "GFF_10mmPistol", "GFF_6520" },
    Zombie_Army_Handgun_Spawner = { "GFF_127Pistol", "GFF_6520" },
    World_Import_Pistol_Spawner = { "GFF_556Pistol", "GFF_MauserPistol" },
    Zombie_Civilian_Revolver_Spawner = { "GFF_PoliceRevolver" },
    Zombie_Police_Revolver_Spawner = { "GFF_PoliceRevolver" },
    Zombie_Cowboy_Revolver_Spawner = { "GFF_SAA", "GFF_HuntingRevolver" },
    World_Short_SMG_Spawner = { "GFF_UZI", "GFF_Sten", "GFF_Greasegun" },
    Zombie_Police_SMG_Spawner = { "GFF_10mmSMG" },
    World_Oldies_Spawner = { "GFF_Thompson", "GFF_Greasegun", "GFF_Sten" },
    Zombie_Civilian_Shotgun_Spawner = { "GFF_CaravanShotgun", "GFF_SingleShotgun" },
    Zombie_Police_Shotgun_Spawner = { "GFF_CombatShotgun", "GFF_RiotShotgun" },
    Zombie_Cowboy_Rifles_Spawner = { "GFF_LeverActionShotgun", "GFF_BrushRifle" },
    Zombie_Hunter_SemiRifles_Spawner = { "GFF_W700", "GFF_BrushRifle" },
    World_Import_Rifle_Spawner = { "GFF_AK112", "GFF_DKS501", "GFF_SniperRifle", "GFF_FNFAL" },
    World_Army_Rifle_Spawner = { "GFF_R91", "GFF_XL70E3", "GFF_CAR", "GFF_ServiceRifle", "GFF_AutomaticRifle",
        "GFF_FNFAL" },
    Zombie_Police_Rifle_Spawner = { "GFF_ServiceRifle" },
    World_Army_Heavy_Spawner = { "GFF_LMG", "GFF_AMR" },
}

local LOOSE_10MM_PER_9MM_BOX = 0.2
local LOOSE_50MG_PER_308_BOX_IN_ARMY_LISTS = 0.2

local function kitFor(gun)
    local calibre, magazine = GUNS[gun][1], GUNS[gun][2]
    local kit = { { items = { "Base." .. gun } } }
    if magazine then
        kit[#kit + 1] = { items = { "Base." .. magazine }, minAmountChance = 2, maxAmountChance = 4 }
    end
    kit[#kit + 1] = { items = { BOX[calibre] }, minAmountChance = 1, maxAmountChance = 3 }
    return kit
end

local addedKits = {}

local function removeKits()
    for i = #addedKits, 1, -1 do
        local list, kit = addedKits[i][1], addedKits[i][2]
        for j = #list, 1, -1 do
            if list[j] == kit then table.remove(list, j) break end
        end
    end
    addedKits = {}
end

local function addKits()
    removeKits()
    for spawner, guns in pairs(SPAWNERS) do
        local list = spawnerMap["MarzGuns." .. spawner]
        if list then
            for _, gun in ipairs(guns) do
                if ScriptManager.instance:getItem("Base." .. gun) then
                    local kit = kitFor(gun)
                    list[#list + 1] = kit
                    addedKits[#addedKits + 1] = { list, kit }
                end
            end
        end
    end
end

local function isFalloutLoot(name)
    local short = string.gsub(name, "^Base%.", "")
    if GUNS[short] then return true end
    for _, entry in pairs(GUNS) do
        if entry[2] == short then return true end
    end
    return short == "10mmBox" or short == "10mmCrate" or short == "4570Box" or short == "4570Crate"
        or short == "50MGBox" or short == "50MGCrate"
end

local function isNamed(name, wanted)
    return name == wanted or name == "Base." .. wanted
end

local function rebuildList(listName, list)
    local items = list.items
    local kept = {}
    for i = 1, #items - 1, 2 do
        local name, weight = items[i], items[i + 1]
        if type(name) ~= "string" or not isFalloutLoot(name) then
            kept[#kept + 1] = name
            kept[#kept + 1] = weight
            if type(name) == "string" and type(weight) == "number" then
                if isNamed(name, "Bullets9mmBox") then
                    kept[#kept + 1] = "Base.10mmBox"
                    kept[#kept + 1] = weight * LOOSE_10MM_PER_9MM_BOX
                elseif isNamed(name, "308Box") and string.find(listName, "^Army") then
                    kept[#kept + 1] = "Base.50MGBox"
                    kept[#kept + 1] = weight * LOOSE_50MG_PER_308_BOX_IN_ARMY_LISTS
                end
            end
        end
    end
    list.items = kept
end

local function moveFalloutLoot()
    for listName, list in pairs(ProceduralDistributions.list) do
        if type(list) == "table" and type(list.items) == "table" then rebuildList(listName, list) end
    end
    addKits()
    print("[RVFriendsGunBalance] Fallout guns moved into " .. #addedKits .. " Guns of Marz spawner kits")
end

Events.OnPreDistributionMerge.Add(removeKits)
Events.OnPostDistributionMerge.Add(moveFalloutLoot)
