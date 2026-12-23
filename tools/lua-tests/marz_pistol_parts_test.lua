local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/shared/"

local GoM = { MOUNT_ADD = {}, LINES = {}, POINTS = {}, applied = 0 }
function GoM.apply() GoM.applied = GoM.applied + 1 end
function getActivatedMods() return { contains = function(_, id) return id == "goldsfalloutfirearms" end } end
local realRequire = require
function require(name)
    if name == "RVFMarz/Guns" then return dofile(MOD .. "RVFMarz/Guns.lua") end
    if name == "GunsOfTien/GoMAttachments" then return GoM end
end
dofile(MOD .. "RVFMarz_PistolParts.lua")
require = realRequire

local function has(list, value) for _, v in ipairs(list or {}) do if v == value then return true end end return false end
local function lineFor(gun, part)
    for _, l in ipairs(GoM.LINES[gun] or {}) do if l[1] == part then return l end end
end
G.check(has(GoM.MOUNT_ADD["MarzGuns.Beretta_Mount"], "Base.GFF_9mmPistol"), "the 9mm pistol takes the Beretta mount, as the Hi-Power")
G.check(has(GoM.MOUNT_ADD["MarzGuns.PS1_Sight"], "Base.GFF_9mmPistol"), "and the pistol sights")
G.check(has(GoM.MOUNT_ADD["MarzGuns.TL_Light"], "Base.GFF_10mmPistol"), "the 10mm pistol takes the lights under the barrel")
G.check(has(GoM.MOUNT_ADD["MarzGuns.Colt_Mount"], "Base.GFF_6520"), "the 6520 takes the Colt mount, as the M1911")
G.same(lineFor("Base.GFF_127Pistol", "MarzGuns.PRL1_Scope")[3], "scope_large", "the PRL1 scope is drawn on the large scope point, as on Marz's guns")
G.same(lineFor("Base.GFF_127Pistol", "MarzGuns.Heavy_Pistol_Rail")[3], "rail_up", "the mount sits on rail_up")
G.check(has(GoM.MOUNT_ADD["MarzGuns.PRL1_Scope"], "Base.GFF_HuntingRevolver"), "the hunting revolver takes the PRL1 scope")
G.check(not has(GoM.MOUNT_ADD["MarzGuns.PJ-3_Laser"], "Base.GFF_PoliceRevolver"), "revolvers take no laser, as the Python")
G.check(not has(GoM.MOUNT_ADD["MarzGuns.PRL1_Scope"], "Base.GFF_9mmPistol"), "and only the heavy rail takes the PRL1")
G.check(GoM.LINES["Base.GFF_MauserPistol"] == nil and GoM.LINES["Base.GFF_SAA"] == nil, "the Mauser and the Single Action stay bare")
G.same(GoM.POINTS["Base.127Pistol"].underbarrel[3], 0.0007, "the gun's model gets its points")
G.same(GoM.applied, 1, "Guns of Tien applies the tables once more")
G.same(G.logged("[RVFMarz] handguns given Guns of Marz optic mounts, lasers and lights: 6"), 1, "the count is logged")
G.finish()
