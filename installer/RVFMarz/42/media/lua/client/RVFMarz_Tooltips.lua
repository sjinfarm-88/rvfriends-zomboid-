-- Guns of Marz draws an "Information" block under any item with lines in its tooltipsPergun table; every other
-- gun and its magazines get lines in the same style, read from the item scripts and the Gunworks registries.
local okTable, MarzTooltips = pcall(require, "MarzWeapons/ItemTooltipsTable")
if not okTable or type(MarzTooltips) ~= "table" or type(MarzTooltips.tooltipsPergun) ~= "table" then return end

local okAmmo, Ammo = pcall(require, "WeaponSystems/Utils/Ammo")
if not okAmmo or type(Ammo) ~= "table" then Ammo = nil end
local okBayonet, Bayonet = pcall(require, "WeaponSystems/Utils/Bayonet")
if not okBayonet or type(Bayonet) ~= "table" then Bayonet = nil end
local Guns = require("RVFMarz/Guns")

local lines = MarzTooltips.tooltipsPergun

local GUN_MODULES_WITH_OWN_LINES = { MarzGuns = true, GunsOfTien = true, GunsOfTienPost93 = true }
local ROUND_WORDS = { " Rounds?$", " Bullets?$", " Cartridges?$", " Ammo$" }

local function displayName(fullType)
    local script = ScriptManager.instance:getItem(fullType)
    return script and script:getDisplayName() or fullType
end

local function sortedKeys(set)
    local list = {}
    for key in pairs(set) do list[#list + 1] = key end
    table.sort(list)
    return list
end

local function usesLineOf(fullType)
    for _, line in ipairs(lines[fullType] or {}) do
        if type(line) == "string" and line:find("^Uses ") then return (line:gsub("%.$", "")) end
    end
    return nil
end

local function usesLinePerFamily()
    if not Ammo then return {} end
    local counts = {}
    for fullType, family in pairs(Ammo.ItemAmmoFamily) do
        local line = usesLineOf(fullType)
        if line then
            counts[family] = counts[family] or {}
            counts[family][line] = (counts[family][line] or 0) + 1
        end
    end
    local best = {}
    for family, perLine in pairs(counts) do
        local top = 0
        for _, line in ipairs(sortedKeys(perLine)) do
            if perLine[line] > top then best[family], top = line, perLine[line] end
        end
    end
    return best
end

local function familyOf(gun, magazine, round)
    if not Ammo then return nil end
    local family = Ammo.ItemAmmoFamily[gun] or (magazine and Ammo.ItemAmmoFamily[magazine])
    if family then return family end
    local _, roundFamily = Ammo.FindBulletEntry(round)
    return roundFamily
end

local function roundsLine(round, family, familyLines)
    if family and familyLines[family] then return familyLines[family] end
    local name = displayName(round)
    for _, word in ipairs(ROUND_WORDS) do
        local cut = name:gsub(word, "")
        if cut ~= name then return "Uses " .. cut .. " rounds" end
    end
    local isCalibre = name:find("^%.?%d") ~= nil
    return "Uses " .. name .. (isCalibre and " rounds" or "")
end

local function isRetired(script)
    return script:getObsolete() or script:getDisplayName():find("Do Not Use") ~= nil
end

local function hasTranslatedPartType(part)
    local partType = part:getPartType()
    if not partType then return false end
    local key = "Tooltip_weapon_" .. partType
    return getText(key) ~= key
end

local function attachmentsPerGun(guns)
    local perGun = {}
    local all = getScriptManager():getAllItems()
    for i = 0, all:size() - 1 do
        local script = all:get(i)
        if script:isItemType(ItemType.WEAPON_PART) and not isRetired(script) then
            local part = Guns.sample(script:getFullName())
            local mountOn = part and part:getMountOn()
            if mountOn and hasTranslatedPartType(part) then
                for j = 0, mountOn:size() - 1 do
                    local gun = mountOn:get(j)
                    if guns[gun] then
                        perGun[gun] = perGun[gun] or {}
                        perGun[gun][script:getDisplayName()] = true
                    end
                end
            end
        end
    end
    return perGun
end

local function gunsWithoutLines()
    local guns = {}
    local all = getScriptManager():getAllItems()
    for i = 0, all:size() - 1 do
        local script = all:get(i)
        local fullType = script:getFullName()
        if script:isRanged() and not lines[fullType] and not GUN_MODULES_WITH_OWN_LINES[script:getModuleName()] then
            local gun = Guns.sample(fullType)
            local ammoType = gun and gun.getAmmoType and gun:getAmmoType()
            if ammoType then
                local magazine = gun:getMagazineType()
                guns[fullType] = {
                    round = ammoType:getItemKey(),
                    magazine = magazine ~= "" and magazine or nil,
                }
            end
        end
    end
    return guns
end

local function build()
    local guns = gunsWithoutLines()
    local familyLines = usesLinePerFamily()
    local attachments = attachmentsPerGun(guns)
    local magazines = {}

    for gun, info in pairs(guns) do
        local uses = roundsLine(info.round, familyOf(gun, info.magazine, info.round), familyLines)
        local entry = { uses }
        local names = sortedKeys(attachments[gun] or {})
        if #names > 0 then entry[#entry + 1] = "Compatible Attachments: " .. table.concat(names, ", ") end
        if Bayonet and Bayonet.BayonetMountableWeapons[gun] then entry[#entry + 1] = "Can attach a bayonet" end
        lines[gun] = entry

        if info.magazine and not lines[info.magazine] then
            magazines[info.magazine] = magazines[info.magazine] or { uses = uses, fits = {} }
            magazines[info.magazine].fits[displayName(gun)] = true
        end
    end

    for magazine, info in pairs(magazines) do
        lines[magazine] = { info.uses, "Fits: " .. table.concat(sortedKeys(info.fits), ", ") }
    end
    print("[RVFMarz] Information lines added for guns: " .. #sortedKeys(guns))
end

Events.OnGameStart.Add(build)
