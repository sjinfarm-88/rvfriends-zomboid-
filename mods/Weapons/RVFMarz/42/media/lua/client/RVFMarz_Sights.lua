-- Rear and front sights measured on models Recoil & ADS can't read well, through its mod API. Handguns stay out: it
-- only turns their upside-down models the right way up while it measures the sights itself.
if type(PVADS) ~= "table" or not PVADS.RegisterWeaponProfile then return end
local Sights = require("RVFMarz/Sights")

local registered = 0
for fullType, sight in pairs(Sights) do
    local existing = PVADS.Weapons and PVADS.Weapons[fullType]
    if getScriptManager():getItem(fullType) and not (existing and (existing.rear or existing.front or existing.noIrons)) then
        PVADS.RegisterWeaponProfile(fullType, {
            family = sight.family,
            rear = sight.rear,
            front = sight.front,
            relief = sight.relief,
            noIrons = sight.noIrons,
        })
        registered = registered + 1
    end
end
if registered > 0 then print("[RVFMarz] sights set for " .. registered .. " guns") end
