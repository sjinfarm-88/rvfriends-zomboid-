local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/shared/"
next = nil
function table.isempty(t) for _ in pairs(t) do return false end return true end

local function javaList(t)
    return { size = function() return #t end, get = function(_, i) return t[i + 1] end }
end
local scriptNames = { "MarzGuns.9x19_Box", "GunsOfTien.9x19_Box_HollowPoint", "GunsOfTien.9x19_Box_Subsonic",
    "MarzGuns.12Gauge_Box_Buckshot", "MarzGuns.12Gauge_Box_Slug", "GunsOfTien.12Gauge_Box_Flechette",
    "MarzGuns.40mm_Box_HE", "MarzGuns.40mm_Box_Incendiary", "MarzGuns.556x45_Box", "MarzGuns.556x45_Box_HollowPoint",
    "MarzGuns.9x19Magazine15_M92FS", "MarzGuns.M92FS", "Base.Bullets9mmBox_Box_Test" }
local scripts = {}
for i, name in ipairs(scriptNames) do scripts[i] = { getFullName = function() return name end } end
function getScriptManager() return { getAllItems = function() return javaList(scripts) end } end
function instanceItem(fullType) return { getFullType = function() return fullType end } end
local roll = 0
function ZombRand(n) return roll % n end

local Core = {}
function Core.splitNewItems(newItems, bonusItems)
    if type(newItems) ~= "table" then return newItems, bonusItems end
    bonusItems = bonusItems or {}
    for i = 2, #newItems do bonusItems[#bonusItems + 1] = newItems[i] end
    return newItems[1], bonusItems
end
local modules = { ["SpawnerSystems/ItemSpawnCore"] = Core }
function require(name) return modules[name] end
dofile(MOD .. "RVFMarz_SpecialAmmo.lua")

local function kit()
    return { instanceItem("MarzGuns.M92FS"), instanceItem("MarzGuns.9x19Magazine15_M92FS"), instanceItem("MarzGuns.9x19_Box"),
        instanceItem("MarzGuns.12Gauge_Box_Buckshot"), instanceItem("MarzGuns.40mm_Box_HE"),
        instanceItem("MarzGuns.556x45_Box_HollowPoint") }
end
local function types(list) local t = {} for i, item in ipairs(list) do t[i] = item:getFullType() end return t end

roll = 1
local gun, bonus = Core.splitNewItems(kit())
local got = types(bonus)
G.same(gun:getFullType(), "MarzGuns.M92FS", "the kit's gun stays")
G.same(got[2], "MarzGuns.9x19_Box", "five boxes in six stay plain")

roll = 0
gun, bonus = Core.splitNewItems(kit())
got = types(bonus)
G.same(got[1], "MarzGuns.9x19Magazine15_M92FS", "a magazine is never swapped")
G.same(got[2], "GunsOfTien.9x19_Box_HollowPoint", "a plain 9x19 box can become a special 9x19 load")
G.same(got[3], "GunsOfTien.12Gauge_Box_Flechette", "buckshot can become flechette, never slug")
G.same(got[4], "MarzGuns.40mm_Box_HE", "grenade rounds stay as they are")
G.same(got[5], "MarzGuns.556x45_Box_HollowPoint", "a special load in the kit stays")
G.same(#bonus, 5, "no box is added or lost")
local loose = Core.splitNewItems({ instanceItem("MarzGuns.9x19_Box") })
G.same(loose:getFullType(), "MarzGuns.9x19_Box", "a loose box that replaces a game box stays plain")

local base = { MaxDamage = 2, SoundRadius = 100 }
local function weapon(id)
    local w = { id = id, MaxDamage = base.MaxDamage, SoundRadius = base.SoundRadius }
    function w:getID() return self.id end
    function w:isRanged() return true end
    function w:getMaxDamage() return self.MaxDamage end
    function w:setMaxDamage(v) self.MaxDamage = v end
    function w:getSoundRadius() return self.SoundRadius end
    function w:setSoundRadius(v) self.SoundRadius = v end
    function w:getConditionLowerChance() return 10 end
    function w:setConditionLowerChance() end
    return w
end
function instanceof(object, class) return class == "HandWeapon" and type(object) == "table" and object.isRanged ~= nil end
local SF = { ModifierLayers = {}, handlers = {}, reapplies = 0, Registry = {
    MaxDamage = { get = "getMaxDamage", set = "setMaxDamage" },
    SoundRadius = { get = "getSoundRadius", set = "setSoundRadius" },
    ConditionLowerChanceOneIn = { get = "getConditionLowerChance", set = "setConditionLowerChance" } } }
function SF.GetBaseStatsWithAttachments(w) return weapon(w.id) end
function SF.RegisterRestoreHandler(id, handler) SF.handlers[#SF.handlers + 1] = handler end
function SF.ReapplyAllModifiers(w)
    SF.reapplies = SF.reapplies + 1
    w.MaxDamage, w.SoundRadius = base.MaxDamage * 1.2, base.SoundRadius * 0.5
    for _, layer in ipairs(SF.ModifierLayers) do if layer.id == "VorpallySauced" then w.MaxDamage = w.MaxDamage + 0.5 end end
    for _, handler in ipairs(SF.handlers) do handler(w) end
end
VorpallySauced = { StatModifiers = {} }
function VorpallySauced.StatModifiers.reapplyUpgrades(w)
    w.MaxDamage, w.SoundRadius = base.MaxDamage + 0.5, base.SoundRadius * 0.8
    return "done"
end
modules["WeaponSystems/Utils/StatsFactory"] = SF
dofile(MOD .. "RVFMarz_VorpalAmmo.lua")
G.fire("OnGameBoot")
G.fire("OnGameStart")
G.same(G.logged("[RVFMarz] special rounds keep their bonus"), 1, "it follows Vorpally once")

local w = weapon(1)
VorpallySauced.StatModifiers.reapplyUpgrades(w)
G.check(SF.reapplies == 0 and w.MaxDamage == 2.5, "without Vorpally's Gunworks layer (a dedicated server) nothing more runs")

SF.ModifierLayers[1] = { id = "VorpallySauced" }
G.same(VorpallySauced.StatModifiers.reapplyUpgrades(w), "done", "Vorpally's result is passed on")
G.same(w.MaxDamage, 2 * 1.2 + 0.5, "the round's damage bonus comes back under the perk")
G.same(w.SoundRadius, 40, "a quiet round and a quiet perk both count")
SF.ReapplyAllModifiers(w)
G.check(w.MaxDamage == 2.9 and w.SoundRadius == 40, "a later Gunworks re-apply keeps both")
G.players[1] = { getPrimaryHandItem = function() return w end, getSecondaryHandItem = function() return nil end }
G.fire("OnEquipPrimary")
SF.ReapplyAllModifiers(w)
G.same(w.SoundRadius, 40, "the gun in hand keeps its perk's share")
G.players[1].getPrimaryHandItem = function() return nil end
G.fire("OnEquipPrimary")
SF.ReapplyAllModifiers(w)
G.same(w.SoundRadius, 50, "a gun put away is forgotten until Vorpally sets it up again")
local plain = weapon(2)
VorpallySauced.StatModifiers.reapplyUpgrades = function(x) x.MaxDamage = base.MaxDamage + 0.5 end
dofile(MOD .. "RVFMarz_VorpalAmmo.lua")
G.fire("OnGameStart")
G.same(G.logged("[RVFMarz] special rounds keep their bonus"), 2, "a reloaded file follows the new function")
VorpallySauced.StatModifiers.reapplyUpgrades(plain)
G.same(plain.SoundRadius, 50, "a gun with no sound perk keeps only the round's change")
G.finish()
