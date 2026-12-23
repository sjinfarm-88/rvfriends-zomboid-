local LootTables = require("RVFGuns/LootTables")
local Places = require("RVFGuns/Places")

local LootSwap = {}

local SLOTS_PER_GUN = 25

local function fullName(item)
    return item:find(".", 1, true) and item or "Base." .. item
end

local function boxOf(gun)
    return gun.calibre and "RVFGuns.Box_" .. gun.calibre or gun.ammo .. "Box"
end

local function cartonOf(gun)
    return gun.calibre and "RVFGuns.Carton_" .. gun.calibre or gun.ammo .. "Carton"
end

local function installedGuns()
    local guns = {}
    for id, gun in pairs(LootTables.guns) do
        if ScriptManager.instance:getItem(gun.item) then guns[id] = gun end
    end
    return guns
end

local function add(weights, key, weight)
    if key then weights[key] = (weights[key] or 0) + weight end
end

-- Shares the total out by the weights, or returns nil when none of the names has any.
local function shareOut(total, weights)
    local sum, shared = 0, {}
    for _, weight in pairs(weights) do sum = sum + weight end
    if sum == 0 then return nil end
    for name, weight in pairs(weights) do shared[name] = total * weight / sum end
    return shared
end

local function isEmpty(weights)
    for _ in pairs(weights) do return false end
    return true
end

local function gunShares(guns, place, kind)
    local weights = {}
    for id, share in pairs(LootTables.shares[place][kind] or {}) do
        if guns[id] then weights[guns[id].item] = share end
    end
    return weights
end

local function groups(guns)
    local groupOf = {}
    for _, gun in pairs(guns) do
        groupOf[gun.item] = gun.kind
        groupOf[boxOf(gun)] = "box"
        groupOf[cartonOf(gun)] = "carton"
        if gun.magazine then groupOf[gun.magazine] = "magazine" end
    end
    return groupOf
end

local function takeOut(items, groupOf)
    local kept, totals, taken = {}, {}, {}
    for i = 1, #items, 2 do
        local item, weight = items[i], items[i + 1]
        local group = groupOf[fullName(item)]
        if group then
            add(totals, group, weight)
            taken[group] = taken[group] or {}
            add(taken[group], fullName(item), weight)
        else
            table.insert(kept, item)
            table.insert(kept, weight)
        end
    end
    return kept, totals, taken
end

function LootSwap.swapList(items, place, guns)
    local kept, totals, taken = takeOut(items, groups(guns))
    local gunOf, wanted = {}, { box = {}, carton = {}, magazine = {} }
    for _, gun in pairs(guns) do gunOf[gun.item] = gun end

    local shared = {}
    for _, kind in ipairs({ "handgun", "rifle", "shotgun" }) do
        if totals[kind] then
            shared[kind] = shareOut(totals[kind], gunShares(guns, place, kind)) or taken[kind]
            for item, weight in pairs(shared[kind]) do
                add(wanted.box, boxOf(gunOf[item]), weight)
                add(wanted.carton, cartonOf(gunOf[item]), weight)
                add(wanted.magazine, gunOf[item].magazine, weight)
            end
        end
    end
    for group, weights in pairs(wanted) do
        if totals[group] then shared[group] = shareOut(totals[group], weights) or taken[group] end
    end

    for i = #items, 1, -1 do items[i] = nil end
    for _, value in ipairs(kept) do table.insert(items, value) end
    for _, weights in pairs(shared) do
        for item, weight in pairs(weights) do
            table.insert(items, item)
            table.insert(items, weight)
        end
    end
end

-- Whole slots that add up to the total, the biggest remainders first.
local function wholeSlots(total, weights)
    local slots, rest, left = {}, {}, total
    for item, amount in pairs(shareOut(total, weights)) do
        slots[item] = math.floor(amount)
        left = left - slots[item]
        table.insert(rest, { item = item, part = amount - slots[item] })
    end
    table.sort(rest, function(a, b)
        if a.part ~= b.part then return a.part > b.part end
        return a.item < b.item
    end)
    for i = 1, math.floor(left + 0.5) do slots[rest[i].item] = slots[rest[i].item] + 1 end
    return slots
end

-- A zombie's weapon is picked evenly from its list, so a gun's share is how often it stands there.
function LootSwap.swapZombieWeapons(definition, place, guns)
    if definition.rvfGunsSwapped then return end
    local groupOf, count, weapons = groups(guns), {}, {}
    for _, weapon in ipairs(definition.weapons) do
        local kind = groupOf[weapon]
        if kind and not isEmpty(gunShares(guns, place, kind)) then
            add(count, kind, SLOTS_PER_GUN)
        else
            for _ = 1, SLOTS_PER_GUN do table.insert(weapons, weapon) end
        end
    end
    for kind, total in pairs(count) do
        for item, slots in pairs(wholeSlots(total, gunShares(guns, place, kind))) do
            for _ = 1, slots do table.insert(weapons, item) end
        end
    end
    definition.weapons = weapons
    definition.rvfGunsSwapped = true
end

function LootSwap.addExtras(items, extras, guns)
    local _, totals = takeOut(items, groups(guns))
    local present = {}
    for i = 1, #items, 2 do present[items[i]] = true end
    for item, part in pairs(extras) do
        if not present[item] then
            table.insert(items, item)
            table.insert(items, (totals.rifle or 0) * part)
        end
    end
end

local function swapContainer(container, place, guns)
    if not container then return end
    if container.items then LootSwap.swapList(container.items, place, guns) end
    if container.junk and container.junk.items then LootSwap.swapList(container.junk.items, place, guns) end
end

function LootSwap.swapAll()
    local guns = installedGuns()
    for name, place in pairs(Places.ofList) do swapContainer(ProceduralDistributions.list[name], place, guns) end
    for name, extras in pairs(LootTables.extras) do
        local list = ProceduralDistributions.list[name]
        if list then LootSwap.addExtras(list.items, extras, guns) end
    end
    for name, place in pairs(LootTables.vehiclePlaces) do swapContainer(VehicleDistributions[name], place, guns) end
    for name, place in pairs(LootTables.zombiePlaces) do
        local definition = AttachedWeaponDefinitions[name]
        if definition then LootSwap.swapZombieWeapons(definition, place, guns) end
    end
end

return LootSwap
