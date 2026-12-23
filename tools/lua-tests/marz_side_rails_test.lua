local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/shared/"

local GoM = { MOUNT_ADD = {}, LINES = {}, POINTS = {}, applied = 0 }
function GoM.apply() GoM.applied = GoM.applied + 1 end
local registered = {}
local Universal = { RegisterWeapon = function(gun, entries) registered[gun] = entries["MarzGuns.Picatinny_Rail"] end }
function getActivatedMods() return { contains = function(_, id) return id == "goldsfalloutfirearms" end } end
local modules = { ["GunsOfTien/GoMAttachments"] = GoM, ["WeaponSystems/Utils/UniversalAttachment"] = Universal }
local realRequire = require
function require(name)
    if name == "RVFMarz/Guns" then return dofile(MOD .. "RVFMarz/Guns.lua") end
    return modules[name]
end
dofile(MOD .. "RVFMarz_SideRails.lua")
require = realRequire

local function has(list, value) for _, v in ipairs(list or {}) do if v == value then return true end end return false end
local function lineFor(gun, part)
    for _, l in ipairs(GoM.LINES[gun] or {}) do if l[1] == part then return l end end
end
G.check(has(GoM.MOUNT_ADD["MarzGuns.Picatinny_Rail_Down"], "Base.GFF_AK112"), "the AK-112 takes Marz's bottom rail")
G.check(has(GoM.MOUNT_ADD["MarzGuns.MKC_Foregrip"], "Base.GFF_AK112"), "and its foregrips")
G.check(has(GoM.MOUNT_ADD["MarzGuns.SR7_Light"], "Base.GFF_FNFAL"), "the FAL takes Marz's weapon lights")
G.check(has(GoM.MOUNT_ADD["MarzGuns.LRX-7_Laser"], "Base.GFF_XL70E3"), "the XL70E3 takes Marz's rifle lasers")
G.same(lineFor("Base.GFF_R91", "MarzGuns.AimRight_Laser")[3], "laser_right", "a laser is drawn on the right rail's laser point")
G.same(lineFor("Base.GFF_R91", "MarzGuns.Bipod_Deployed")[2], "MarzGuns.Bipod_Deployed", "a part draws its own model")
G.check(has(GoM.MOUNT_ADD["MarzGuns.Bipod_Folded"], "Base.GFF_SniperRifle"), "the sniper rifle takes a bipod")
G.check(not has(GoM.MOUNT_ADD["MarzGuns.Stub_Foregrip"], "Base.GFF_SniperRifle"), "but no foregrip")
G.check(not has(GoM.MOUNT_ADD["MarzGuns.SR7_Light"], "Base.GFF_SniperRifle"), "and no light")
G.same(GoM.POINTS["Base.FALNoMag"].light_left[1], 0.0213, "both models of a gun get its points")
G.check(GoM.LINES["ServiceRifle.ServiceRifle"] == nil, "a gun whose mod is off is left alone")
G.same(table.concat(registered["Base.GFF_AK112"], " "), "MarzGuns.Picatinny_Rail_Up MarzGuns.Picatinny_Rail_Down MarzGuns.Picatinny_Rail_Left MarzGuns.Picatinny_Rail_Right",
    "Marz's universal rail turns into any of the gun's four")
G.same(table.concat(registered["Base.GFF_SniperRifle"], " "), "MarzGuns.Picatinny_Rail_Down", "or only the bottom one")
G.same(GoM.applied, 1, "Guns of Tien applies the tables once more")
G.same(G.logged("[RVFMarz] rifles given Guns of Marz side and bottom rails: 6"), 1, "the count is logged")
G.finish()
