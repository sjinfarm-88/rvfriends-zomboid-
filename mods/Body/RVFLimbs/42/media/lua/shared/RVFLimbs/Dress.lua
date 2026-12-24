require "RVFLimbs/Catalogue"

local L = RVFLimbs

local SKIRTS = { "SKIRT", "LONG_SKIRT", "DRESS", "LONG_DRESS", "BATH_ROBE", "FULL_ROBE" }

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

local function covers(item, under, names, kind)
    for _, name in ipairs(names) do
        if not under[BloodBodyPartType[name]:index()] then return false end
    end
    for _, name in ipairs(LEAVE_LIMB_ON_SHOW[kind]) do
        if item:getFullType():find(name, 1, true) then return false end
    end
    return kind ~= "Leg" or not isSkirt(item)
end

-- Limb pieces under clothes: "shape" for a garment with a model of its own, "paint" for one painted on the skin.
function L.coveredPieces(wornItems)
    local covered = {}
    for i = 0, wornItems:size() - 1 do
        local item = wornItems:getItemByIndex(i)
        local clothing = item and instanceof(item, "Clothing") and not L.isWorn(item:getFullType()) and item:getClothingItem()
        if clothing then
            local under, how = skinUnder(item), hasOwnModel(clothing) and "shape" or "paint"
            local function cover(piece, names, kind)
                if covered[piece] ~= "shape" and covers(item, under, names, kind) then covered[piece] = how end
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

-- Our own bodies end where a limb begins, paint included; with nothing of the limb on show they are whole again.
local function hidden(slot, covered, gameBody)
    local upper = covered[slot.id] == "shape" or gameBody and covered[slot.id] ~= nil
    local tip = covered[slot.tip] == "shape" or covered[slot.tip] ~= nil and (gameBody or upper)
    return upper, tip
end

-- What a player should wear for this record: body location to item type.
function L.wanted(record, covered, high)
    local want, half, over = {}, {}, {}
    local gameBody = onGameBody(record)
    for _, slot in ipairs(L.SLOTS) do
        local design = L.designIn(slot, record.slots and record.slots[slot.id])
        if design then
            local upper, tip = hidden(slot, covered, gameBody)
            if not upper then want[slot.id] = L.wornType(design, slot.kind, slot.side) end
            if not tip then want[slot.tip] = L.wornType(design, slot.tipKind, slot.side) end
            if L.DESIGNS[design].half then half[#half + 1] = slot.mix end
        elseif record.gone and record.gone[slot.id] then
            local whole, sleeve = high and high[slot.id], covered[slot.id] == "shape"
            want[slot.id] = L.wornType("Stump", slot.kind .. (whole and "High" or ""), slot.side)
            if not whole then half[#half + 1] = slot.mix end
            if whole or sleeve then
                want["no_" .. slot.tip] = L.wornType("No", sleeve and slot.tipKind or slot.kind, slot.side)
            else
                over[#over + 1] = slot.mix
            end
        end
    end
    if #half > 0 then want.half = L.MODULE .. ".Worn_Half_" .. table.concat(half, "_") end
    if #over > 0 then want.over = L.MODULE .. ".Worn_Over_" .. table.concat(over, "_") end
    return want
end

return L
