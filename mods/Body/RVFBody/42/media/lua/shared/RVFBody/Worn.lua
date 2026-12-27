require "RVFBody/Content"
local B = RVFBody

B.WORN_ITEM = "RVFBody.Worn_"
B.WORN_KINDS = { eyes = "Eyes", ears = "Ears", spine = "Spine" }
B.WORN_TIERS = { crude = true, replacement = true, medical = true, military = true, prototype = true }

-- What hides a part, by where it is worn. A hat hides the ears only if it comes down over them.
local OVER_EYES = { "MASK_EYES", "MASK_FULL", "FULL_SUIT_HEAD", "FULL_SUIT_HEAD_SCBA", "SCBA", "SCBANOTANK", "LEFT_EYE" }
local OVER_EARS = { "FULL_HAT", "FULL_SUIT_HEAD", "FULL_SUIT_HEAD_SCBA", "SWEATER_HAT", "JACKET_HAT", "JACKET_HAT_BULKY", "FULL_TOP" }
local MOD_OVER_EARS = { "rvfbody:cloakhood" }
local OPEN_FACED = { Hat_FootballHelmet = true, Hat_RiotHelmet = true, Hat_SPHhelmet = true, Hat_BoxingRed = true, Hat_BoxingBlue = true }
local WITH_EAR_FLAPS = { Hat_EarMuffs = true, Hat_EarMuff_Protectors = true, Hat_WinterHat = true, Hat_WinterHat_SheepSkin = true }

local function wearsAt(player, names)
    for _, name in ipairs(names) do
        local place = ItemBodyLocation[name]
        if place and player:getWornItem(place) then return true end
    end
    return false
end

local function wearsAtModded(player, ids)
    for _, id in ipairs(ids) do
        local place = ItemBodyLocation.get(ResourceLocation.of(id))
        if place and player:getWornItem(place) then return true end
    end
    return false
end

local function covers(item, part)
    if not instanceof(item, "Clothing") then return false end
    local parts = item:getCoveredParts()
    return parts ~= nil and parts:contains(part)
end

local function anyWorn(player, test)
    local worn = player:getWornItems()
    for i = 0, worn:size() - 1 do
        local item = worn:getItemByIndex(i)
        if instanceof(item, "Clothing") and not item:isHidden() and test(item) then return true end
    end
    return false
end

local HIDDEN = {}

function HIDDEN.eyes(player)
    if wearsAt(player, OVER_EYES) then return true end
    local goggles, hat = player:getWornItem(ItemBodyLocation.EYES), player:getWornItem(ItemBodyLocation.FULL_HAT)
    if goggles and covers(goggles, BloodBodyPartType.Head) then return true end
    if not hat then return false end
    local withoutColour = hat:getType():gsub("_%u%l+$", "")
    return not OPEN_FACED[withoutColour]
end

function HIDDEN.ears(player)
    if wearsAt(player, OVER_EARS) or wearsAtModded(player, MOD_OVER_EARS) then return true end
    local mask, hat = player:getWornItem(ItemBodyLocation.MASK), player:getWornItem(ItemBodyLocation.HAT)
    if mask and mask:getClothingItem() and mask:getClothingItem():isHat() then return true end
    if not hat then return false end
    if WITH_EAR_FLAPS[hat:getType()] or covers(hat, BloodBodyPartType.Neck) then return true end
    local kinds = hat:getBloodClothingType()
    return kinds ~= nil and kinds:contains(BloodClothingType.FullHelmet)
end

function HIDDEN.spine(player)
    return anyWorn(player, function(item) return covers(item, BloodBodyPartType.Back) end)
end

-- The item type that shows this slot's part on the body, or nil
function B.wornPart(rec, slotId, player)
    local entry = rec.slots and rec.slots[slotId]
    local def = entry and B.implants[entry.item]
    local kind = B.WORN_KINDS[slotId]
    if not kind or not def or def.kind ~= "cyber" then return nil end
    local tier = B.tierOf(def, entry.tier)
    if not B.WORN_TIERS[tier] or HIDDEN[slotId](player) then return nil end
    return B.WORN_ITEM .. kind .. "_" .. tier
end

-- Puts the wanted parts on this body and takes every other one off. True when something changed.
function B.wearParts(human, wanted)
    local changed, there = false, {}
    local visuals = human:getBodyVisuals()
    for i = visuals:size() - 1, 0, -1 do
        local itemType = visuals:get(i):getItemType()
        if type(itemType) == "string" and itemType:sub(1, #B.WORN_ITEM) == B.WORN_ITEM then
            if wanted[itemType] and not there[itemType] then
                there[itemType] = true
            else
                human:removeBodyVisualFromItemType(itemType)
                changed = true
            end
        end
    end
    for itemType in pairs(wanted) do
        if not there[itemType] and human:addBodyVisualFromItemType(itemType) then changed = true end
    end
    return changed
end
