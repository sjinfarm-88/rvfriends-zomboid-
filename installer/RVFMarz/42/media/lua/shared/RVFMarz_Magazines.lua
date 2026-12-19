-- Guns of Marz swaps the game's own magazines for its own as they spawn, so a gun that only takes a game magazine
-- never finds a spare. Each such gun joins a Gunworks magazine profile holding both.
local okMagazine, Magazine = pcall(require, "WeaponSystems/Utils/Magazine")
local okReplacer, Replacer = pcall(require, "MarzWeapons/OnCreate/VanillaReplacerTable")
if not okMagazine or type(Magazine) ~= "table" or not Magazine.RegisterMagazineProfile then return end
if not okReplacer or type(Replacer) ~= "table" or type(Replacer.VanillaMagazineMap) ~= "table" then return end
local Guns = require("RVFMarz/Guns")

local function withModule(name)
    if not name or name == "" then return nil end
    if string.find(name, ".", 1, true) then return name end
    return "Base." .. name
end

local function marzSwapsFor(gameMagazine)
    local entry = Replacer.VanillaMagazineMap[gameMagazine]
    local firstGroup = entry and entry[1] and entry[1][1]
    return firstGroup and firstGroup.items
end

local function bridgeGameMagazines()
    local bridged = 0
    local all = getScriptManager():getAllItems()
    for i = 0, all:size() - 1 do
        local script = all:get(i)
        local fullType = script:getFullName()
        if Guns.isCandidate(script) and script:getAmmoType() and not Magazine.WeaponMagazineProfile[fullType] then
            local gun = instanceItem(fullType)
            local gameMagazine = gun and gun.getMagazineType and withModule(gun:getMagazineType())
            local swaps = gameMagazine and marzSwapsFor(gameMagazine)
            if swaps then
                local profile = "RVFMarz " .. gameMagazine
                local magazines = {}
                for _, marzMagazine in ipairs(swaps) do magazines[#magazines + 1] = marzMagazine end
                magazines[#magazines + 1] = gameMagazine
                Magazine.RegisterMagazineProfile(profile, magazines)
                Magazine.RegisterWeaponWithProfile(profile, fullType)
                bridged = bridged + 1
            end
        end
    end
    if bridged > 0 then print("[RVFMarz] guns that now take Guns of Marz magazines: " .. bridged) end
end

Events.OnInitGlobalModData.Add(bridgeGameMagazines)
Events.OnGameStart.Add(bridgeGameMagazines)
