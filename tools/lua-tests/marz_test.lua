local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/"

local scripts, byName = {}, {}
local function item(fullType, spec)
    local script = {}
    function script:getFullName() return fullType end
    function script:getModuleName() return fullType:match("^([^.]+)") end
    function script:isRanged() return spec.ranged == true end
    function script:getAmmoType() return spec.ammo end
    function script:getSpec() return spec end
    scripts[#scripts + 1], byName[fullType] = script, script
end
item("ServiceRifle.ServiceRifle", { ranged = true, ammo = "base:bullets_556", magazine = "Base.556Clip", fireMode = "Auto", fireModes = { "Auto", "Single" } })
item("Base.PRPGE_MythicPhantom", { ranged = true, ammo = "base:bullets_9mm", magazine = "Base.9mmClip" })
item("Base.JS5_SMG", { ranged = true, ammo = "base:bullets_9mm", magazine = "Base.JS5_SMG_Clip", fireMode = "Auto" })
item("Base.PALServiceRifle", { ranged = true, ammo = "base:bullets_556", fireMode = "Auto" })
item("Base.GFF_AK112", { ranged = true, ammo = "base:bullets_556", magazine = "AK112Mag24", fireMode = "Burst" })
item("Base.HuntingRifle", { ranged = true, ammo = "base:bullets_308" })
item("Base.Shotgun", { ranged = true, ammo = "base:shotgun_shells" })
item("Base.NewAutoGun", { ranged = true, ammo = "base:bullets_9mm", fireModes = { "Auto", "Single" } })
item("Fletcher.Longbow", { ranged = true, ammo = "fletcher:arrow_wood" })
item("Gunsmithing.Musket1770", { ranged = true, ammo = "gunsmithing:paper_cartridge_ball" })
item("Gunsmithing.Marlin1898", { ranged = true, ammo = "base:shotgun_shells" })
item("Gunsmithing.LeMat", { ranged = true, ammo = "gunsmithing:round_ball_44" })
item("MarzGuns.M16A1", { ranged = true, ammo = "base:bullets_556" })
item("MarzGuns.MP5", { ranged = true }); item("MarzGuns.MP5K", { ranged = true }); item("MarzGuns.M16A2", { ranged = true })
for _, name in ipairs({ "MarzGuns.556x45Magazine30_STANAG", "MarzGuns.556x45_Box", "MarzGuns.12Gauge_Box_Buckshot",
    "Gunsmithing.PaperCartridge_Ball", "Gunsmithing.RoundBall_44", "Gunsmithing.CapsPackage" }) do item(name, {}) end

local function javaList(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
function getScriptManager()
    return { getAllItems = function() return javaList(scripts) end, getItem = function(_, n) return byName[n] end }
end
function instanceItem(fullType)
    local spec = byName[fullType] and byName[fullType]:getSpec()
    if not spec then return nil end
    return { getMagazineType = function() return spec.magazine end, getFireMode = function() return spec.fireMode end,
        getFireModePossibilities = function() return spec.fireModes and javaList(spec.fireModes) end }
end

local Magazine = { WeaponMagazineProfile = {}, MagazineProfiles = {} }
function Magazine.RegisterMagazineProfile(name, list) Magazine.MagazineProfiles[name] = list end
function Magazine.RegisterWeaponWithProfile(name, gun) Magazine.WeaponMagazineProfile[gun] = name end
local RateOfFire = { WeaponProfiles = {
    ["MarzGuns.M16A1"] = { rpm = 800, enableSpread = true, maxSpread = 2.5 },
    ["MarzGuns.MP5"] = { rpm = 800, enableSpread = true },
    ["MarzGuns.REMINGTON_870"] = { rpm = 600, enableSpread = false },
    ["Base.GFF_AK112"] = { rpm = 650 },
} }
function RateOfFire.RegisterWeapon(gun, entry) RateOfFire.WeaponProfiles[gun] = entry end
local Ammo = { ItemAmmoFamily = {} }
for _, gun in ipairs({ "ServiceRifle.ServiceRifle", "Base.PRPGE_MythicPhantom", "Base.JS5_SMG", "Base.PALServiceRifle",
    "Base.HuntingRifle", "Base.NewAutoGun", "Gunsmithing.Marlin1898" }) do Ammo.ItemAmmoFamily[gun] = "family" end
Ammo.ItemAmmoFamily["Base.Shotgun"] = "12Gauge"
local Replacer = {
    VanillaMagazineMap = {
        ["Base.556Clip"] = { { { items = { "MarzGuns.556x45Magazine30_STANAG" } } } },
        ["Base.9mmClip"] = { { { items = { "MarzGuns.9x19Magazine15_M92FS" } } } },
    },
    VanillaWeaponMap = { ["Base.AssaultRifle"] = { { { items = { "MarzGuns.M16A1", "MarzGuns.M16A2" } }, { items = { "MarzGuns.556x45_Box" } } } } },
}
local marzKit = { { items = { "MarzGuns.M16A2" } } }
local spawnerMap = { ["MarzGuns.World_Army_Rifle_Spawner"] = { marzKit }, ["MarzGuns.World_Oldies_Spawner"] = {},
    ["MarzGuns.Zombie_Cowboy_Revolver_Spawner"] = {}, ["MarzGuns.World_Army_Heavy_Spawner"] = {} }
local modules = {
    ["WeaponSystems/Utils/Magazine"] = Magazine, ["WeaponSystems/Utils/RateOfFire"] = RateOfFire,
    ["WeaponSystems/Utils/Ammo"] = Ammo, ["MarzWeapons/OnCreate/VanillaReplacerTable"] = Replacer,
    ["MarzWeapons/OnCreate/ItemSpawnerTable"] = { ItemSpawnerMap = spawnerMap },
}
function require(name)
    if name == "RVFMarz/Guns" then
        modules[name] = modules[name] or dofile(MOD .. "shared/RVFMarz/Guns.lua")
    end
    return modules[name]
end

dofile(MOD .. "shared/RVFMarz_FireRate.lua")
dofile(MOD .. "shared/RVFMarz_Magazines.lua")
G.same(RateOfFire.WeaponProfiles["ServiceRifle.ServiceRifle"].rpm, 800, "the Service Rifle fires like the M16A1 it copies")
G.check(RateOfFire.WeaponProfiles["ServiceRifle.ServiceRifle"] ~= RateOfFire.WeaponProfiles["MarzGuns.M16A1"],
    "as its own copy, so a change to one never moves the other")
G.same(RateOfFire.WeaponProfiles["Base.JS5_SMG"].rpm, 800, "A-Life's JS-5 fires like the MP5")
G.same(RateOfFire.WeaponProfiles["Base.ALifeM60"], nil, "a twin whose gun is missing is skipped")
G.same(RateOfFire.WeaponProfiles["Base.GFF_AK112"].rpm, 650, "a gun with its author's own fire rate keeps it")

G.fire("OnInitGlobalModData")
G.fire("OnGameStart")
G.same(Magazine.WeaponMagazineProfile["ServiceRifle.ServiceRifle"], "RVFMarz Base.556Clip", "the Service Rifle takes the 5.56 profile")
G.same(table.concat(Magazine.MagazineProfiles["RVFMarz Base.556Clip"], ","), "MarzGuns.556x45Magazine30_STANAG,Base.556Clip",
    "which holds the Marz STANAG the clip is swapped for, and the clip")
G.same(Magazine.WeaponMagazineProfile["Base.PRPGE_MythicPhantom"], "RVFMarz Base.9mmClip", "the Mythic Phantom takes the M92FS magazine")
G.same(Magazine.WeaponMagazineProfile["Base.JS5_SMG"], nil, "a gun with its own magazine is left alone")
G.same(Magazine.WeaponMagazineProfile["Base.GFF_AK112"], nil, "so is a gun whose magazine Marz doesn't swap")
G.same(RateOfFire.WeaponProfiles["Base.HuntingRifle"].rpm, 600, "a single-shot gun gets Marz's 600 rpm")
G.same(RateOfFire.WeaponProfiles["Base.HuntingRifle"].enableSpread, true, "with spread, like Marz's rifles")
G.same(RateOfFire.WeaponProfiles["Base.Shotgun"].enableSpread, false, "a shotgun without spread, like Marz's shotguns")
G.same(RateOfFire.WeaponProfiles["Base.NewAutoGun"], nil, "an automatic gun with no twin gets no guessed rate")
G.same(RateOfFire.WeaponProfiles["Fletcher.Longbow"], nil, "a bow is no firearm")
G.same(RateOfFire.WeaponProfiles["Gunsmithing.Musket1770"], nil, "a muzzle loader is left to its own mod")
G.same(RateOfFire.WeaponProfiles["Gunsmithing.Marlin1898"].rpm, 600, "the Marlin pump copies the Remington 870")
G.check(G.logged("automatic guns with no fire rate yet: Base.NewAutoGun") == 1, "the log names it once")

ProceduralDistributions = { list = {
    RifleCase1 = { items = { "ServiceRifle.ServiceRifle", 20, "HuntingRifle", 8 } },
    GunStoreGuns = { items = { "Gunsmithing.Musket1770", 1, "Gunsmithing.LeMat", 0.8, "Gunsmithing.CapsPackage", 3 } },
    ArmyStorageGuns = { items = { "BobrMinigun.Minigun", 0.5 } },
} }
dofile(MOD .. "server/RVFMarz_Loot.lua")
local function entries(listName)
    local out, list = {}, ProceduralDistributions.list[listName].items
    for i = 1, #list - 1, 2 do out[#out + 1] = list[i] .. "=" .. list[i + 1] end
    return table.concat(out, " ")
end
for world = 1, 2 do
    G.fire("OnPreDistributionMerge")
    G.fire("OnPostDistributionMerge")
    local tag = " (world " .. world .. ")"
    G.same(entries("RifleCase1"), "HuntingRifle=8", "the Service Rifle leaves the rifle case" .. tag)
    G.same(entries("GunStoreGuns"), "Gunsmithing.CapsPackage=3", "black powder guns leave the gun store; their caps stay" .. tag)
    local army = spawnerMap["MarzGuns.World_Army_Rifle_Spawner"]
    G.same(#army, 2, "the army rifle spawner holds Marz's kit and the Service Rifle kit, once" .. tag)
    G.same(army[1], marzKit, "Marz's own kit stays first" .. tag)
    G.same(army[2][1].items[1], "ServiceRifle.ServiceRifle", "the Service Rifle kit" .. tag)
    G.same(army[2][2].items[1], "MarzGuns.556x45Magazine30_STANAG", "comes with Marz STANAG magazines" .. tag)
    G.same(#spawnerMap["MarzGuns.World_Army_Heavy_Spawner"], 0, "no kit for a gun that isn't installed" .. tag)
    local revolver = spawnerMap["MarzGuns.Zombie_Cowboy_Revolver_Spawner"][1]
    G.same(revolver and table.concat(revolver[1].items, ","), "Gunsmithing.LeMat",
        "one percussion revolver kit picks among the installed ones" .. tag)
    G.same(revolver and #revolver, 3, "with the round balls and caps it loads" .. tag)
end

ALifeGunsOfMarz = { pools = {} }
dofile(MOD .. "server/RVFMarz_ALife.lua")
G.fire("OnInitGlobalModData")
G.same(table.concat(ALifeGunsOfMarz.pools["Base.PALServiceRifle"], ","), "MarzGuns.M16A1,MarzGuns.M16A2",
    "an A-Life NPC with A-Life's service rifle gets what the game's M16 becomes")
G.same(table.concat(ALifeGunsOfMarz.pools["Base.JS5_SMG"], ","), "MarzGuns.MP5,MarzGuns.MP5K",
    "one with the JS-5 gets an installed MP5")

local at, n = {}, 0
for id in io.open("installer/playset-mods.txt"):read("*a"):gmatch("[^;%s]+") do n = n + 1; at[id] = n end
G.check(at.RVFMarz ~= nil, "RVFMarz is on the setup's mod list")
for line in io.lines("mods/Weapons/RVFMarz/42/mod.info") do
    local after = line:match("^loadModAfter=(.*)")
    if after then
        for id in after:gmatch("[^,]+") do
            if at[id] then G.check(at[id] < at.RVFMarz, id .. " is above RVFMarz on the list") end
        end
    end
end
G.finish()
