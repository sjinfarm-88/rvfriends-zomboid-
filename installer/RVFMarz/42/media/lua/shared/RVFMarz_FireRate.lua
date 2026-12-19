-- Gunworks gives real auto, burst and one-shot-per-click only to guns with a registered fire rate.
local okRate, RateOfFire = pcall(require, "WeaponSystems/Utils/RateOfFire")
local okAmmo, Ammo = pcall(require, "WeaponSystems/Utils/Ammo")
if not okRate or type(RateOfFire) ~= "table" or not okAmmo or type(Ammo) ~= "table" then return end
pcall(require, "MarzWeapons/Registries/RPM")
local Guns = require("RVFMarz/Guns")

local function copyOf(profile)
    local copy = {}
    for key, value in pairs(profile) do copy[key] = value end
    return copy
end

local twinned = 0
for fullType, twin in pairs(Guns.FIRE_RATE_TWINS) do
    local twinProfile = RateOfFire.WeaponProfiles[twin]
    if twinProfile and not RateOfFire.WeaponProfiles[fullType] and getScriptManager():getItem(fullType) then
        RateOfFire.RegisterWeapon(fullType, copyOf(twinProfile))
        twinned = twinned + 1
    end
end
print("[RVFMarz] fire rates copied from Guns of Marz twins: " .. twinned)

local function firesMoreThanSingle(gun)
    local mode = gun:getFireMode()
    if mode == "Auto" or mode == "Burst" then return true end
    local modes = gun.getFireModePossibilities and gun:getFireModePossibilities()
    if modes and modes.size then
        for i = 0, modes:size() - 1 do
            local each = modes:get(i)
            if each == "Auto" or each == "Burst" then return true end
        end
    end
    return false
end

local function registerSingleShotGuns()
    local given, unknownAutomatic = 0, {}
    local all = getScriptManager():getAllItems()
    for i = 0, all:size() - 1 do
        local script = all:get(i)
        local fullType = script:getFullName()
        if Guns.isCandidate(script) and not RateOfFire.WeaponProfiles[fullType] then
            local family = Ammo.ItemAmmoFamily[fullType]
            local gun = family and instanceItem(fullType)
            if gun and gun.getFireMode then
                if firesMoreThanSingle(gun) then
                    unknownAutomatic[#unknownAutomatic + 1] = fullType
                else
                    RateOfFire.RegisterWeapon(fullType, { rpm = 600, enableSpread = family ~= "12Gauge" })
                    given = given + 1
                end
            end
        end
    end
    if given > 0 then print("[RVFMarz] single-shot guns given Guns of Marz's 600 rpm: " .. given) end
    if given > 0 and #unknownAutomatic > 0 then
        print("[RVFMarz] automatic guns with no fire rate yet: " .. table.concat(unknownAutomatic, ", "))
    end
end

Events.OnInitGlobalModData.Add(registerSingleShotGuns)
Events.OnGameStart.Add(registerSingleShotGuns)
