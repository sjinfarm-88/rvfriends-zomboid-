if isClient() then return end
require "RVFLimbs/Slots"
require "RVFLimbs/Dress"

local L = RVFLimbs
local B = RVFBody
local S = {}
L.Server = S

local due = false

function S.players()
    local out = {}
    if not isServer() then
        for i = 0, getNumActivePlayers() - 1 do table.insert(out, getSpecificPlayer(i)) end
        return out
    end
    local list = getOnlinePlayers()
    for i = 0, (list and list:size() or 0) - 1 do table.insert(out, list:get(i)) end
    return out
end

local function takeOff(player, item)
    local location = item:getBodyLocation()
    local container = item:getContainer() or player:getInventory()
    player:removeWornItem(item, false)
    container:Remove(item)
    if isServer() then
        sendRemoveItemFromContainer(container, item)
        sendClothing(player, location, nil)
    end
end

local function putOn(player, fullType)
    local item = instanceItem(fullType)
    if not item then return false end
    local inventory = player:getInventory()
    inventory:AddItem(item)
    if isServer() then sendAddItemToContainer(inventory, item) end
    player:setWornItem(item:getBodyLocation(), item, false)
    return true
end

local function wornPieces(player)
    local out, worn = {}, player:getWornItems()
    for i = 0, worn:size() - 1 do
        local item = worn:getItemByIndex(i)
        if item and L.isWorn(item:getFullType()) then out[#out + 1] = item end
    end
    return out
end

-- Pieces in a bag instead of on a body: taken along from a corpse, or left by a change of clothes that crossed ours.
function S.sweep(player)
    local loose = player:getInventory():getAllEvalRecurse(function(item)
        return L.isWorn(item:getFullType()) and not player:isEquippedClothing(item)
    end)
    for i = 0, loose:size() - 1 do
        local item = loose:get(i)
        local container = item:getContainer()
        container:Remove(item)
        if isServer() then sendRemoveItemFromContainer(container, item) end
    end
end

function S.dress(player)
    local record = player and not player:isDead() and B.Server.record(player)
    if not record or record.dead then return end
    local want, changed = {}, false
    for _, fullType in pairs(L.wanted(record, L.coveredPieces(player:getWornItems()), L.state(player).high)) do
        if L.exists(fullType) then want[fullType] = true end
    end
    for _, item in ipairs(wornPieces(player)) do
        local fullType = item:getFullType()
        if not want[fullType] then
            takeOff(player, item)
            changed = true
        end
        want[fullType] = nil
    end
    S.sweep(player)
    for fullType in pairs(want) do
        changed = putOn(player, fullType) or changed
    end
    if changed and not isServer() then
        player:resetModelNextFrame()
        triggerEvent("OnClothingUpdated", player)
    end
end

local function dressAll()
    due = false
    for _, player in ipairs(S.players()) do S.dress(player) end
end

local function dressSoon() due = true end

B.onSlotChange(dressSoon)
Events.OnTick.Add(function() if due then dressAll() end end)
Events.EveryOneMinute.Add(dressSoon)
if isServer() then
    Events.OnClientCommand.Add(function(module, command)
        if module == L.MODULE and command == "clothes" then dressSoon() end
    end)
else
    Events.OnClothingUpdated.Add(dressSoon)
end

print("[RVFLimbs] " .. getModInfoByID("RVFLimbs"):getModVersion() .. " ready")

return S
