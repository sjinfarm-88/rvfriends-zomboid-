local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/"

local scripts, byName = {}, {}
local function item(fullType, spec)
    spec.module = fullType:match("^([^.]+)")
    local script = { spec = spec }
    function script:getFullName() return fullType end
    function script:getModuleName() return spec.module end
    function script:getDisplayName() return spec.name or fullType end
    function script:isRanged() return spec.round ~= nil or spec.ranged == true end
    function script:getObsolete() return spec.obsolete == true end
    function script:isItemType(itemType) return itemType == "part" and spec.partType ~= nil end
    function script:DoParam(text) spec.fireMode = text:match("^FireMode = (%w+)$") end
    scripts[#scripts + 1], byName[fullType] = script, script
end

item("Base.Bullets44", { name = ".44 Magnum Rounds" })
item("Base.Bullets10mm", { name = "10mm Auto" })
item("Fletcher.WoodArrow", { name = "Wooden Arrow" })
item("Base.GFF_127Pistol", { name = "12.7mm Pistol", round = "Base.Bullets44", magazine = "Base.127PistolMag7" })
item("Base.GFF_SAA", { name = "Single Action Revolver", round = "Base.Bullets44" })
item("Base.GFF_10mmPistol", { name = "10mm Pistol", round = "Base.Bullets10mm", magazine = "Base.10mmPistolMag12" })
item("Base.GFF_6520", { name = "Colt 6520", round = "Base.Bullets10mm", magazine = "Base.10mmPistolMag12" })
item("Base.GFF_R91", { name = "R91 Assault Rifle", round = "Base.556Bullets", fireMode = "Auto", fireModes = { "Auto", "Single" } })
item("Base.Pistol", { name = "M9 Pistol", round = "Base.Bullets9mm", magazine = "Base.9mmClip" })
item("Fletcher.Longbow", { name = "Longbow", round = "Fletcher.WoodArrow", fireMode = "Single" })
item("Base.Molotov", { name = "Molotov Cocktail", ranged = true })
item("MarzGuns.M1911", { name = "M1911", round = "Base.Bullets45" })
item("MarzGuns.DEAGLE", { name = "Desert Eagle", round = "MarzGuns.50AE_Bullet", fireMode = "Single" })
item("Base.10mmPistolMag12", { name = "10mm Pistol Magazine" })
item("Base.127PistolMag7", { name = "12.7mm Pistol Magazine" })
item("Base.9mmClip", { name = "M9 Magazine" })
item("Base.GunLight", { name = "Gun Light", partType = "Canon", mountOn = { "Base.Pistol", "MarzGuns.M1911" } })
item("Base.TritiumSights", { name = "Tritium Sights", partType = "Scope", mountOn = { "Base.Pistol" } })
item("Base.OldSling", { name = "Legacy Item - Do Not Use", partType = "Sling", mountOn = { "Base.Pistol" } })
item("Base.RetiredScope", { name = "Old Scope", partType = "Scope", obsolete = true, mountOn = { "Base.Pistol" } })
item("Fletcher.StrappedTorch", { name = "Strapped Torch", partType = "Canon", mountOn = { "Fletcher.Longbow" } })
item("Gunsmithing.Ramrod", { name = "Ramrod", partType = "GunsmithingRamrod", mountOn = { "Fletcher.Longbow" } })

ItemType = { WEAPON_PART = "part" }
local scriptManager = { getItem = function(_, fullType) return byName[fullType] end,
    getAllItems = function() return G.list(scripts) end }
ScriptManager = { instance = scriptManager }
function getScriptManager() return scriptManager end
function getText(key)
    local known = { Tooltip_weapon_Canon = "Canon", Tooltip_weapon_Scope = "Scope", Tooltip_weapon_Sling = "Sling" }
    return known[key] or key
end
function instanceItem(fullType)
    local spec = byName[fullType] and byName[fullType].spec
    if not spec then return nil end
    local made = {}
    function made:getPartType() return spec.partType end
    function made:getMountOn() return spec.mountOn and G.list(spec.mountOn) or nil end
    if spec.round then
        function made:getAmmoType() return { getItemKey = function() return spec.round end } end
        function made:getMagazineType() return spec.magazine end
        function made:getFireMode() return spec.fireMode end
        function made:getFireModePossibilities() return spec.fireModes and G.list(spec.fireModes) or nil end
    elseif spec.ranged then
        function made:getAmmoType() return nil end
        function made:getFireMode() return nil end
        function made:getFireModePossibilities() return nil end
    end
    return made
end

local tooltips = { tooltipsPergun = {
    ["MarzGuns.M1911"] = { "Uses .45 rounds.", "Compatible Mounting Device: Colt Mounting Rail." },
    ["MarzGuns.PYTHON"] = { "Uses .44 rounds." },
    ["MarzGuns.DEAGLE"] = { "Uses .50 rounds." },
    ["MarzGuns.9mmMag"] = { "Uses 9x19mm rounds." },
} }
local Ammo = { ItemAmmoFamily = { ["MarzGuns.M1911"] = ".45 ACP", ["MarzGuns.PYTHON"] = ".44 Magnum",
    ["MarzGuns.9mmMag"] = "9x19mm", ["Base.127PistolMag7"] = ".44 Magnum" } }
function Ammo.FindBulletEntry(round)
    if round == "Base.Bullets44" then return {}, ".44 Magnum" end
    if round == "Base.Bullets9mm" then return {}, "9x19mm" end
    return nil, nil
end
local Bayonet = { BayonetMountableWeapons = { ["Base.Pistol"] = { ["MarzGuns.M9_Bayonet_Attachment"] = true } } }
local modules = { ["MarzWeapons/ItemTooltipsTable"] = tooltips, ["WeaponSystems/Utils/Ammo"] = Ammo,
    ["WeaponSystems/Utils/Bayonet"] = Bayonet }
function require(name) return modules[name] end
modules["RVFMarz/Guns"] = dofile(MOD .. "shared/RVFMarz/Guns.lua")

dofile(MOD .. "shared/RVFMarz_FireMode.lua")
G.same(byName["Base.GFF_127Pistol"].spec.fireMode, "Single", "a Fallout pistol with no fire mode gets Single")
G.same(byName["Base.GFF_SAA"].spec.fireMode, "Single", "so does a Fallout revolver")
G.same(byName["Base.GFF_R91"].spec.fireMode, "Auto", "a gun with its own fire modes keeps them")
G.same(byName["MarzGuns.M1911"].spec.fireMode, nil, "a Marz gun is left to Marz")
G.same(byName["Base.Molotov"].spec.fireMode, nil, "a thrown weapon (no ammo) is left alone")
G.check(G.logged("fire mode Single given to guns that had none: 5") == 1, "the log counts the five guns given Single (the game's M9 too)")

local lines = tooltips.tooltipsPergun
dofile(MOD .. "client/RVFMarz_Tooltips.lua")
G.same(lines["Base.GFF_127Pistol"], nil, "nothing is written before the game starts")
G.fire("OnGameStart")
local function shown(fullType) return lines[fullType] and table.concat(lines[fullType], " | ") end
G.same(shown("Base.GFF_127Pistol"), "Uses .44 rounds", "the 12.7mm pistol's magazine is .44 Magnum: Marz's own .44 wording")
G.same(shown("Base.GFF_SAA"), "Uses .44 rounds", "a revolver with no magazine goes by its round's family")
G.same(shown("Base.GFF_10mmPistol"), "Uses 10mm Auto rounds", "a calibre Marz doesn't have uses the round's name")
G.same(shown("Fletcher.Longbow"), "Uses Wooden Arrow | Compatible Attachments: Strapped Torch",
    "a bow: its arrow, and only attachments with a named part type")
G.same(shown("Base.Pistol"), "Uses 9x19mm rounds | Compatible Attachments: Gun Light, Tritium Sights | Can attach a bayonet",
    "a pistol: attachments sorted, retired parts left out, and the bayonet")
G.same(shown("Base.10mmPistolMag12"), "Uses 10mm Auto rounds | Fits: 10mm Pistol, Colt 6520", "a magazine names every gun it fits")
G.same(shown("Base.127PistolMag7"), "Uses .44 rounds | Fits: 12.7mm Pistol", "the 12.7mm magazine says .44")
G.same(shown("MarzGuns.M1911"), "Uses .45 rounds. | Compatible Mounting Device: Colt Mounting Rail.", "Marz's own lines are untouched")
G.same(shown("MarzGuns.DEAGLE"), "Uses .50 rounds.", "a Marz gun is never given lines of ours")
G.same(lines["Base.Molotov"], nil, "a thrown weapon gets no lines")
G.check(G.logged("Information lines added for guns: 7") == 1, "the log counts the seven guns")
G.finish()
