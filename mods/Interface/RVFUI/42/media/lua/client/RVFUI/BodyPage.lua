require "RVFUI/Core"
require "RVFUI/PartPage"

local UI = RVFUI
if UI.BodyPage then return end

-- RVF Body's Body page, drawn in the look of the other Health pages. All numbers come from RVF Body.
local Page = { id = "body", title = "Body" }
UI.BodyPage = Page

Page.ORGANS = { "brain", "heart", "lungs", "liver", "kidneys", "stomach" }
Page.LIMB_PART = { Hand_L = 0, Hand_R = 1, ForeArm_L = 2, ForeArm_R = 3, UpperArm_L = 4, UpperArm_R = 5, UpperLeg_L = 11, UpperLeg_R = 12,
    LowerLeg_L = 13, LowerLeg_R = 14, Foot_L = 15, Foot_R = 16 }
-- What RVF Body's server takes and gives each minute, and from where a sore organ is felt
Page.BLEED_ML, Page.DEEP_BLEED_ML, Page.REFILL_ML, Page.REFILL_MAX_NEED = 4, 8, 2, 0.6
Page.TIRES_BELOW, Page.SLEEPY_BELOW, Page.BLACKOUT_BELOW, Page.OFTEN_BELOW = 0.85, 0.7, 0.55, 0.4
Page.FELT_FROM = 50
local LOWEST_FINE = 99.5

local function word(key, ...) return getText("UI_rvfbody_" .. key, ...) end

