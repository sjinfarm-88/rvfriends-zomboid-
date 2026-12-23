require "RVFBody/Content"
local B = RVFBody

local REBUILT = 30
local FAR_ENOUGH = { military = true, prototype = true, legendary = true }

local function skill(character)
    return character:getPerkLevel(Perks.Electricity) + character:getPerkLevel(Perks.Doctor)
end

local function finish(character, item, tier, condition)
    item:setCondition(math.floor(math.max(1, math.min(100, condition))))
    B.markTier(item, tier)
    if isServer() then
        syncItemFields(character, item)
        syncItemModData(character, item)
    end
end

local function made(data)
    local created = data:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        if B.implants[created:get(i):getFullType()] then return created:get(i) end
    end
end

function B.onImplantBuilt(data, character)
    character = character or data:getCharacter()
    local item = made(data)
    if not item then return end
    local makeshift = data:getRecipe():getName():find("Makeshift") ~= nil
    finish(character, item, makeshift and "crude" or "replacement", (makeshift and 35 or 60) + 3 * skill(character) + ZombRand(10))
end

function B.canRebuild(item)
    local def = B.implants[item:getFullType()]
    return not def or not FAR_ENOUGH[B.itemTier(item)]
end

function B.onImplantRebuilt(data, character)
    character = character or data:getCharacter()
    local item = made(data)
    if not item then return end
    local best = 0
    local used = data:getAllDestroyInputItems()
    for i = 0, used:size() - 1 do
        if B.implants[used:get(i):getFullType()] then best = math.max(best, used:get(i):getCondition()) end
    end
    finish(character, item, "medical", best + REBUILT + skill(character))
end
