local G = dofile("tools/lua-tests/game.lua")
local MOD = "installer/RVFriendsGunBalance/42/media/lua/"

local items = {}
local function scriptItem(fullType, ammoType) items[fullType] = { getAmmoType = function() return ammoType end } end
for _, name in ipairs({ "Base.GFF_AK112", "Base.AK112Mag24", "Base.GFF_SAA", "Base.GFF_HuntingRevolver",
    "Base.GFF_10mmPistol", "Base.10mmPistolMag12", "Base.GFF_LMG", "Base.LMGMag90", "Base.GFF_R91" }) do scriptItem(name) end
scriptItem("Base.GFF_BrushRifle", "GFF:bullets_4570")
ScriptManager = { instance = { getItem = function(_, fullType) return items[fullType] end } }

local Ammo = { AmmoFamilies = {}, ItemAmmoFamily = {} }
for _, family in ipairs({ "5.56x45mm", "7.62x51mm", "9x19mm", ".45 ACP", ".44 Magnum", ".38 .357", "12Gauge",
    ".45-70 Government" }) do Ammo.AmmoFamilies[family] = { { type = "SWMG." .. family } } end
function Ammo.RegisterItemWithFamily(family, fullType) Ammo.ItemAmmoFamily[fullType] = family end
function Ammo.RegisterAmmoFamily(family, bullets)
    for _, bullet in ipairs(bullets) do table.insert(Ammo.AmmoFamilies[family], bullet) end
end

local marzKit = { { items = { "MarzGuns.M16A2" } } }
local spawnerMap = {
    ["MarzGuns.World_Army_Rifle_Spawner"] = { marzKit },
    ["MarzGuns.World_Army_Heavy_Spawner"] = {},
    ["MarzGuns.Zombie_Civilian_Handgun_Spawner"] = {},
}
ProceduralDistributions = { list = {
    PoliceStorageAmmunition = { items = { "Bullets9mmBox", 10, "GFF_AK112", 6, "AK112Mag24", 9, "10mmBox", 36 } },
    ArmyStorageAmmunition = { items = { "308Box", 5, "50MGBox", 3, "GFF_CraftingMag1", 1 } },
    GunStorePistols = { items = { "Pistol", 8, "GFF_10mmPistol", 3 } },
} }

local modules = {
    ["WeaponSystems/Utils/Ammo"] = Ammo,
    ["MarzWeapons/OnCreate/ItemSpawnerTable"] = { ItemSpawnerMap = spawnerMap },
}
function require(name) return modules[name] end

dofile(MOD .. "shared/RVFriendsGunBalance_FalloutAmmo.lua")
G.same(Ammo.ItemAmmoFamily["Base.AK112Mag24"], "5.56x45mm", "a Fallout 5.56 magazine loads Marz's 5.56")
G.same(Ammo.ItemAmmoFamily["Base.GFF_SAA"], ".44 Magnum", "a Fallout revolver loads Marz's .44")
G.same(Ammo.ItemAmmoFamily["Base.GFF_AK112"], nil, "a magazine-fed Fallout gun is left to its magazine, as Marz does")
G.same(Ammo.ItemAmmoFamily["Base.GFF_BrushRifle"], ".45-70 Government", "the Fallout .45-70 rifle loads Marz's .45-70")
local fam4570 = Ammo.AmmoFamilies[".45-70 Government"]
G.same(fam4570[#fam4570].type, "Base.Bullets4570", "Marz's .45-70 family takes Fallout's .45-70 rounds too")
G.same(fam4570[#fam4570].enum, "GFF:bullets_4570", "with Fallout's own ammo type")
G.same(Ammo.ItemAmmoFamily["Base.10mmPistolMag12"], nil, "10mm keeps Fallout's own rounds (no Marz 10mm)")

dofile(MOD .. "server/RVFriendsGunBalance_FalloutLoot.lua")
local function entries(listName)
    local out = {}
    local list = ProceduralDistributions.list[listName].items
    for i = 1, #list - 1, 2 do out[#out + 1] = list[i] .. "=" .. list[i + 1] end
    return table.concat(out, " ")
end

for world = 1, 2 do
    G.fire("OnPreDistributionMerge")
    G.fire("OnPostDistributionMerge")
    local tag = " (world " .. world .. ")"
    G.same(entries("PoliceStorageAmmunition"), "Bullets9mmBox=10 Base.10mmBox=2",
        "Fallout guns, magazines and boxes leave an ammo list; 10mm comes beside 9mm at a fifth" .. tag)
    G.same(entries("ArmyStorageAmmunition"), "308Box=5 Base.50MGBox=1 GFF_CraftingMag1=1",
        ".50 MG beside .308 in an army list at a fifth; the crafting magazine stays" .. tag)
    G.same(entries("GunStorePistols"), "Pistol=8", "a Fallout pistol leaves a gun list" .. tag)
    local army = spawnerMap["MarzGuns.World_Army_Rifle_Spawner"]
    G.same(#army, 2, "the army rifle spawner holds Marz's kit and the one Fallout army rifle present (R91), once" .. tag)
    G.same(army[1], marzKit, "Marz's own kit stays first" .. tag)
    local lmg = spawnerMap["MarzGuns.World_Army_Heavy_Spawner"][1]
    G.same(lmg and lmg[1].items[1], "Base.GFF_LMG", "the Fallout LMG is a heavy army kit" .. tag)
    G.same(lmg and lmg[2].items[1], "Base.LMGMag90", "with its magazines" .. tag)
    G.same(lmg and lmg[3].items[1], "MarzGuns.556x45_Box", "and Marz's 5.56 boxes" .. tag)
    local pistol = spawnerMap["MarzGuns.Zombie_Civilian_Handgun_Spawner"][1]
    G.same(pistol and pistol[3].items[1], "Base.10mmBox", "a 10mm pistol kit carries Fallout's 10mm boxes" .. tag)
end
G.check(G.logged("[RVFriendsGunBalance] Fallout guns moved into") == 2, "the log says so at each world")
G.finish()
