require "ISUI/ISInventoryPaneContextMenu"

local L = ItemBodyLocation
local ELVEN_HOOD = L.get(ResourceLocation.of("rvfbody:cloakhood"))
local GAME_HOODS = { L.SWEATER_HAT, L.JACKET_HAT, L.JACKET_HAT_BULKY }

local function isIn(location, list)
    for _, l in ipairs(list) do
        if location == l then return true end
    end
    return false
end

local switch = ISInventoryPaneContextMenu.onClothingItemExtra

local function lowerHoods(playerObj, locations)
    local worn = playerObj:getWornItems()
    for j = 0, worn:size() - 1 do
        local w = worn:get(j)
        if isIn(w:getLocation(), locations) then
            local item = w:getItem()
            local options = item:getClothingItemExtraOption()
            for i = 0, (options and options:size() or 0) - 1 do
                if options:get(i) == "DownHoodie" then
                    switch(item, moduleDotType(item:getModule(), item:getClothingItemExtra():get(i)), playerObj)
                end
            end
        end
    end
end

-- Only one hood is up at a time: raising or putting on the elven hood first lowers a hoodie's or coat's hood, and the other way round
local function makeRoomFor(item, playerObj)
    local location = item and item:IsClothing() and item:getBodyLocation()
    if location == ELVEN_HOOD then
        lowerHoods(playerObj, GAME_HOODS)
    elseif location and isIn(location, GAME_HOODS) then
        lowerHoods(playerObj, { ELVEN_HOOD })
    end
end

ISInventoryPaneContextMenu.onClothingItemExtra = function(item, extra, playerObj)
    makeRoomFor(ISInventoryPaneContextMenu.getItemInstance(extra), playerObj)
    return switch(item, extra, playerObj)
end

local wear = ISInventoryPaneContextMenu.wearItem

ISInventoryPaneContextMenu.wearItem = function(item, player)
    makeRoomFor(item, getSpecificPlayer(player))
    return wear(item, player)
end
