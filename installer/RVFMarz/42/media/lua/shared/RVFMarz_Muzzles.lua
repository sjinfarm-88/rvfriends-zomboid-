-- Each gun takes the muzzle mount of its calibre and every device and suppressor Guns of Marz and Guns of Tien fit on
-- its Marz twin with that mount, drawn at the front of its own barrel (Guns.MUZZLES).
local okTien, GoMAttachments = pcall(require, "GunsOfTien/GoMAttachments")
if not okTien or type(GoMAttachments) ~= "table" or type(GoMAttachments.MOUNT_ADD) ~= "table" then return end
local okDevices, DEVICES = pcall(require, "GunsOfTien/MuzzleDevicesTable")
local okKinds, KINDS = pcall(require, "GunsOfTien/MuzzleDeviceKinds")
if not okDevices or type(DEVICES) ~= "table" or not okKinds or type(KINDS) ~= "table" then return end
local Guns = require("RVFMarz/Guns")

local function contains(list, value)
    for _, each in ipairs(list or {}) do
        if each == value then return true end
    end
    return false
end

local function partsFor(entry)
    local parts = { { entry.mount, Guns.MOUNT_MODELS[entry.mount] or KINDS.shortMount } }
    for _, part in ipairs(Guns.MOUNT_PARTS[entry.mount] or {}) do
        if not (entry.noCans and Guns.CANS[part]) then parts[#parts + 1] = { part, part } end
    end
    for device, d in pairs(DEVICES) do
        if not d.replacedBy and contains(d.guns, entry.twin) and contains(d.mounts, entry.mount)
            and not (entry.noCans and d.can) then
            parts[#parts + 1] = { device, d.models and d.models[entry.twin] or device }
        end
    end
    return parts
end

local function modActive(gun)
    for prefix, mod in pairs(Guns.MUZZLE_MODS) do
        if gun:sub(1, #prefix) == prefix then return getActivatedMods():contains(mod) end
    end
    return false
end

local added = 0
for gun, entry in pairs(Guns.MUZZLES) do
    if modActive(gun) then
        local lines = GoMAttachments.LINES[gun] or {}
        GoMAttachments.LINES[gun] = lines
        for _, part in ipairs(partsFor(entry)) do
            GoMAttachments.MOUNT_ADD[part[1]] = GoMAttachments.MOUNT_ADD[part[1]] or {}
            table.insert(GoMAttachments.MOUNT_ADD[part[1]], gun)
            lines[#lines + 1] = { part[1], part[2], "canon" }
        end
        for _, model in ipairs(entry.models) do
            GoMAttachments.POINTS[model] = GoMAttachments.POINTS[model] or {}
            GoMAttachments.POINTS[model].canon = entry.canon
        end
        added = added + 1
    end
end
if type(GoMAttachments.apply) == "function" then pcall(GoMAttachments.apply) end
print("[RVFMarz] guns given their calibre's muzzle devices: " .. added)
