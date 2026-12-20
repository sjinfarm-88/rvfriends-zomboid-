-- Each handgun takes its Guns of Marz twin's optic mount with the sights on it, and the twin's lasers and lights
-- under the barrel, drawn at points measured on its own model (Guns.PISTOL_MOUNTS).
local okTien, GoMAttachments = pcall(require, "GunsOfTien/GoMAttachments")
if not okTien or type(GoMAttachments) ~= "table" or type(GoMAttachments.MOUNT_ADD) ~= "table" then return end
local Guns = require("RVFMarz/Guns")

local function addPart(gun, lines, part, point)
    GoMAttachments.MOUNT_ADD[part] = GoMAttachments.MOUNT_ADD[part] or {}
    table.insert(GoMAttachments.MOUNT_ADD[part], gun)
    lines[#lines + 1] = { part, part, point }
end

local added = 0
for gun, entry in pairs(Guns.PISTOL_MOUNTS) do
    local muzzle = Guns.MUZZLES[gun]
    if muzzle and Guns.modActive(gun) then
        local lines = GoMAttachments.LINES[gun] or {}
        GoMAttachments.LINES[gun] = lines
        local points = { rail_up = { entry.mount } }
        for point, parts in pairs(Guns.PISTOL_PARTS[entry.mount]) do points[point] = parts end
        for point, parts in pairs(points) do
            if entry[point] then
                for _, part in ipairs(parts) do addPart(gun, lines, part, point) end
                for _, model in ipairs(muzzle.models) do
                    GoMAttachments.POINTS[model] = GoMAttachments.POINTS[model] or {}
                    GoMAttachments.POINTS[model][point] = entry[point]
                end
            end
        end
        added = added + 1
    end
end
if type(GoMAttachments.apply) == "function" then pcall(GoMAttachments.apply) end
print("[RVFMarz] handguns given Guns of Marz optic mounts, lasers and lights: " .. added)
