require "RVFUI/Core"
require "RVFUI/PartPage"
require "RVFUI/BodyPage"

local UI = RVFUI
if UI.ImplantsPage then return end

local Page = { id = "implants", title = "Implants and genetics" }
UI.ImplantsPage = Page
-- Forced by RVF Body: its server gives this much for a full battery
Page.BATTERY_POWER = 60
-- Forced by RVF Body: from this level its repair clears a fault too
Page.FAULT_SKILL = 4
local SOUND, WHOLE = 30, 99.5
local GRADES = { "crude", "medical", "military", "prototype" }

local function word(key, ...) return getText("UI_rvfbody_" .. key, ...) end
local function known(key)
    local text = getText(key)
    return text ~= key and text or nil
end

local function slotName(id)
    local name = known("UI_rvfbody_slot_" .. id) or known("UI_RVFLimbs_" .. id) or id
    return string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
end

function Page.grades(B) return B.TIER_ORDER or GRADES end
function Page.strain(B, def, tier) return B.strain and B.strain(def, tier) or def.load or 0 end

function Page.gifts(B, item, tier)
    local list = {}
    for _, key in ipairs(B.giftTexts and B.giftTexts(item, tier) or { "UI_rvfbody_fx_" .. string.gsub(item, "^RVFBody%.", "") }) do list[#list + 1] = known(key) end
    return list
end

local function describe(B, item, tierId)
    local def = B.implants[item]
    local tier = B.tierOf(def, tierId)
    return { item = item, def = def, implant = getItemNameFromFullType(item), bio = def.kind == "bio", tier = tier, tierName = word("tier_" .. tier),
        works = math.floor(B.TIERS[tier].eff * 100 + 0.5), strain = Page.strain(B, def, tierId), gifts = Page.gifts(B, item, tierId) }
end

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

local function standstill(B, def)
    local most = 0
    for _, part in pairs(def.replaces or {}) do most = math.max(most, part) end
    return most > 0 and math.floor((1 - B.ORGAN_LOSS * most) * 100 + 0.5) or 0
end

local function installed(B, player, rec, entry, tools)
    if not B.implants[entry.item] then return { implant = getItemNameFromFullType(entry.item), state = "unknown", off = true, gifts = {}, strain = 0, works = 0, worth = 0 } end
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
    o.now = o.runs and o.works or standstill(B, def)
    o.worth = o.cond and o.cond <= 0 and o.now or o.works
    o.stubborn = entry.fault ~= nil and player:getPerkLevel(Perks.Electricity) < Page.FAULT_SKILL
    o.repairs = not o.bio and not def.legend and (o.cond < WHOLE or entry.fault ~= nil)
    o.canRepair = o.repairs and (o.cond < WHOLE or not o.stubborn)
    if tools.ok then o.chance = B.chance(player, player, def.slot, entry.item, tools) end
    return o
end

local function fitting(B, slotId, carried, without)
    local list = {}
    local function add(item, have)
        local o = describe(B, item, have and have.tier or nil)
        if have then
            o.have, o.count, o.cond, o.sound = have.item, have.count, have.cond, have.sound
            o.fault = have.fault and word("fault_" .. have.fault)
        end
        o.place = #list + 1
        list[o.place] = o
        return o
    end
    local kinds = {}
    for item, def in pairs(B.implants) do if def.slot == slotId then kinds[#kinds + 1] = item end end
    table.sort(kinds)
    for _, item in ipairs(kinds) do
        for n, have in ipairs(carried[item] or {}) do add(item, have).again = n > 1 end
        if not carried[item] and item ~= without and not B.implants[item].legend then add(item) end
    end
    table.sort(list, function(a, b)
        if (a.have ~= nil) ~= (b.have ~= nil) then return a.have ~= nil end
        if a.have and a.again ~= b.again then return b.again end
        if a.have and a.sound ~= b.sound then return a.sound end
        if a.have and a.works ~= b.works then return a.works > b.works end
        return a.place < b.place
    end)
    return list
end

local function carriedImplants(B, player)
    local carried, seen = {}, {}
    local items = player:getInventory():getAllEvalRecurse(function(item) return B.implants[item:getFullType()] ~= nil end)
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local kind, tier, fault = item:getFullType(), B.itemTier(item), B.FAULT_ITEM_KEY and item:getModData()[B.FAULT_ITEM_KEY]
        local cond = B.implants[kind].kind ~= "bio" and item:getCondition() or nil
        local key = kind .. "|" .. tier .. "|" .. tostring(cond) .. "|" .. tostring(fault)
        if seen[key] then seen[key].count = seen[key].count + 1
        else
            local list = carried[kind] or {}
            seen[key] = { item = item, tier = tier, fault = fault, cond = cond, count = 1, place = #list, sound = not fault and (cond or 100) >= SOUND }
            list[#list + 1], carried[kind] = seen[key], list
        end
    end
    for _, list in pairs(carried) do
        table.sort(list, function(a, b)
            if a.sound ~= b.sound then return a.sound end
            if a.tier ~= b.tier then return B.TIERS[a.tier].eff > B.TIERS[b.tier].eff end
            if a.cond ~= b.cond then return a.cond > b.cond end
            return a.place < b.place
        end)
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
        return { lasts = math.floor((1 / (fx.hungerMul or 1) - 1) * 100 + 0.5), calm = math.floor((1 - (fx.panicMul or 1)) * 100 + 0.5) }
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
        local entry, limb, gone = rec.slots[id], B.slots[id].limb, rec.gone and rec.gone[id]
        local s = { id = id, name = slotName(id), critical = B.slots[id].critical == true, damage = not entry and rec.organs and rec.organs[id] or 0, gone = gone and not entry }
        if entry then
            s.has = installed(B, player, rec, entry, tools)
            s.fits = fitting(B, id, carried, entry.item)
            d.count = d.count + 1
            if s.has.strain > 0 then d.load.parts[#d.load.parts + 1] = { name = s.has.implant, strain = s.has.strain, slot = id, o = s.has } end
        elseif not d.noImplants and (gone or not limb) then
            s.fits = fitting(B, id, carried)
        end
        for _, f in ipairs(s.fits or {}) do
            if f.have then
                if not entry then
                    local can, why = B.canInstall(rec, f.item, player)
                    f.why = not can and getText(why) or nil
                    s.carried = s.carried or f
                    if tools.ok then f.chance = B.chance(player, player, id, f.item, tools) end
                elseif f.sound and (f.item ~= entry.item or f.works > s.has.worth) then
                    s.better = true
                    if f.works > s.has.worth and (not s.upgrade or f.works > s.upgrade.works) then s.upgrade = f end
                end
            end
        end
        if entry or gone or not limb then d.slots[#d.slots + 1] = s end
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
