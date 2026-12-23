-- Guns that other mods put straight into loot lists spawn instead as kits through Guns of Marz's spawners,
-- so Marz's Loot Multiplier and Guns of Tien's loot options treat them like Marz's own guns.
require("Items/ProceduralDistributions")

local okTable, spawnerTable = pcall(require, "MarzWeapons/OnCreate/ItemSpawnerTable")
local spawnerMap = okTable and type(spawnerTable) == "table" and spawnerTable.ItemSpawnerMap
if not spawnerMap then return end
local Guns = require("RVFMarz/Guns")

local function exists(fullType)
    return getScriptManager():getItem(fullType) ~= nil
end

local kitGuns = {}
for _, kit in ipairs(Guns.KITS) do
    for _, gun in ipairs(kit.guns) do kitGuns[gun] = true end
end

local function buildKit(kit)
    local guns = {}
    for _, gun in ipairs(kit.guns) do
        if exists(gun) then guns[#guns + 1] = gun end
    end
    if #guns == 0 then return nil end
    local built = { { items = guns, maxAmountChance = 1 } }
    for _, extra in ipairs(kit.with) do
        if exists(extra[1]) then
            built[#built + 1] = { items = { extra[1] }, minAmountChance = extra[2], maxAmountChance = extra[3] }
        end
    end
    return built
end

local addedKits = {}

local function removeKits()
    for i = #addedKits, 1, -1 do
        local list, kit = addedKits[i][1], addedKits[i][2]
        for j = #list, 1, -1 do
            if list[j] == kit then table.remove(list, j) break end
        end
    end
    addedKits = {}
end

local function addKits()
    removeKits()
    for _, kit in ipairs(Guns.KITS) do
        local built = buildKit(kit)
        if built then
            for _, spawner in ipairs(kit.spawners) do
                local list = spawnerMap["MarzGuns." .. spawner]
                if list then
                    list[#list + 1] = built
                    addedKits[#addedKits + 1] = { list, built }
                end
            end
        end
    end
end

local function withoutKitGuns(items)
    local kept, removed = {}, 0
    for i = 1, #items - 1, 2 do
        if type(items[i]) == "string" and kitGuns[items[i]] then
            removed = removed + 1
        else
            kept[#kept + 1] = items[i]
            kept[#kept + 1] = items[i + 1]
        end
    end
    return kept, removed
end

local function moveLoot()
    local removed = 0
    for _, list in pairs(ProceduralDistributions.list) do
        if type(list) == "table" and type(list.items) == "table" then
            local kept, count = withoutKitGuns(list.items)
            if count > 0 then
                list.items = kept
                removed = removed + count
            end
        end
    end
    addKits()
    print("[RVFMarz] " .. removed .. " loose gun entries moved into " .. #addedKits .. " Guns of Marz spawner kits")
end

Events.OnPreDistributionMerge.Add(removeKits)
Events.OnPostDistributionMerge.Add(moveLoot)
