require "RVFUI/Core"
require "RVFUI/PartPage"
require "RVFUI/BodyPage"

local UI = RVFUI
if UI.ImplantsPage then return end

-- RVF Body's Implants and genetics page, drawn in the look of the other Health pages. All numbers come from RVF Body.
local Page = { id = "implants", title = "Implants and genetics" }
UI.ImplantsPage = Page
-- What RVF Body's server gives for a full battery
Page.BATTERY_POWER = 60
local GRADES = { "crude", "medical", "military", "prototype" }

local function word(key, ...) return getText("UI_rvfbody_" .. key, ...) end

function Page.grades(B) return B.TIER_ORDER or GRADES end
function Page.strain(B, def, tier) return B.strain and B.strain(def, tier) or def.load or 0 end

function Page.gifts(B, item, tier)
    local list = {}
    for _, key in ipairs(B.giftTexts and B.giftTexts(item, tier) or { "UI_rvfbody_fx_" .. string.gsub(item, "^RVFBody%.", "") }) do list[#list + 1] = getText(key) end
    return list
end

local function describe(B, item, tierId)
    local def = B.implants[item]
    local tier = B.tierOf(def, tierId)
    return { item = item, def = def, implant = getItemNameFromFullType(item), bio = def.kind == "bio", tier = tier, tierName = word("tier_" .. tier),
        works = math.floor(B.TIERS[tier].eff * 100 + 0.5), strain = Page.strain(B, def, tierId), gifts = Page.gifts(B, item, tierId) }
end

-- What the next grade up of the same implant would add
local function nextGrade(B, o)
    if o.bio or o.def.legend then return nil end
    local order, after = Page.grades(B), false
    for _, id in ipairs(order) do
        if after and B.tierOf(o.def, id) == id and id ~= "legendary" then
            local n = describe(B, o.item, id)
            for k = #n.gifts, 1, -1 do
                for _, have in ipairs(o.gifts) do if n.gifts[k] == have then table.remove(n.gifts, k) break end end
            end
            return n
        end
        after = after or id == o.tier
    end
    return nil
end

local function installed(B, player, rec, entry, tools)
    if not B.implants[entry.item] then return { implant = getItemNameFromFullType(entry.item), state = "unknown", off = true, gifts = {}, strain = 0, works = 0 } end
    local o = describe(B, entry.item, entry.tier)
    local def, leak = o.def, entry.fault == "leak" and 2 or 1
    o.cond = not o.bio and (entry.cond or 100) or nil
    o.next = nextGrade(B, o)
    o.fault = entry.fault and word("fault_" .. entry.fault)
    if B.needsPower(def) then
        o.power = entry.power or 0
        o.drain = (def.drain or 1) * B.sandbox("PowerDrain", 1) * leak
    end
    local wear = (def.wear or 0) * B.TIERS[o.tier].wear
    if o.cond and wear > 0 then o.wearHours = o.cond / wear end
    if o.bio then
        o.settle = entry.settle or 0
        if o.settle < 100 then o.settleHours = math.max(1, (def.settleHours or 72) - (entry.hrs or 0)) end
    end
    if o.settleHours then o.state, o.settling = "settling", true
    elseif entry.off then o.state, o.off = "switched off", true
    elseif o.cond and o.cond <= 0 then o.state, o.broken = "worn out", true
    elseif o.power and o.power <= 0 then o.state, o.broken = "no power", true
    elseif entry.fault then o.state, o.faulty = "faulty", true
    else o.state = "working" end
    o.runs = B.isWorking(entry)
    o.canRepair = not o.bio and not def.legend and (o.cond < 100 or entry.fault ~= nil)
    if tools.ok then o.chance = B.chance(player, player, def.slot, entry.item, tools) end
    return o
end

-- Everything that fits in a place, what you carry first, then what this body doesn't have
local function fitting(B, slotId, carried, without)
    local list = {}
    for item, def in pairs(B.implants) do
        if def.slot == slotId and item ~= without and not def.legend then
            local have = carried[item]
            local o = describe(B, item, have and have.tier or nil)
            o.have = have and have.item
            list[#list + 1] = o
        end
    end
    table.sort(list, function(a, b)
        if (a.have ~= nil) ~= (b.have ~= nil) then return a.have ~= nil end
        return a.item < b.item
    end)
    return list
end

-- The best of each kind of implant with the player
local function carriedImplants(B, player)
    local carried = {}
    local items = player:getInventory():getAllEvalRecurse(function(item) return B.implants[item:getFullType()] ~= nil end)
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local kind, tier = item:getFullType(), B.itemTier(item)
        local old = carried[kind]
        if not old or B.TIERS[tier].eff > B.TIERS[old.tier].eff then carried[kind] = { item = item, tier = tier } end
    end
    return carried
end

local function readTrait(B, id)
    local trait = B.trait(id)
    local def = trait and CharacterTraitDefinition.getCharacterTraitDefinition(trait)
    if not def then return { name = (string.gsub(id, "^.*:", "")), text = "" } end
    local text = def:getDescription() or ""
    local stop = string.find(text, "<") or string.find(text, "\n")
    return { name = def:getLabel(), text = stop and string.sub(text, 1, stop - 1) or text, tex = def:getTexture() }
end

local function readHeritage(B, rec)
    local h = B.heritages[rec.heritage]
    if not h then return nil end
    local level = rec.genes and rec.genes.level or 1
    local d = { id = h.id, name = word("lineage_" .. h.id), level = level, most = h.maxLevel, xp = rec.genes and rec.genes.xp or 0, need = B.levelNeed(level),
        born = {}, unlocks = {}, paths = {}, noImplants = h.noImplants == true, reverie = h.reverie == true, resting = rec.reverie ~= nil }
    for _, id in ipairs(h.gifts or {}) do d.born[#d.born + 1] = readTrait(B, id) end
    for _, u in ipairs(h.unlocks or {}) do
        if u[1] <= h.maxLevel then
            local t = readTrait(B, u[2])
            t.level = u[1]
            d.unlocks[#d.unlocks + 1] = t
        end
    end
    local function strength(at)
        local fx = h.atLevel(at, rec.branch)
        return { lasts = math.floor((1 - (fx.hungerMul or 1)) * 100 + 0.5), calm = math.floor((1 - (fx.panicMul or 1)) * 100 + 0.5) }
    end
    local now = strength(level)
    d.lasts, d.calm, d.after = now.lasts, now.calm, level < h.maxLevel and strength(level + 1) or nil
    d.senses = h.capacity and h.capacity.sight or 0
    d.price = h.drawback and word("drawback_" .. h.drawback)
    local calm = B.animalCalm and B.animalCalm(rec) or 0
    if calm > 0 and B.wildCloser then d.wild = string.format("%.1f", B.wildCloser(calm)) end
    for _, b in ipairs(h.branches or {}) do
        d.paths[#d.paths + 1] = { id = b.id, name = word("branch_" .. b.id), text = word("branchDesc_" .. b.id), mine = rec.branch == b.id, open = B.canChooseBranch(rec, b.id) }
    end
    return d
end

local function usable(player, kind)
    local item = player:getInventory():getFirstTypeRecurse(kind)
    if item and item:getCurrentUsesFloat() > 0 then return item end
    return nil
end

function Page.read(player)
    local B = RVFBody
    local rec = B and B.Client and B.Client.get(player)
    if not rec then return nil end
    local tools, carried = B.findTools(player), carriedImplants(B, player)
    local d = { player = player, slots = {}, tools = tools, heritage = readHeritage(B, rec), count = 0, firstAid = player:getPerkLevel(Perks.Doctor) }
    local limbs = B.tocLimbs(player)
    d.load = { used = B.load(rec, limbs), limit = B.capacity(player), limbs = B.limbLoad(limbs), parts = {} }
    d.noImplants = d.heritage ~= nil and d.heritage.noImplants
    for _, id in ipairs(B.slotOrder) do
        local entry = rec.slots[id]
        local s = { id = id, name = word("slot_" .. id), critical = B.slots[id].critical == true, damage = not entry and rec.organs and rec.organs[id] or 0 }
        if entry then
            s.has = installed(B, player, rec, entry, tools)
            s.fits = fitting(B, id, carried, entry.item)
            d.count = d.count + 1
            if s.has.strain > 0 then d.load.parts[#d.load.parts + 1] = { name = s.has.implant, strain = s.has.strain, slot = id, o = s.has } end
        elseif not d.noImplants and not B.slots[id].limb then
            s.fits = fitting(B, id, carried)
            for _, f in ipairs(s.fits) do
                if f.have then
                    s.carried = s.carried or f
                    if tools.ok then f.chance = B.chance(player, player, id, f.item, tools) end
                end
            end
        end
        if entry or not B.slots[id].limb then d.slots[#d.slots + 1] = s end
    end
    table.sort(d.load.parts, function(a, b)
        if a.strain ~= b.strain then return a.strain > b.strain end
        return a.slot < b.slot
    end)
    local battery = usable(player, "Battery")
    d.battery = battery and math.floor(Page.BATTERY_POWER * battery:getCurrentUsesFloat() + 0.5)
    d.kit = usable(player, B.REPAIR_KIT_TYPE)
    local pills = (rec.antiRej or 0) - getGameTime():getWorldAgeHours()
    if pills > 0 then d.pills = pills end
    return d
end

Page.strip = function(d) return UI.ImplantsBoard.strip(d) end
Page.board = function(ui, d) UI.ImplantsBoard.draw(ui, d) end
Page.act = function(ui, data) UI.ImplantsBoard.act(ui, data) end

UI.PartPage.dress(Page)

return Page
