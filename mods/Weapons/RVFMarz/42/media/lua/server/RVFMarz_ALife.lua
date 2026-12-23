-- A-Life - Guns of Marz Loadouts swaps only the game's own guns; A-Life's own guns get Marz pools here too.
local okReplacer, Replacer = pcall(require, "MarzWeapons/OnCreate/VanillaReplacerTable")
local Guns = require("RVFMarz/Guns")

local function rangedOnly(candidates)
    local pool, seen = {}, {}
    for _, fullType in ipairs(candidates) do
        local script = getScriptManager():getItem(fullType)
        if script and script:isRanged() and not seen[fullType] then
            seen[fullType] = true
            pool[#pool + 1] = fullType
        end
    end
    table.sort(pool)
    return pool
end

local function sameAsGamesGun(vanillaGun)
    local map = okReplacer and type(Replacer) == "table" and Replacer.VanillaWeaponMap
    local firstGroup = map and map[vanillaGun] and map[vanillaGun][1] and map[vanillaGun][1][1]
    return firstGroup and firstGroup.items or {}
end

local function fillPools()
    if type(ALifeGunsOfMarz) ~= "table" or type(ALifeGunsOfMarz.pools) ~= "table" then return end
    local filled = 0
    for npcGun, source in pairs(Guns.NPC_POOLS) do
        local pool = rangedOnly(source.guns or sameAsGamesGun(source.sameAs))
        if #pool > 0 then
            ALifeGunsOfMarz.pools[npcGun] = pool
            filled = filled + 1
        end
    end
    print("[RVFMarz] A-Life guns given Guns of Marz pools: " .. filled)
end

Events.OnInitGlobalModData.Add(fillPools)
Events.OnGameStart.Add(fillPools)
