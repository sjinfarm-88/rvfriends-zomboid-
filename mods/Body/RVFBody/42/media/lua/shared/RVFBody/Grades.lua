RVFBody = RVFBody or {}
local B = RVFBody

B.TIER_ORDER = { "crude", "replacement", "medical", "military", "prototype", "legendary" }
B.TIERS = {
    crude = { eff = 0.8, wear = 2, strain = 1.25, faults = 1.5 },
    replacement = { eff = 1, wear = 1, strain = 1, faults = 1 },
    medical = { eff = 1.1, wear = 1, strain = 1, faults = 1, gift = true },
    military = { eff = 1.25, wear = 0.5, strain = 0.8, faults = 0.5, gift = true },
    prototype = { eff = 1.4, wear = 0.8, strain = 0.65, faults = 1, gift = true, secondGift = true },
    legendary = { eff = 1.6, wear = 0, strain = 0, faults = 0, gift = true, secondGift = true, mendsPerHour = 0.5 },
    grown = { eff = 1, wear = 1, strain = 1, faults = 1, gift = true },
}
for i, id in ipairs(B.TIER_ORDER) do B.TIERS[id].order = i end
B.TIERS.grown.order = #B.TIER_ORDER + 1

local function standsIn(def) return def.replaces or def.limb end

-- Only a part that stands in for an organ can be a plain replacement, and one whose whole point is a trait starts at medical
function B.tierOf(def, tierId)
    if def and def.kind == "bio" then return "grown" end
    if def and def.legend then return "legendary" end
    if def and def.tier then return def.tier end
    local onlyATrait = def and def.traits and not def.effects
    if tierId == "crude" and (not def or standsIn(def) or not onlyATrait) then return "crude" end
    if tierId == "replacement" and (not def or standsIn(def)) then return "replacement" end
    if tierId == "military" or tierId == "prototype" then return tierId end
    return "medical"
end

-- Position in the item scripts' WorldStaticModelsByIndex and IconsForTexture; 0 is the bare device, as it comes out of a body
B.PACKS = { crude = 1, replacement = 2, medical = 3, military = 4, prototype = 5 }

function B.dress(item, bare)
    local def = B.implants[item:getFullType()]
    local pack = def and B.PACKS[B.itemTier(item)]
    local shapes = pack and item:getWorldStaticModelsByIndex()
    if not shapes or shapes:size() <= B.PACKS.prototype then return end
    if bare then item:getModData()[B.BARE_ITEM_KEY] = true end
    if item:getModData()[B.BARE_ITEM_KEY] then pack = 0 end
    if item:getModelIndex() ~= pack then item:setModelIndex(pack) end
end

local function isImplant(item) return B.implants[item:getFullType()] ~= nil end

function B.dressCarried(player)
    local items = player:getInventory():getAllEvalRecurse(isImplant)
    for i = 0, items:size() - 1 do B.dress(items:get(i)) end
end

function B.strain(def, tierId)
    return math.floor((def.load or 0) * B.TIERS[B.tierOf(def, tierId)].strain + 0.5)
end

function B.giftsOf(def, tierId)
    local tier = B.TIERS[B.tierOf(def, tierId)]
    local gifts = {}
    if tier.gift or not standsIn(def) then table.insert(gifts, def) end
    if tier.secondGift and def.second then table.insert(gifts, def.second) end
    return gifts, tier.eff
end

function B.giftTexts(fullType, tierId)
    local def = B.implants[fullType]
    if not def then return {} end
    local name = fullType:gsub("^RVFBody%.", "")
    local keys = {}
    for _, gift in ipairs(B.giftsOf(def, tierId)) do
        table.insert(keys, (gift == def and "UI_rvfbody_fx_" or "UI_rvfbody_fx2_") .. name)
    end
    if #keys == 0 then table.insert(keys, B.tierOf(def, tierId) == "crude" and "UI_rvfbody_fx_weak" or "UI_rvfbody_fx_plain") end
    return keys
end

-- A stand-in does the organ's whole job at its grade's strength, and none of the add-on's little extra; when it stops, the organ is simply missing
function B.partCapacities(rec)
    local share, extra = {}, {}
    for _, entry in pairs(rec.slots) do
        local def = B.implants[entry.item]
        local works = def and B.isWorking(entry)
        local eff = def and B.TIERS[B.tierOf(def, entry.tier)].eff
        for cap, part in pairs(def and def.replaces or {}) do
            share[cap] = (share[cap] or 1) * (works and 1 + (eff - 1) * part or 1 - B.ORGAN_LOSS * part)
        end
        for cap, v in pairs(works and def.capacity or {}) do extra[cap] = (extra[cap] or 0) + v * eff end
    end
    return share, extra
end
