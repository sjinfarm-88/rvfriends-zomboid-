-- Guns of Marz gun kits only hold plain rounds, so special loads were never found. One box in six of a kit's plain
-- rounds is now a special load of the same calibre from Guns of Marz or Guns of Tien.
local okCore, ItemSpawnCore = pcall(require, "SpawnerSystems/ItemSpawnCore")
if not okCore or type(ItemSpawnCore) ~= "table" or type(ItemSpawnCore.splitNewItems) ~= "function" then return end

local ONE_BOX_IN = 6
local MODULES = { MarzGuns = true, GunsOfTien = true }
local PLAIN_SHELLS = { Buckshot = true, Slug = true }
local NOT_ROUNDS = { ["40mm"] = true }

local specialLoads
local function findSpecialLoads()
    specialLoads = {}
    local scripts = getScriptManager():getAllItems()
    for i = 0, scripts:size() - 1 do
        local fullType = scripts:get(i):getFullName()
        local module, calibre, load = fullType:match("^(%w+)%.(%w+)_Box_(%w+)$")
        if module and MODULES[module] and not PLAIN_SHELLS[load] and not NOT_ROUNDS[calibre] then
            specialLoads[calibre] = specialLoads[calibre] or {}
            table.insert(specialLoads[calibre], fullType)
        end
    end
end

local function plainCalibre(fullType)
    local module, calibre, load = fullType:match("^(%w+)%.(%w+)_Box_?(%w*)$")
    if module and MODULES[module] and (load == "" or PLAIN_SHELLS[load]) then return calibre end
end

local function mixInSpecialLoads(items)
    for i, item in ipairs(items) do
        local calibre = item and item.getFullType and plainCalibre(item:getFullType())
        local loads = calibre and specialLoads[calibre]
        if loads and ZombRand(ONE_BOX_IN) == 0 then
            local special = instanceItem(loads[ZombRand(#loads) + 1])
            if special then items[i] = special end
        end
    end
end

local splitNewItems = ItemSpawnCore.splitNewItems
ItemSpawnCore.splitNewItems = function(newItems, bonusItems)
    local first, bonus = splitNewItems(newItems, bonusItems)
    if type(bonus) == "table" then
        if not specialLoads then findSpecialLoads() end
        mixInSpecialLoads(bonus)
    end
    return first, bonus
end
