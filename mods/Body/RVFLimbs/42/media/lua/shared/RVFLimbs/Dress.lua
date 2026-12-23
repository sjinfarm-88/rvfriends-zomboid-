require "RVFLimbs/Catalogue"

local L = RVFLimbs

local SKIRTS = { "SKIRT", "LONG_SKIRT", "DRESS", "LONG_DRESS", "BATH_ROBE", "FULL_ROBE" }

local function hasOwnModel(clothing)
    local model = clothing:getModel(false)
    return model ~= nil and model ~= ""
end

-- A skirt hangs clear of the leg and ends above the foot, so the leg under it stays on show.
local function isSkirt(item)
    local location = item:getBodyLocation()
    for _, name in ipairs(SKIRTS) do
        if location == ItemBodyLocation[name] then return true end
    end
    return false
end

local function skinUnder(item)
    local under, parts = {}, item:getCoveredParts()
    for i = 0, parts:size() - 1 do under[parts:get(i):index()] = true end
    return under
end

local function hidesAll(under, names)
    for _, name in ipairs(names) do
        if not under[BloodBodyPartType[name]:index()] then return false end
    end
    return true
end

-- Limb pieces under a garment that is a real 3D shape; clothes painted on the skin hide nothing.
function L.coveredPieces(wornItems)
    local covered = {}
    for i = 0, wornItems:size() - 1 do
        local item = wornItems:getItemByIndex(i)
        local clothing = item and instanceof(item, "Clothing") and not L.isWorn(item:getFullType()) and item:getClothingItem()
        if clothing and hasOwnModel(clothing) then
            local under, skirt = skinUnder(item), isSkirt(item)
            for _, slot in ipairs(L.SLOTS) do
                if hidesAll(under, slot.upperSkin) and not (skirt and slot.kind == "Leg") then covered[slot.id] = true end
                if hidesAll(under, slot.tipSkin) then covered[slot.tip] = true end
            end
        end
    end
    return covered
end

local function addLimb(want, slot, design, covered)
    if not covered[slot.id] then want[slot.id] = L.wornType(design, slot.kind, slot.side) end
    if not covered[slot.tip] then want[slot.tip] = L.wornType(design, slot.tipKind, slot.side) end
end

-- What a player should wear for this record: body location to item type.
function L.wanted(record, covered)
    local want, mix = {}, {}
    for _, slot in ipairs(L.SLOTS) do
        local design = L.designIn(slot, record.slots and record.slots[slot.id])
        local stump = not design and record.gone and record.gone[slot.id]
        if design then
            addLimb(want, slot, design, covered)
        elseif stump then
            want[slot.id] = L.wornType("Stump", slot.kind, slot.side)
        end
        if stump or design and L.DESIGNS[design].half then mix[#mix + 1] = slot.mix end
    end
    if #mix > 0 then want.half = L.MODULE .. ".Worn_Half_" .. table.concat(mix, "_") end
    return want
end

return L
