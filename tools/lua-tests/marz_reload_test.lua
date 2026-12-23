local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/shared/"

local ReloadAnim = { byFullType = {}, registered = {} }
function ReloadAnim.RegisterWeapon(fullType, profile)
    if not profile.animId then return end
    ReloadAnim.registered[#ReloadAnim.registered + 1] = { fullType = fullType, profile = profile }
    ReloadAnim.byFullType[fullType] = {
        fullType = fullType, animId = profile.animId, style = profile.style, rules = profile.rules,
        loadDuration = profile.durations.load, unloadDuration = profile.durations.unload,
    }
end
local modules = {
    ["WeaponSystems/ReloadAnim/HandlerFactory"] = ReloadAnim,
    ["RVFMarz/Guns"] = { RELOAD_TWINS = { ["MarzGuns.MAC10"] = "MarzGuns.TEC9", ["Base.GFF_9mmPistol"] = "MarzGuns.HIPOWER",
        ["Base.GFF_SAA"] = "MarzGuns.HIPOWER" } },
}
local items = { ["MarzGuns.MAC10"] = true, ["Base.GFF_9mmPistol"] = true }
function getScriptManager() return { getItem = function(_, name) return items[name] end } end
function require(name) return modules[name] end

dofile(MOD .. "RVFMarz_Reloads.lua")
G.same(#ReloadAnim.registered, 0, "nothing is borrowed while the twin has no reload yet")

ReloadAnim.byFullType["MarzGuns.TEC9"] = { fullType = "MarzGuns.TEC9", animId = "handgun2", style = "none",
    rules = {}, loadDuration = 1.4, unloadDuration = 0.9 }
ReloadAnim.byFullType["MarzGuns.HIPOWER"] = { fullType = "MarzGuns.HIPOWER", animId = "pistol_reload", style = "none",
    rules = {}, loadDuration = 1.47, unloadDuration = 1.47 }
G.fire("OnGameBoot")
local pistol = ReloadAnim.byFullType["Base.GFF_9mmPistol"]
G.same(pistol and pistol.animId, "pistol_reload", "the Fallout 9mm pistol reloads as Marz's Hi-Power")
G.check(ReloadAnim.byFullType["Base.GFF_SAA"] == nil, "a gun whose mod is not loaded gets nothing")
local mac = ReloadAnim.byFullType["MarzGuns.MAC10"]
G.check(mac ~= nil, "the MAC-10 gets a reload once the TEC-9 has one")
G.same(mac and mac.animId, "handgun2", "with the TEC-9's animation")
G.same(mac and mac.style, "none", "and its style")
G.same(mac and mac.loadDuration, 1.4, "and its load time")
G.same(mac and mac.rules, nil, "an empty rule list is not passed on")
G.same(G.logged("[RVFMarz] reload animations borrowed"), 1, "the borrow is logged")

ReloadAnim.byFullType["MarzGuns.MAC10"] = { fullType = "MarzGuns.MAC10", animId = "mac10_own" }
G.fire("OnGameBoot")
G.same(ReloadAnim.byFullType["MarzGuns.MAC10"].animId, "mac10_own", "a reload Marz adds later is left alone")
G.same(#ReloadAnim.registered, 2, "and nothing is registered twice")
G.finish()
