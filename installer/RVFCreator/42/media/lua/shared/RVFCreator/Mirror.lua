require "RVFCreator/Kit"

local K = RVFCreator.Kit
local Mi = {}
RVFCreator.Mirror = Mi

Mi.WAIT_MS = 4000
Mi.DYE_USE = 0.5

function Mi.enabled()
    return K.option("MirrorEdit", false) == true
end

function Mi.needsTools()
    return K.option("MirrorNeedsTools", false) == true
end

local function hasMirrorSprite(object)
    local sprite = object:getSprite()
    if sprite and sprite:getProperties() and sprite:getProperties():has("IsMirror") then return true end
    local attached = object:getAttachedAnimSprite()
    if not attached then return false end
    for i = 0, attached:size() - 1 do
        local s = attached:get(i):getParentSprite()
        if s and s:getProperties() and s:getProperties():has("IsMirror") then return true end
    end
    return false
end

function Mi.nearMirror(player)
    if player:getInventory():contains("Mirror") or player:getVehicle() ~= nil then return true end
    local here = player:getCurrentSquare()
    if not here then return false end
    for x = here:getX() - 1, here:getX() + 2 do
        for y = here:getY() - 1, here:getY() + 2 do
            local sq = getCell():getGridSquare(x, y, here:getZ())
            if sq and not sq:isWallTo(here) then
                local objects = sq:getObjects()
                for i = 0, objects:size() - 1 do
                    if hasMirrorSprite(objects:get(i)) then return true end
                end
            end
        end
    end
    return false
end

local function hasTag(player, tag, typeName)
    return player:getInventory():containsEvalRecurse(function(item)
        return (ItemTag[tag] and item:hasTag(ItemTag[tag])) or item:getType() == typeName
    end)
end

local function findDye(player)
    local found = nil
    player:getInventory():containsEvalRecurse(function(item)
        local fc = item:getFluidContainer()
        local fluid = fc and fc:getPrimaryFluid()
        if fluid ~= nil and tostring(fluid:getFluidTypeString()):find("^HairDye") ~= nil and fc:getAmount() >= Mi.DYE_USE then
            found = item
            return true
        end
        return false
    end)
    return found
end

local function hasDye(player)
    return findDye(player) ~= nil
end

function Mi.useDye(player)
    if not Mi.needsTools() then return false end
    local dye = findDye(player)
    if not dye then return false end
    local fc = dye:getFluidContainer()
    fc:adjustAmount(math.max(0, fc:getAmount() - Mi.DYE_USE))
    sendItemStats(dye)
    return true
end

function Mi.missing(player, change)
    if not Mi.needsTools() then return nil end
    if change.hair and not hasTag(player, "SCISSORS", "Scissors") then return "scissors" end
    if change.beard and not hasTag(player, "RAZOR", "Razor") and not hasTag(player, "SCISSORS", "Scissors") then return "razor" end
    if change.colour and not hasDye(player) then return "dye" end
    return nil
end

local function spnccData()
    local ok, data = pcall(require, "CharacterCustomisation/SPNCC_Data")
    if ok and type(data) == "table" and data.GetFacesForCharacter then return data end
    return nil
end
Mi.spnccData = spnccData

function Mi.faces(desc)
    local data = spnccData()
    return data and data.GetFacesForCharacter(desc) or {}
end

function Mi.details(desc)
    local data = spnccData()
    return data and data.GetBodyDetailsForCharacter(desc) or {}
end

return Mi
