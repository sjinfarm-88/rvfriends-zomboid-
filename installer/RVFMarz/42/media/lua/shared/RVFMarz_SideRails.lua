-- Guns of Marz's bottom, left and right rails on the rifles other mods made, with the foregrips, bipods, lights and
-- lasers Marz's rifles take on them, each drawn at a point measured on the gun's handguard (Guns.SIDE_RAILS).
local okTien, GoMAttachments = pcall(require, "GunsOfTien/GoMAttachments")
if not okTien or type(GoMAttachments) ~= "table" or type(GoMAttachments.MOUNT_ADD) ~= "table" then return end
local okUniversal, Universal = pcall(require, "WeaponSystems/Utils/UniversalAttachment")
pcall(require, "MarzWeapons/Registries/UniversalAttachments")
local Guns = require("RVFMarz/Guns")

local function addPart(gun, lines, part, point)
    GoMAttachments.MOUNT_ADD[part] = GoMAttachments.MOUNT_ADD[part] or {}
    table.insert(GoMAttachments.MOUNT_ADD[part], gun)
    lines[#lines + 1] = { part, part, point }
end

local added = 0
for gun, points in pairs(Guns.SIDE_RAILS) do
    local muzzle = Guns.MUZZLES[gun]
    if muzzle and Guns.modActive(gun) then
        local lines = GoMAttachments.LINES[gun] or {}
        GoMAttachments.LINES[gun] = lines
        for point, offset in pairs(points) do
            for _, part in ipairs(Guns.SIDE_PARTS[point]) do addPart(gun, lines, part, point) end
            for _, model in ipairs(muzzle.models) do
                GoMAttachments.POINTS[model] = GoMAttachments.POINTS[model] or {}
                GoMAttachments.POINTS[model][point] = offset
            end
        end
        if okUniversal and type(Universal) == "table" and Universal.RegisterWeapon then
            Universal.RegisterWeapon(gun, { ["MarzGuns.Picatinny_Rail"] = Guns.railSides(gun) })
        end
        added = added + 1
    end
end
if type(GoMAttachments.apply) == "function" then pcall(GoMAttachments.apply) end
print("[RVFMarz] rifles given Guns of Marz side and bottom rails: " .. added)
