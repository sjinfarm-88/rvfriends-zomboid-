local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/shared/"

local GoM = { MOUNT_ADD = {}, LINES = {}, POINTS = {}, applied = 0 }
function GoM.apply() GoM.applied = GoM.applied + 1 end
local DEVICES = {
    ["GunsOfTien.TS45_Suppressor"] = { can = true, mounts = { "MarzGuns.45_Muzzle_Mount_Device" }, guns = { "MarzGuns.M1911" } },
    ["GunsOfTien.TB45_Muzzle_Brake"] = { mounts = { "MarzGuns.45_Muzzle_Mount_Device", "GunsOfTien.44_Muzzle_Mount_Device" },
        guns = { "MarzGuns.M1911", "MarzGuns.SW629" }, models = { ["MarzGuns.SW629"] = "GunsOfTien.TB45_Muzzle_Brake_44M" } },
    ["GunsOfTien.Clark_Compensator_45"] = { replacedBy = "GunsOfTien.Clark_Compensator", mounts = { "MarzGuns.45_Muzzle_Mount_Device" }, guns = { "MarzGuns.M1911" } },
}
local Guns = {
    MUZZLES = {
        ["Base.GFF_10mmPistol"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.M1911", canon = { 0, 0.15, -0.02 }, models = { "Base.10mmPistol", "Base.10mmPistolNoMag" } },
        ["Base.GFF_SAA"] = { mount = "GunsOfTien.44_Muzzle_Mount_Device", twin = "MarzGuns.SW629", canon = { 0, 0.22, -0.03 }, models = { "Base.SAA" }, noCans = true },
        ["Other.Gun"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.M1911", canon = { 0, 0.1, 0 }, models = { "Other.Gun" } },
    },
    MUZZLE_MODS = { ["Base.GFF_"] = "goldsfalloutfirearms", ["Other."] = "OtherMod" },
    MOUNT_PARTS = { ["MarzGuns.45_Muzzle_Mount_Device"] = { "MarzGuns.P45_Suppressor" } },
    CANS = { ["MarzGuns.P45_Suppressor"] = true },
    MOUNT_MODELS = { ["MarzGuns.45_Muzzle_Mount_Device"] = "MarzGuns.Muzzle_Mount_Device" },
}
local RealGuns = dofile(MOD .. "RVFMarz/Guns.lua")
Guns.modActive, Guns.applyAttachments = RealGuns.modActive, RealGuns.applyAttachments
local modules = { ["GunsOfTien/GoMAttachments"] = GoM, ["GunsOfTien/MuzzleDevicesTable"] = DEVICES,
    ["GunsOfTien/MuzzleDeviceKinds"] = { shortMount = "GunsOfTien.Muzzle_Mount_Device_Short" }, ["RVFMarz/Guns"] = Guns }
function getActivatedMods() return { contains = function(_, id) return id == "goldsfalloutfirearms" end } end
function require(name) return modules[name] end
dofile(MOD .. "RVFMarz_Muzzles.lua")

local function has(list, value) for _, v in ipairs(list or {}) do if v == value then return true end end return false end
local function lineFor(gun, part)
    for _, l in ipairs(GoM.LINES[gun] or {}) do if l[1] == part then return l end end
end
G.check(has(GoM.MOUNT_ADD["MarzGuns.45_Muzzle_Mount_Device"], "Base.GFF_10mmPistol"), "the 10mm pistol takes the .45 mount")
G.check(has(GoM.MOUNT_ADD["MarzGuns.P45_Suppressor"], "Base.GFF_10mmPistol"), "and Marz's .45 suppressor")
G.check(has(GoM.MOUNT_ADD["GunsOfTien.TS45_Suppressor"], "Base.GFF_10mmPistol"), "and Tien's suppressor its twin takes")
G.check(not has(GoM.MOUNT_ADD["GunsOfTien.Clark_Compensator_45"], "Base.GFF_10mmPistol"), "a replaced Tien part is left out")
G.same(lineFor("Base.GFF_10mmPistol", "MarzGuns.45_Muzzle_Mount_Device")[2], "MarzGuns.Muzzle_Mount_Device", "the Marz mount draws Marz's mount model")
G.same(lineFor("Base.GFF_10mmPistol", "MarzGuns.45_Muzzle_Mount_Device")[3], "canon", "on the canon point")
G.check(not has(GoM.MOUNT_ADD["GunsOfTien.TS45_Suppressor"], "Base.GFF_SAA"), "a revolver takes no suppressor")
G.same(lineFor("Base.GFF_SAA", "GunsOfTien.TB45_Muzzle_Brake")[2], "GunsOfTien.TB45_Muzzle_Brake_44M", "a device draws its twin's calibre model")
G.same(lineFor("Base.GFF_SAA", "GunsOfTien.44_Muzzle_Mount_Device")[2], "GunsOfTien.Muzzle_Mount_Device_Short", "a Tien mount draws Tien's short mount")
G.same(GoM.POINTS["Base.10mmPistolNoMag"].canon[2], 0.15, "both models of a gun get its canon point")
G.check(GoM.LINES["Other.Gun"] == nil, "a gun whose mod is off is left alone")
G.same(GoM.applied, 1, "Guns of Tien applies the tables once more")
G.same(G.logged("[RVFMarz] guns given their calibre's muzzle devices: 2"), 1, "the count is logged")
local Real = dofile(MOD .. "RVFMarz/Guns.lua")
local function gated(gun) for prefix in pairs(Real.MUZZLE_MODS) do if gun:sub(1, #prefix) == prefix then return true end end end
for gun in pairs(Real.MUZZLES) do G.check(gated(gun), gun .. " belongs to a mod in Guns.MUZZLE_MODS") end
G.check(Real.MUZZLES["Base.PRPGE_MythicPhantom"] and gated("Base.PRPGE_MythicPhantom"), "the RPG Expanded mythic guns are covered")
local made = 0
function instanceItem(fullType) made = made + 1 return { fullType = fullType } end
G.check(RealGuns.sample("Base.Pistol") == RealGuns.sample("Base.Pistol") and made == 1, "a gun is made once for every file that reads it")
function instanceItem() made = made + 1 return nil end
G.check(RealGuns.sample("Base.Gone") == nil and RealGuns.sample("Base.Gone") == nil and made == 2, "a missing item is tried once")
RealGuns.applyAttachments({ apply = function() error("broken table") end }, "never printed: ", 3)
G.same(G.logged("never printed"), 0, "a failed Guns of Tien apply prints no success line")
G.same(G.logged("Guns of Tien could not apply the attachment tables"), 1, "and says what failed")
G.finish()
