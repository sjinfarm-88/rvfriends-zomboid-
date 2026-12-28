require "RVFHandheld/State"

local H = RVFHandheld
local Worn = {}
H.Worn = Worn

local COVERED = { "Head", "Neck", "Torso_Upper", "Groin", "UpperLeg_L", "Hand_R", "Foot_L", "LowerLeg_L", "LowerLeg_R", "ForeArm_R", "ForeArm_L", "Hand_L", "Foot_R", "UpperLeg_R", "UpperArm_R", "UpperArm_L", "Torso_Lower" }
local HEAD_TO_TOE = { "Head", "Neck", "Torso_Upper", "UpperArm_R", "UpperArm_L", "Torso_Lower", "ForeArm_R", "ForeArm_L", "Groin", "Hand_R", "Hand_L", "UpperLeg_R", "UpperLeg_L", "LowerLeg_R", "LowerLeg_L", "Foot_R", "Foot_L" }
local HEIGHT = {}
for i, part in ipairs(HEAD_TO_TOE) do HEIGHT[part] = i end
local BY_PLACE = { { "underweartop", "Torso_Upper" }, { "underwear", "Groin" }, { "skirt", "Groin" }, { "shortsshort", "Groin" }, { "finger", "Hand" }, { "wrist", "ForeArm" }, { "elbow", "ForeArm" }, { "forearm", "ForeArm" }, { "hand", "Hand" }, { "shoulderpad", "UpperArm" }, { "leftarm", "UpperArm" }, { "rightarm", "UpperArm" },
    { "thigh", "UpperLeg" }, { "ankle", "LowerLeg" }, { "knee", "LowerLeg" }, { "calf", "LowerLeg" }, { "gaiter", "LowerLeg" }, { "sock", "Foot" }, { "shoe", "Foot" }, { "legs", "UpperLeg" }, { "pants", "UpperLeg" },
    { "neck", "Neck" }, { "scarf", "Neck" }, { "gorget", "Neck" }, { "ear", "Head" }, { "eye", "Head" }, { "nose", "Head" }, { "mask", "Head" }, { "hat", "Head" }, { "makeup", "Head" },
    { "belt", "Torso_Lower" }, { "belly", "Torso_Lower" }, { "fanny", "Torso_Lower" }, { "codpiece", "Groin" }, { "tail", "Groin" } }
local HAS_SIDES = { Hand = true, ForeArm = true, UpperArm = true, UpperLeg = true, LowerLeg = true, Foot = true }

function Worn.partOfPlace(place)
    local name = place:lower():gsub("^.*:", ""):gsub("_", "")
    for _, pair in ipairs(BY_PLACE) do
        if name:find(pair[1], 1, true) then
            if not HAS_SIDES[pair[2]] then return pair[2] end
            return pair[2] .. (name:find("right", 1, true) and "_R" or "_L")
        end
    end
    return "Torso_Upper"
end

local function partsOf(item)
    local covered, parts = {}, item:getCoveredParts()
    for i = 0, parts:size() - 1 do covered[BodyPartType.ToString(BodyPartType.FromIndex(parts:get(i):index()))] = true end
    for _, part in ipairs(COVERED) do
        if covered[part] then
            local other = part:gsub("_[LR]$", { _L = "_R", _R = "_L" })
            if other ~= part and covered[other] then return { part, other } end
            return { part }
        end
    end
    return { Worn.partOfPlace(tostring(item:getBodyLocation())) }
end

local function partList(things)
    local parts, out = {}, {}
    for i, thing in ipairs(things) do
        for _, id in ipairs(thing.parts) do
            local part = parts[id] or { id = id, name = BodyPartType.getDisplayName(BodyPartType.FromString(id)), count = 0, share = 1, first = i }
            parts[id] = part
            part.count, part.share = part.count + 1, math.min(part.share, thing.share)
        end
    end
    for _, id in ipairs(HEAD_TO_TOE) do out[#out + 1] = parts[id] end
    return out
end

function Worn.things(player)
    local out, worn = {}, player:getWornItems()
    for i = 0, worn:size() - 1 do
        local item = worn:get(i):getItem()
        if instanceof(item, "Clothing") and not item:isHidden() then
            local parts = partsOf(item)
            out[#out + 1] = { item = item, name = item:getDisplayName(), share = item:getCondition() / math.max(1, item:getConditionMax()), parts = parts, height = HEIGHT[parts[1]] * 100 + i }
        end
    end
    table.sort(out, function(a, b) return a.height < b.height end)
    return out, partList(out)
end