local function readBlood(B, player, rec, fx)
    local ml = rec.blood and rec.blood.ml or B.BLOOD_FULL
    local d = { ml = ml, full = B.BLOOD_FULL, type = rec.blood and rec.blood.type, share = ml / B.BLOOD_FULL, places = 0 }
    local parts, loss = player:getBodyDamage():getBodyParts(), 0
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        if part:bleeding() and not part:bandaged() then
            d.places = d.places + 1
            loss = loss + (part:isDeepWounded() and Page.DEEP_BLEED_ML or Page.BLEED_ML)
        end
    end
    local stats = player:getStats()
    d.held = stats:get(CharacterStat.HUNGER) >= Page.REFILL_MAX_NEED and "hungry" or stats:get(CharacterStat.THIRST) >= Page.REFILL_MAX_NEED and "thirsty" or nil
    d.back = Page.REFILL_ML * (1 + (fx.bloodRegen or 0))
    d.perMinute = loss > 0 and -loss * B.realTimeScale() or ml < d.full and not d.held and d.back or 0
    d.blackouts = B.sandboxOn("Blackouts")
    d.takes = {}
    for _, t in ipairs(B.BLOOD_TYPES) do
        if d.type and B.canGiveBlood(t[1], d.type) then d.takes[#d.takes + 1] = t[1] end
    end
    local bags = player:getInventory():getAllTypeRecurse("BloodBag")
    d.bags, d.wrong = {}, 0
    for i = 0, bags:size() - 1 do
        local bag = bags:get(i)
        local kind = bag:getFullType() == B.BLOOD_BAG_FULL_TYPE and bag:getModData().RVFBodyBloodType
        if kind and d.type then
            if B.canGiveBlood(kind, d.type) then d.bags[#d.bags + 1] = { item = bag, type = kind } else d.wrong = d.wrong + 1 end
        end
    end
    return d
end

-- What sits in a place of the body: the part you were born with, or an implant and how it is doing
local function readSlot(B, rec, id)
    local e = rec.slots[id]
    local def = e and B.implants[e.item]
    local o = { id = id, name = word("slot_" .. id), damage = not e and rec.organs and rec.organs[id] or 0, entry = e, def = def }
    if not e then return o end
    o.implant = getItemNameFromFullType(e.item)
    if not def then
        o.state, o.off = "unknown", true
        return o
    end
    o.bio, o.works = def.kind == "bio", B.isWorking(e)
    o.tier = word("tier_" .. B.tierOf(def, e.tier))
    if o.bio and (e.settle or 0) < 100 then o.state, o.settling = "settling, " .. math.floor(e.settle or 0) .. "%", true
    elseif e.off then o.state, o.off = "switched off", true
    elseif (e.cond or 0) <= 0 then o.state, o.broken = "worn out", true
    elseif not o.works then o.state, o.broken = "out of power", true
    elseif e.fault then o.state, o.faulty = "faulty", true
    else o.state = B.needsPower(def) and "power " .. math.floor(e.power or 0) .. "%" or "works" end
    return o
end

local function readLimbs(B, limbs)
    local list = {}
    for _, name in ipairs(limbs and B.TOC_LIMBS or {}) do
        local l = limbs[name]
        if l and l.cut then
            list[#list + 1] = { part = Page.LIMB_PART[name], name = word("limb_" .. name), missing = not l.prosthesis,
                text = l.prosthesis and (l.prostType and getItemNameFromFullType(l.prostType) or "prosthesis") or "missing" }
        end
    end
    return list
end

local WOUNDED_BY = { sight = { 8 }, hearing = { 8 }, consciousness = { 8 }, breathing = { 6 }, pumping = { 6 }, filtering = { 7 }, digestion = { 7 },
    moving = { 11, 12, 13, 14, 15, 16 }, manipulation = { 0, 1, 2, 3, 4, 5 } }

-- Why a part of the overview is below 100
local function whyLow(B, d, cap)
    local why = {}
    for _, o in ipairs(d.organs) do
        if o.damage > 0 and B.ORGANS[o.id] == cap then why[#why + 1] = string.lower(o.name) end
    end
    if cap == "pumping" and d.blood.share < 0.8 or cap == "consciousness" and d.blood.share < 0.6 then why[#why + 1] = "low blood" end
    if cap == "consciousness" and d.concussion then why[#why + 1] = "concussion" end
    local parts, wounds, limbs = d.player:getBodyDamage():getBodyParts(), false, {}
    for _, l in ipairs(d.limbs) do limbs[l.part] = l end
    for _, i in ipairs(WOUNDED_BY[cap] or {}) do
        local part = parts:get(i)
        if limbs[i] then why.limb = true elseif part:getHealth() < 100 or part:getFractureTime() > 0 then wounds = true end
    end
    if why.limb then why[#why + 1] = "lost limb" end
    if wounds then why[#why + 1] = "wounds" end
    return table.concat(why, ", ")
end

function Page.read(player)
    local B = RVFBody
    local rec = B and B.Client and B.Client.get(player)
    if not rec then return nil end
    local limbs = B.tocLimbs(player)
    local d = { player = player, blood = readBlood(B, player, rec, (B.collect(rec))), organs = {}, others = {}, limbs = readLimbs(B, limbs) }
    local own = {}
    for _, id in ipairs(Page.ORGANS) do
        own[id] = true
        if B.slots[id] then d.organs[#d.organs + 1] = readSlot(B, rec, id) end
    end
    for _, id in ipairs(B.slotOrder) do
        if not own[id] and rec.slots[id] then d.others[#d.others + 1] = readSlot(B, rec, id) end
    end
    local left = rec.concussion and rec.concussion - getGameTime():getWorldAgeHours() or 0
    if left > 0 then d.concussion = left end
    local caps = B.capacities(player, rec, limbs)
    d.caps = {}
    for _, cap in ipairs(B.CAPACITIES) do
        local v = caps[cap]
        d.caps[#d.caps + 1] = { id = cap, name = word("cap_" .. cap), value = v, why = v < LOWEST_FINE and whyLow(B, d, cap) or "" }
    end
    return d
end

-- Keeps RVF Body's own panel as the plain layout and draws ours over it
function Page.dress(def)
    if def.id ~= Page.id or def.dressed then return end
    local create, layout = def.create, def.layout
    def.dressed = true
    Page.plain = { create = create, layout = layout }
    def.create = function(player, x, y, w, h) return UI.PartPage.Panel:new(x, y, w, h, player, Page) end
    def.layout = function(panel) panel:layout() end
    def.onShow = function(panel) panel:onShow() end
    def.refresh = function(panel) panel:refresh() end
end

Page.strip = function(d) return UI.BodyBoard.strip(d) end
Page.board = function(ui, d) UI.BodyBoard.draw(ui, d) end
Page.act = function(ui, data) UI.BodyBoard.act(ui, data) end

UI.onTabRegistered(Page.dress)

return Page
