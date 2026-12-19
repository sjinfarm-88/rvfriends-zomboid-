-- Recoil & ADS can't measure these guns' meshes, so it aims them on a generic guess. Their rear and front sights,
-- measured on each model, go in through its mod API.
if type(PVADS) ~= "table" or not PVADS.RegisterWeaponProfile then return end
local Sights = require("RVFMarz/Sights")

local registered = 0
for fullType, sight in pairs(Sights) do
    local existing = PVADS.Weapons and PVADS.Weapons[fullType]
    if getScriptManager():getItem(fullType) and not (existing and (existing.rear or existing.front)) then
        PVADS.RegisterWeaponProfile(fullType, { family = sight.family, rear = sight.rear, front = sight.front })
        registered = registered + 1
    end
end
if registered > 0 then print("[RVFMarz] sights set for " .. registered .. " guns") end
