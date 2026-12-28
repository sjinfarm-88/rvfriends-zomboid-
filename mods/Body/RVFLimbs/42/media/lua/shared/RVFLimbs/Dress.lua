require "RVFLimbs/Catalogue"

local L = RVFLimbs

local SKIRTS = { "SKIRT", "LONG_SKIRT", "DRESS", "LONG_DRESS" }
local ROBES = { "BATH_ROBE", "FULL_ROBE" }

local LEAVE_LIMB_ON_SHOW = {
    Arm = { "Poncho", "Football_Jersey", "WeddingDress", "Ghillie_Top" },
    Leg = { "LongCoat_Hide", "LongCoat_Bathrobe", "WeddingDress" },
    Foot = { "FlipFlop", "Sandal", "Shoes_Fancy", "Shoes_Strapped" },
    Hand = {},
}

local function hasOwnModel(clothing)
    local model = clothing:getModel(false)
    return model ~= nil and model ~= ""
end

local function isWornAs(item, places)
    local location = item:getBodyLocation()
    for _, name in ipairs(places) do
        if location == ItemBodyLocation[name] then return true end
    end
    return false
end

local function skinUnder(item)
    local under, parts = {}, item:getCoveredParts()
    for i = 0, parts:size() - 1 do under[parts:get(i):index()] = true end
    return under
end

local function hasAll(under, names)
    for _, name in ipairs(names) do
        if not under[BloodBodyPartType[name]:index()] then return false end
    end
    return true
end

local function leavesOnShow(item, kind)
    for _, name in ipairs(LEAVE_LIMB_ON_SHOW[kind]) do
        if item:getFullType():find(name, 1, true) then return true end
    end
    return kind == "Leg" and isWornAs(item, ROBES)
end

local STRENGTH = { paint = 1, shape = 2, skirt = 3 }

local function coverOf(item, under, names, kind, modelled)
    if not hasAll(under, names) then return nil end
    if kind == "Leg" and isWornAs(item, SKIRTS) then return "skirt" end
    if leavesOnShow(item, kind) then return nil end
    return modelled and "shape" or "paint"
end

function L.coveredPieces(wornItems)
    local covered = {}
    for i = 0, wornItems:size() - 1 do
        local item = wornItems:getItemByIndex(i)
        local clothing = item and instanceof(item, "Clothing") and not L.isWorn(item:getFullType()) and item:getClothingItem()
        if clothing then
            local under, modelled = skinUnder(item), hasOwnModel(clothing)
            local function cover(piece, names, kind)
                local how = coverOf(item, under, names, kind, modelled)
                if how and STRENGTH[how] > (STRENGTH[covered[piece]] or 0) then covered[piece] = how end
            end
            for _, slot in ipairs(L.SLOTS) do
                cover(slot.id, slot.upperSkin, slot.kind)
                cover(slot.tip, slot.tipSkin, slot.tipKind)
            end
        end
    end
    return covered
end

local function onGameBody(record)
    return not (RVFBodyModel and RVFBodyModel.wearsOurBody and RVFBodyModel.wearsOurBody(record.look))
end

local function hidden(slot, covered, gameBody)
    local upper = covered[slot.id] == "shape" or covered[slot.id] == "skirt" or gameBody and covered[slot.id] ~= nil
    local tip = covered[slot.tip] == "shape" or covered[slot.tip] ~= nil and (gameBody or upper)
    return upper, tip
end

local function maskItem(kind, codes)
    return #codes > 0 and L.MODULE .. ".Worn_" .. kind .. "_" .. table.concat(codes, "_") or nil
end

function L.wanted(record, covered, high)
    local want, half, over = {}, {}, {}
    local gameBody = onGameBody(record)
    local function endSkin(codes, slot, isHigh)
        if gameBody then codes[#codes + 1] = slot.mix .. (isHigh and "H" or "") end
    end
    for _, slot in ipairs(L.SLOTS) do
        local design = L.designIn(slot, record.slots and record.slots[slot.id])
        if design then
            local upper, tip = hidden(slot, covered, gameBody)
            if not upper then
                want[slot.id] = L.wornType(design, slot.kind, slot.side)
                endSkin(half, slot, not L.DESIGNS[design].half)
            end
            if not tip then want[slot.tip] = L.wornType(design, slot.tipKind, slot.side) end
        elseif record.gone and record.gone[slot.id] then
            local isHigh, cover = high and high[slot.id], covered[slot.id]
            if cover ~= "skirt" then
                want[slot.id] = L.wornType("Stump", slot.kind .. (isHigh and "High" or ""), slot.side)
                endSkin(half, slot, isHigh)
            end
            if cover == "skirt" or cover == "shape" then
                want["no_" .. slot.tip] = L.wornType("No", slot.tipKind, slot.side)
            else
                endSkin(over, slot, isHigh)
            end
        end
    end
    want.half, want.over = maskItem("Half", half), maskItem("Over", over)
    return want
end

return L
