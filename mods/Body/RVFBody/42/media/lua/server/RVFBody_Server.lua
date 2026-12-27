if isClient() then return end
require "RVFBody/Content"
require "RVFBody/ElvenArms"
require "RVFBody/Zombies"
require "RVFBody/Animals"

local B = RVFBody
local S = {}
B.Server = S

local lastSeen = {}
local ALL_PART_FLAGS = 0xFFFFFFFFFFF

local function user(p) return p and tostring(p:getUsername() or "") or "" end
S.user = user

function S.log(p, text)
    print("[RVFBody] " .. user(p) .. ": " .. text)
end

function S.allPlayers()
    local out = {}
    if B.isSingle() then
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            if p then table.insert(out, p) end
        end
        return out
    end
    local list = getOnlinePlayers()
    for i = 0, (list and list:size() or 0) - 1 do
        local p = list:get(i)
        if p then table.insert(out, p) end
    end
    return out
end

function S.players()
    local out = {}
    for _, p in ipairs(S.allPlayers()) do
        if not p:isDead() then table.insert(out, p) end
    end
    return out
end

function S.isPlayer(character)
    for _, p in ipairs(S.allPlayers()) do
        if p == character then return true end
    end
    return false
end

function S.save(username, rec)
    local key = B.key(username)
    ModData.add(key, rec)
    if isServer() then ModData.transmit(key) end
end

local function setAsideUnknown(rec)
    local waiting = rec.waiting or {}
    for slotId, entry in pairs(rec.slots) do
        if not B.implants[entry.item] then waiting[slotId] = entry end
    end
    if table.isempty(waiting) then return end
    local still
    for slotId, entry in pairs(waiting) do
        if not B.implants[entry.item] or rec.slots[slotId] then
            if rec.slots[slotId] == entry then rec.slots[slotId] = nil end
            still = still or {}
            still[slotId] = entry
        else
            rec.slots[slotId] = entry
        end
    end
    rec.waiting = still
end

function S.record(p)
    local u = user(p)
    local key = B.key(u)
    local rec = ModData.get(key)
    local hours = p:getHoursSurvived()
    if type(rec) ~= "table" or rec.v ~= B.VERSION or rec.dead or (rec.seen and hours + 0.5 < rec.seen) then
        rec = B.newRecord()
        lastSeen[u] = nil
        ModData.add(key, rec)
    end
    rec.seen = hours
    rec.heritage = B.heritageOf(p)
    rec.organs = rec.organs or {}
    setAsideUnknown(rec)
    rec.blood = rec.blood or { ml = B.BLOOD_FULL, type = B.rollBloodType(ZombRand(100)) }
    return rec
end

function S.tell(p, textKey, good, arg)
    if B.isSingle() then
        local text = getText(textKey, arg)
        if good then HaloTextHelper.addGoodText(p, text) else HaloTextHelper.addBadText(p, text) end
    else
        sendServerCommand(p, B.MODULE, "msg", { key = textKey, good = good, arg = arg })
    end
end

local function syncStats(p, bits)
    if not isServer() then return end
    local mask = 0
    for name in pairs(bits) do mask = mask + B.statMask(name) end
    if mask > 0 then syncPlayerStats(p, mask) end
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local MUL_STATS = { HUNGER = "hungerMul", THIRST = "thirstMul", PANIC = "panicMul" }

local function applyStats(p, fx)
    local st = p:getStats()
    local u = user(p)
    local seen = lastSeen[u] or {}
    lastSeen[u] = seen
    local bits = {}
    for stat, key in pairs(MUL_STATS) do
        local cs = CharacterStat[stat]
        local cur = st:get(cs)
        local mul = fx[key]
        if mul and mul < 1 and seen[stat] and cur > seen[stat] then
            cur = seen[stat] + (cur - seen[stat]) * math.max(0, mul)
            st:set(cs, cur)
            bits[stat] = true
        end
        seen[stat] = cur
    end
    local endu = st:get(CharacterStat.ENDURANCE)
    local add = (fx.endurance or 0) + ((endu < 0.5) and (fx.enduranceLow or 0) or 0)
    if add > 0 and endu < 1 then
        st:set(CharacterStat.ENDURANCE, clamp(endu + add, 0, 1))
        bits.ENDURANCE = true
    end
    if (fx.stress or 0) > 0 then
        local v = st:get(CharacterStat.STRESS)
        if v > 0 then
            st:set(CharacterStat.STRESS, math.max(0, v - fx.stress))
            bits.STRESS = true
        end
    end
    for stat, amount in pairs(fx.clear or {}) do
        local cs = CharacterStat[stat]
        local v = cs and st:get(cs) or 0
        if v > 0 then
            st:set(cs, math.max(0, v - amount))
            bits[stat] = true
        end
    end
    syncStats(p, bits)
    if (fx.painRelief or 0) > 0 then
        local parts = p:getBodyDamage():getBodyParts()
        for i = 0, parts:size() - 1 do
            local part = parts:get(i)
            local ap = part:getAdditionalPain()
            if ap > 0 then
                part:setAdditionalPain(math.max(0, ap - fx.painRelief))
                if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
            end
        end
    end
end

local function clashes(p, t)
    local def = CharacterTraitDefinition.getCharacterTraitDefinition(t)
    local others = def and def:getMutuallyExclusiveTraits()
    for i = 0, (others and others:size() or 0) - 1 do
        if p:hasTrait(others:get(i)) then return true end
    end
    return false
end

local function applyTraits(p, rec, wanted)
    local changed = false
    for id in pairs(wanted) do
        local t = B.trait(id)
        if t and not rec.granted[id] and not p:hasTrait(t) and not clashes(p, t) then
            p:getCharacterTraits():add(t)
            rec.granted[id] = true
            changed = true
        end
    end
    for id in pairs(rec.granted) do
        if not wanted[id] then
            local t = B.trait(id)
            if t and p:hasTrait(t) then p:getCharacterTraits():remove(t) end
            rec.granted[id] = nil
            changed = true
        end
    end
    if changed and isServer() then sendSyncPlayerFields(p, 2) end
    return changed
end

-- The game does not save the carry base, so a new player object (relog, reload, next character) starts from scratch
local lastCarry = {}

local function applyCarry(p, fx)
    local u = user(p)
    local want = math.floor((fx.carry or 0) + 0.5)
    local last = lastCarry[u]
    local had = (last and last.player == p) and last.amount or 0
    if want == had then return end
    if RVFCarry then
        RVFCarry.refresh(p)
    else
        p:setMaxWeightBase(math.max(1, p:getMaxWeightBase() - had + want))
    end
    lastCarry[u] = { player = p, amount = want }
end

if RVFCarry then
    RVFCarry.addSource("RVFBody", function(p) return B.collect(S.record(p)).carry end)
end

function S.wornImplantItem(p, fullType)
    local worn = p:getWornItems()
    for i = 0, worn:size() - 1 do
        local it = worn:get(i):getItem()
        if it and it:getFullType() == fullType then return it end
    end
end

local function wear(p, fullType)
    local worn = S.wornImplantItem(p, fullType)
    if worn then
        if worn:getCondition() < worn:getConditionMax() then
            worn:setCondition(worn:getConditionMax())
            if isServer() then syncItemFields(p, worn) end
        end
        return
    end
    local inv = p:getInventory()
    local item = inv:getFirstTypeRecurse((fullType:gsub("^RVFBody%.", ""))) or inv:AddItem(fullType)
    if not item then return end
    if isServer() then sendAddItemToContainer(inv, item) end
    p:setWornItem(item:getBodyLocation(), item)
    if isServer() then sendClothing(p, item:getBodyLocation(), item) end
end

-- The implant pieces sit on a slot that holds many items, where removeWornItem does nothing
local function unwear(p, fullType)
    local item = S.wornImplantItem(p, fullType)
    if not item then return end
    local location = item:getBodyLocation()
    p:getWornItems():remove(item)
    p:onWornItemsChanged()
    p:resetModelNextFrame()
    local inv = item:getContainer() or p:getInventory()
    inv:Remove(item)
    if isServer() then
        sendRemoveItemFromContainer(inv, item)
        sendClothing(p, location, nil)
    end
end

local function applyWorn(p, rec)
    for _, def in pairs(B.implants) do
        if def.wornItem then
            local entry = rec.slots[def.slot]
            if entry and entry.item == def.item and B.isWorking(entry) then wear(p, def.wornItem) else unwear(p, def.wornItem) end
        end
    end
end

function S.grantLore(p, rec)
    local key = tostring(rec.heritage) .. ":" .. tostring(rec.genes and rec.genes.level or 1)
    if rec.loreKey == key or not p.getKnownRecipes then return false end
    rec.loreKey = key
    local F = B.fletcher()
    local learned = false
    for _, e in ipairs(B.loreOf(rec)) do
        if e.kind == "recipe" and not p:getKnownRecipes():contains(e.id) then
            p:learnRecipe(e.id)
            learned = true
        elseif e.kind == "technique" and F then
            F.teachTechnique(p, e.id)
        end
    end
    if learned and isServer() then sendSyncPlayerFields(p, 1) end
    return true
end

function S.setGone(p, slotId, gone)
    if p:isDead() then return end
    local rec = S.record(p)
    rec.gone = rec.gone or {}
    rec.gone[slotId] = gone and true or nil
    S.refresh(p, rec)
    S.save(user(p), rec)
end

function S.loseBlood(p, ml)
    if p:isDead() then return end
    local rec = S.record(p)
    rec.blood.ml = clamp(rec.blood.ml - ml, 0, B.BLOOD_FULL)
    S.save(user(p), rec)
end

function S.refresh(p, rec)
    B.noteSlots(user(p), rec)
    S.grantLore(p, rec)
    local fx, traits = B.collect(rec)
    applyStats(p, fx)
    applyCarry(p, fx)
    applyWorn(p, rec)
    return applyTraits(p, rec, traits), fx
end

local SUN_LIMIT = 0.7
local REVERIE_RATE = 0.0035
local REVERIE_ZOMBIE_RANGE = 6

local function addStat(st, bits, stat, amount)
    local cs = CharacterStat[stat]
    local v = st:get(cs)
    st:set(cs, math.max(cs:getMinimumValue(), math.min(cs:getMaximumValue(), v + amount)))
    bits[stat] = true
end

function S.heavyMetalWorn(p)
    local worn, n = p:getWornItems(), 0
    for i = 0, worn:size() - 1 do
        local it = worn:get(i):getItem()
        if it and instanceof(it, "Clothing") and it:hasTag(ItemTag.HAS_METAL) and it:getBiteDefense() >= 30
            and it:getModule() ~= "RVFBody" then
            n = n + 1
        end
    end
    return n
end

function S.hoodUp(p)
    local worn = p:getWornItems()
    for i = 0, worn:size() - 1 do
        local it = worn:get(i):getItem()
        if it and B.isElvenHood(it:getFullType()) then return true end
    end
    return false
end

local DRAWBACKS = {
    ironsick = function(p, st, bits)
        local n = S.heavyMetalWorn(p)
        if n == 0 then return end
        addStat(st, bits, "UNHAPPINESS", 0.15 * n)
        addStat(st, bits, "ENDURANCE", -0.001 * n * B.realTimeScale())
    end,
    sunsore = function(p, st, bits)
        if not p:isOutside() or getClimateManager():getDayLightStrength() <= SUN_LIMIT then return end
        if p:getWornItems():getItem(ItemBodyLocation.EYES) or S.hoodUp(p) then return end
        addStat(st, bits, "UNHAPPINESS", 0.1)
        addStat(st, bits, "STRESS", 0.001)
    end,
}

function S.zombieNear(place, range, counts)
    local cell, x, y, z = getCell(), math.floor(place:getX()), math.floor(place:getY()), math.floor(place:getZ())
    for dx = -range, range do
        for dy = -range, range do
            local sq = cell:getGridSquare(x + dx, y + dy, z)
            local objs = sq and sq:getMovingObjects()
            for i = 0, (objs and objs:size() or 0) - 1 do
                if instanceof(objs:get(i), "IsoZombie") and (not counts or counts(sq)) then return true end
            end
        end
    end
    return false
end

local function reverieTick(p, rec, st, bits)
    local r = rec.reverie
    if not r then return false end
    local why
    if math.abs(p:getX() - r.x) > 0.6 or math.abs(p:getY() - r.y) > 0.6 then
        why = "UI_rvfbody_reverieMoved"
    elseif S.zombieNear(p, REVERIE_ZOMBIE_RANGE) then
        why = "UI_rvfbody_reverieWoken"
    else
        local f = st:get(CharacterStat.FATIGUE)
        st:set(CharacterStat.FATIGUE, math.max(0, f - REVERIE_RATE))
        bits.FATIGUE = true
        if f - REVERIE_RATE <= 0 then why = "UI_rvfbody_reverieDone" end
    end
    if why then
        rec.reverie = nil
        S.tell(p, why, why == "UI_rvfbody_reverieDone")
        return true
    end
    return false
end

function S.addPower(rec, amount)
    local any = false
    for _, entry in pairs(rec.slots) do
        local def = B.implants[entry.item]
        if B.needsPower(def) and (entry.power or 0) < 100 then
            entry.power = clamp((entry.power or 0) + amount, 0, 100)
            any = true
        end
    end
    return any
end

local function sourceEntry(rec, source)
    local entry = rec.slots.power
    local def = entry and B.implants[entry.item]
    if def and def.source == source and B.isWorking(entry) then
        return entry, B.TIERS[B.tierOf(def, entry.tier)].eff
    end
end

local WALK_RATE = 0.04
local WALK_MAX = 1.5
local PORT_RATE = 1.5
local PORT_RANGE = 3
local lastPos = {}

function S.nearPower(p)
    local v = p:getVehicle()
    if v then return v:isEngineRunning() end
    local cell, x, y, z = getCell(), math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ())
    for dx = -PORT_RANGE, PORT_RANGE do
        for dy = -PORT_RANGE, PORT_RANGE do
            local sq = cell:getGridSquare(x + dx, y + dy, z)
            local objs = sq and sq:getObjects()
            for i = 0, (objs and objs:size() or 0) - 1 do
                local o = objs:get(i)
                if instanceof(o, "IsoGenerator") and o:isActivated() then return true end
            end
        end
    end
    return false
end

local function powerSources(p, rec)
    local u = user(p)
    local pos = lastPos[u]
    lastPos[u] = { x = p:getX(), y = p:getY() }
    local entry, eff = sourceEntry(rec, "walk")
    if entry and pos and not p:getVehicle() then
        local d = math.sqrt((p:getX() - pos.x) ^ 2 + (p:getY() - pos.y) ^ 2)
        if d < 30 then return S.addPower(rec, math.min(WALK_MAX, d * WALK_RATE) * eff) end
    end
    entry, eff = sourceEntry(rec, "port")
    if entry and S.nearPower(p) then return S.addPower(rec, PORT_RATE * eff) end
    return false
end

local WET_LIMIT = 40
local WET_DRAIN = 0.3

local function wetDrain(p, rec)
    if not B.sandboxOn("WaterShorts") or p:getStats():get(CharacterStat.WETNESS) < WET_LIMIT then return false end
    local any = false
    for _, entry in pairs(rec.slots) do
        if B.needsPower(B.implants[entry.item]) and not entry.off and (entry.power or 0) > 0 then
            entry.power = math.max(0, entry.power - WET_DRAIN)
            any = true
        end
    end
    return any
end

local healSeen = {}

local function speedUp(p, fx)
    local u = user(p)
    local seen = healSeen[u] or {}
    healSeen[u] = seen
    local parts = p:getBodyDamage():getBodyParts()
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        local key = tostring(i)
        local f, b = part:getFractureTime(), part:getBleedingTime()
        local was = seen[key]
        local nf, nb = f, b
        if was then
            if (fx.fractureHeal or 0) > 0 and f > 0 and was.f > f then nf = math.max(0, f - (was.f - f) * fx.fractureHeal) end
            if (fx.clotting or 0) > 0 and b > 0 and was.b > b then nb = math.max(0, b - (was.b - b) * fx.clotting) end
        end
        if nf ~= f or nb ~= b then
            part:setFractureTime(nf)
            part:setBleedingTime(nb)
            if nb <= 0 and b > 0 then part:setBleeding(false) end
            if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
        end
        seen[key] = { f = nf, b = nb }
    end
end

local PAIN_CAP_BASE = 50

local function capPain(p, fx)
    local cap = PAIN_CAP_BASE * fx.painCapMul
    local parts = p:getBodyDamage():getBodyParts()
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        if part:getAdditionalPain() > cap then
            part:setAdditionalPain(cap)
            if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
        end
    end
end

local SECOND_HEART_AT = 15
local SECOND_HEART_HEAL = 25
local SECOND_HEART_POWER = 50

function S.secondHeart(p, rec)
    local entry = rec.slots.heart
    local def = entry and B.implants[entry.item]
    if not (def and def.effects and def.effects.secondHeart and B.isWorking(entry)) or entry.off then return false end
    local bd = p:getBodyDamage()
    if bd:getOverallBodyHealth() >= SECOND_HEART_AT or (entry.power or 0) < SECOND_HEART_POWER then return false end
    local parts = bd:getBodyParts()
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        if part:getHealth() < 50 then part:AddHealth(SECOND_HEART_HEAL) end
        if part:getBleedingTime() > 0 then part:setBleedingTime(part:getBleedingTime() / 2) end
        if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
    end
    bd:AddGeneralHealth(SECOND_HEART_HEAL)
    entry.power = 0
    S.tell(p, "UI_rvfbody_secondHeart", true)
    S.save(user(p), rec)
    return true
end

local function bodyTick(p, rec, fx)
    local changed = powerSources(p, rec)
    changed = wetDrain(p, rec) or changed
    if (fx.fractureHeal or 0) > 0 or (fx.clotting or 0) > 0 then speedUp(p, fx) end
    if fx.painCapMul and fx.painCapMul < 1 then capPain(p, fx) end
    return S.secondHeart(p, rec) or changed
end

local BLEED_ML = 4
local DEEP_BLEED_ML = 8
local REFILL_ML = 2
local REFILL_MAX_NEED = 0.6
local ORGAN_HIT = 20
local ORGAN_HIT_CHANCE = 50
local HEAD_HIT = 15
local HUGE_HIT = 40
local CONCUSSION_HOURS = { 4, 8 }
local BLACKOUT_COOLDOWN_HOURS = 0.5
local ORGANS_OF = { Torso_Upper = { "heart", "lungs" }, Torso_Lower = { "liver", "kidneys", "stomach" } }
local lastHealth = {}

function S.blackout(p, rec, cause)
    if not B.sandboxOn("Blackouts") then return false end
    local now = getGameTime():getWorldAgeHours()
    if (rec.blackoutAt or -1) + BLACKOUT_COOLDOWN_HOURS > now then return false end
    rec.blackoutAt = now
    local secs = B.sandbox("BlackoutSeconds", 60)
    S.log(p, "blackout of " .. secs .. " s from " .. cause .. ", blood at " .. math.floor(B.bloodPct(rec) * 100) .. "%")
    if B.isSingle() then
        if B.Client and B.Client.blackout then B.Client.blackout(p, secs) end
    else
        sendServerCommand(p, B.MODULE, "blackout", { secs = secs })
    end
    return true
end

function S.concuss(p, rec, cause)
    local hours = CONCUSSION_HOURS[1] + ZombRand(CONCUSSION_HOURS[2] - CONCUSSION_HOURS[1] + 1)
    local brain = rec.slots.brain
    if brain and brain.item == "RVFBody.NeuralRegulator" and B.isWorking(brain) then hours = hours / 2 end
    rec.concussion = math.max(rec.concussion or 0, getGameTime():getWorldAgeHours() + hours)
    S.log(p, "concussion of " .. hours .. " h from " .. cause)
    S.tell(p, "UI_rvfbody_concussed", false)
end

local function bloodMinute(p, rec, fx, st, bits)
    local b = rec.blood
    local before = b.ml
    local parts = p:getBodyDamage():getBodyParts()
    local loss = 0
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        if part:bleeding() and not part:bandaged() then loss = loss + (part:isDeepWounded() and DEEP_BLEED_ML or BLEED_ML) end
    end
    local rt = B.realTimeScale()
    if loss > 0 then
        b.ml = math.max(0, b.ml - loss * rt)
    elseif b.ml < B.BLOOD_FULL and st:get(CharacterStat.HUNGER) < REFILL_MAX_NEED and st:get(CharacterStat.THIRST) < REFILL_MAX_NEED then
        b.ml = math.min(B.BLOOD_FULL, b.ml + REFILL_ML * (1 + (fx.bloodRegen or 0)))
    end
    local pct = B.bloodPct(rec)
    if pct < 0.85 then addStat(st, bits, "ENDURANCE", -0.001 * rt) end
    if pct < 0.7 then addStat(st, bits, "FATIGUE", 0.001) end
    if pct < 0.4 and ZombRand(100) < 25 or pct < 0.55 and ZombRand(100) < 5 then S.blackout(p, rec, "blood loss") end
    return b.ml ~= before
end

local function hitMinute(p, rec)
    local u = user(p)
    local seen = lastHealth[u] or {}
    lastHealth[u] = seen
    local changed = false
    for _, name in ipairs({ "Head", "Torso_Upper", "Torso_Lower" }) do
        local part = p:getBodyDamage():getBodyPart(BodyPartType[name])
        local h = part and part:getHealth() or 100
        local drop = (seen[name] or h) - h
        seen[name] = h
        local cause = name .. " losing " .. math.floor(drop) .. " health"
        if drop >= HUGE_HIT and S.blackout(p, rec, cause) then changed = true end
        if name == "Head" and drop >= HEAD_HIT and not (part:bitten() or part:scratched() or part:isCut()) then
            S.concuss(p, rec, cause)
            changed = true
        elseif ORGANS_OF[name] and drop >= ORGAN_HIT and ZombRand(100) < ORGAN_HIT_CHANCE then
            local list = ORGANS_OF[name]
            local organ = list[ZombRand(#list) + 1]
            local entry = rec.slots[organ]
            if entry then
                entry.cond = clamp((entry.cond or 100) - drop / 2, 0, 100)
            else
                rec.organs[organ] = clamp((rec.organs[organ] or 0) + drop, 0, 100)
                S.tell(p, "UI_rvfbody_organHurt", false, getText("UI_rvfbody_slot_" .. organ))
            end
            changed = true
        end
    end
    return changed
end

local function organMinute(rec, st, bits)
    local o, rt = rec.organs, B.realTimeScale()
    if ((o.heart or 0) >= 50 and not rec.slots.heart) or ((o.lungs or 0) >= 50 and not rec.slots.lungs) then addStat(st, bits, "ENDURANCE", -0.002 * rt) end
    if ((o.liver or 0) >= 50 and not rec.slots.liver) or ((o.kidneys or 0) >= 50 and not rec.slots.kidneys) then addStat(st, bits, "FOOD_SICKNESS", 0.3 * rt) end
    if rec.concussion then
        if rec.concussion <= getGameTime():getWorldAgeHours() then
            rec.concussion = nil
            return true
        end
        addStat(st, bits, "FATIGUE", 0.0015)
        addStat(st, bits, "STRESS", 0.001)
    end
    return false
end

function S.healthMinute(p, rec, fx)
    local st, bits = p:getStats(), {}
    local changed = bloodMinute(p, rec, fx, st, bits)
    changed = hitMinute(p, rec) or changed
    changed = organMinute(rec, st, bits) or changed
    syncStats(p, bits)
    return changed
end

local function organHour(rec)
    for organ, dmg in pairs(rec.organs) do
        rec.organs[organ] = dmg > 1 and dmg - 1 or nil
    end
end

-- The next character of the same player starts a new record, however soon the last one died
function S.markDead(character)
    if not instanceof(character, "IsoPlayer") then return end
    local rec = ModData.get(B.key(user(character)))
    if type(rec) ~= "table" or rec.dead then return end
    rec.dead = true
    S.save(user(character), rec)
end

local calmSaid = {}

function S.animalMinute(p, rec)
    local calm = B.animalCalm(rec)
    if RVFBody_animalCalm then RVFBody_animalCalm(p, calm) end
    if calmSaid[user(p)] ~= calm then
        calmSaid[user(p)] = calm
        if calm > 0 then S.log(p, "animals are calm nearby, strength " .. string.format("%.2f", calm)) end
    end
    if calm <= 0 or p:isRunning() or p:isSprinting() then return end
    local animals = p:getCell():getAnimals()
    for i = 0, animals:size() - 1 do
        local a = animals:get(i)
        if not a:isWild() and not a:isDead() and a:DistTo(p) <= B.CALM_TILES and math.abs(a:getZ() - p:getZ()) < 1 then
            local stress, trust = B.farmMinute(calm, a:getStress(), a:getAcceptanceLevel(p))
            a:changeStress(stress)
            a:setDebugAcceptance(p, trust)
        end
    end
end

local function keepBranchXp(p, rec)
    local branch = B.branchOf(rec)
    for name, mul in pairs(branch and branch.xp or {}) do
        local perk = Perks[name]
        if perk and p:getXp():getMultiplier(perk) < mul then addXpMultiplier(p, perk, mul, 0, 10) end
    end
end

local function everyMinute()
    for _, p in ipairs(S.allPlayers()) do
        if p:isDead() then S.markDead(p) end
    end
    for _, p in ipairs(S.players()) do
        local rec = S.record(p)
        local h = B.heritages[rec.heritage]
        local st, bits = p:getStats(), {}
        local drawback = h and DRAWBACKS[h.drawback]
        if drawback then drawback(p, st, bits) end
        local ended = reverieTick(p, rec, st, bits)
        syncStats(p, bits)
        local changed, fx = S.refresh(p, rec)
        if not table.isempty(rec.slots) and bodyTick(p, rec, fx) then changed = true end
        if S.healthMinute(p, rec, fx) then changed = true end
        if changed or ended or rec.reverie then S.save(user(p), rec) end
        S.animalMinute(p, rec)
        keepBranchXp(p, rec)
        B.dressCarried(p)
    end
end

-- In a crash the game's damage is 3 for each m/s of speed lost: 25 is 19 mph, 45 is 34 mph.
local MPH_PER_CRASH_DAMAGE = 0.746
local CONCUSSION_MAX = 90
local CONCUSSING = {
    CARCRASHDAMAGE = { from = 25, base = 0 },
    FALLDOWN = { from = 15, base = 0 },
    CARHITDAMAGE = { from = 10, base = CONCUSSION_MAX },
}
local CONCUSSION_PER_POINT = 1.5
local LOG_HIT_FROM = 10
local CAR_HITS_OFF = 1

function S.concussionChance(damageType, damage)
    local rule = CONCUSSING[damageType]
    if not rule or (damage or 0) < rule.from then return 0 end
    if damageType == "CARHITDAMAGE" and SandboxVars.DamageToPlayerFromHitByACar == CAR_HITS_OFF then return 0 end
    return math.min(CONCUSSION_MAX, rule.base + (damage - rule.from) * CONCUSSION_PER_POINT)
end

local function hitText(damageType, damage)
    local text = damageType .. " " .. math.floor(damage)
    if damageType ~= "CARCRASHDAMAGE" then return text end
    return text .. " (" .. math.floor(damage * MPH_PER_CRASH_DAMAGE + 0.5) .. " mph lost)"
end

local function onPlayerGetDamage(character, damageType, damage)
    if not instanceof(character, "IsoPlayer") or not S.isPlayer(character) then return end
    if CONCUSSING[damageType] and (damage or 0) >= LOG_HIT_FROM then
        local cause, chance = hitText(damageType, damage), S.concussionChance(damageType, damage)
        if damageType == "CARCRASHDAMAGE" and RVFSeatBelts then chance = chance * RVFSeatBelts.concussionShare(character) end
        S.log(character, cause .. ", concussion chance " .. math.floor(chance) .. "%")
        if ZombRand(100) < chance then
            local rec = S.record(character)
            S.concuss(character, rec, cause)
            S.save(user(character), rec)
        end
    end
    if character:getBodyDamage():getOverallBodyHealth() >= SECOND_HEART_AT then return end
    S.secondHeart(character, S.record(character))
end

function S.startReverie(p)
    local rec = S.record(p)
    local h = B.heritages[rec.heritage]
    if not h or not h.reverie or rec.reverie then return false end
    if S.zombieNear(p, REVERIE_ZOMBIE_RANGE) then
        S.tell(p, "UI_rvfbody_reverieWoken", false)
        return false
    end
    rec.reverie = { x = p:getX(), y = p:getY() }
    S.tell(p, "UI_rvfbody_reverieStart", true)
    S.save(user(p), rec)
    return true
end

function S.chooseBranch(p, branchId)
    local rec = S.record(p)
    if not B.canChooseBranch(rec, branchId) then return false end
    rec.branch = branchId
    keepBranchXp(p, rec)
    S.tell(p, "UI_rvfbody_branchChosen", true, getText("UI_rvfbody_branch_" .. branchId))
    S.refresh(p, rec)
    S.save(user(p), rec)
    return true
end

local function fadingHour(p, rec)
    local st, bits = p:getStats(), {}
    if p:isOutside() then
        rec.indoorHrs = 0
        if st:get(CharacterStat.UNHAPPINESS) > 0 then addStat(st, bits, "UNHAPPINESS", -3) end
    else
        rec.indoorHrs = (rec.indoorHrs or 0) + 1
        if rec.indoorHrs > 8 then addStat(st, bits, "UNHAPPINESS", 2) end
    end
    syncStats(p, bits)
end

local function addGenes(p, rec, amount)
    local h = B.heritages[rec.heritage]
    if not h or not h.maxLevel or amount <= 0 then return end
    local g = rec.genes
    if g.level >= h.maxLevel then return end
    local branch = B.branchOf(rec)
    g.xp = g.xp + amount * (branch and branch.genesMul or 1)
    while g.level < h.maxLevel and g.xp >= B.levelNeed(g.level) do
        g.xp = g.xp - B.levelNeed(g.level)
        g.level = g.level + 1
        S.tell(p, "UI_rvfbody_levelUp", true, tostring(g.level))
    end
end

local function everyTenMinutes()
    local speed = B.sandbox("GeneticsSpeed", 1)
    for _, p in ipairs(S.players()) do
        if p:isOutside() then addGenes(p, S.record(p), speed) end
    end
end

local OVER_STRESS = 0.02
local OVER_PAIN = 5
local ANTI_REJECTION_HOURS = 24

function S.overCapacity(p, rec)
    return B.load(rec, B.tocLimbs(p)) - B.capacity(p)
end

local function overloadHour(p, rec, over)
    local st, bits = p:getStats(), {}
    addStat(st, bits, "STRESS", OVER_STRESS * over)
    syncStats(p, bits)
    if ZombRand(4) ~= 0 then return end
    local slots = {}
    for slotId in pairs(rec.slots) do table.insert(slots, slotId) end
    if #slots == 0 then return end
    local part = B.bodyPartFor(p, slots[ZombRand(#slots) + 1])
    if not part then return end
    part:setAdditionalPain(part:getAdditionalPain() + OVER_PAIN * over)
    if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
    S.tell(p, "UI_rvfbody_overloaded", false)
end

local function rejectionRisk(rec, entry, over)
    local risk = B.sandbox("RejectionChance", 0.5) * (1 - (entry.q or 0.5))
    if over > 0 then risk = risk * (1 + over / 4) end
    if (rec.antiRej or 0) > getGameTime():getWorldAgeHours() then risk = risk / 3 end
    return risk
end

local function reject(p, rec, slotId, entry)
    rec.slots[slotId] = nil
    local part = B.bodyPartFor(p, slotId)
    if part then
        part:setAdditionalPain(part:getAdditionalPain() + 40)
        part:setInfectedWound(true)
        part:setWoundInfectionLevel(math.max(part:getWoundInfectionLevel(), 2))
        if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
    end
    S.tell(p, "UI_rvfbody_rejected", false, getItemNameFromFullType(entry.item))
end

local FAULT_CHANCE = 3
local TWITCH_PAIN = 15
local STATIC_RADIUS = 25
local SHORT_WET = 70
local SHORT_CHANCE = 10
local SHORT_PAIN = 15

local function faultHour(p, slotId, entry)
    if not entry.fault or entry.fault == "leak" or ZombRand(FAULT_CHANCE) ~= 0 then return end
    if entry.fault == "twitch" then
        local part = B.bodyPartFor(p, slotId)
        if part then
            part:setAdditionalPain(part:getAdditionalPain() + TWITCH_PAIN)
            if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
        end
        local st, bits = p:getStats(), {}
        addStat(st, bits, "ENDURANCE", -0.1)
        syncStats(p, bits)
    else
        addSound(p, math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ()), STATIC_RADIUS, STATIC_RADIUS)
    end
    S.tell(p, "UI_rvfbody_faultAct_" .. entry.fault, false, getItemNameFromFullType(entry.item))
end

local function shortHour(p, slotId, entry)
    if not B.needsPower(B.implants[entry.item]) or not B.sandboxOn("WaterShorts") then return end
    if p:getStats():get(CharacterStat.WETNESS) < SHORT_WET or ZombRand(100) >= SHORT_CHANCE then return end
    entry.power = 0
    entry.cond = clamp((entry.cond or 100) - 10, 0, 100)
    local part = B.bodyPartFor(p, slotId)
    if part then
        part:setAdditionalPain(part:getAdditionalPain() + SHORT_PAIN)
        if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
    end
    S.tell(p, "UI_rvfbody_shorted", false, getItemNameFromFullType(entry.item))
end

local METABOLIC_HUNGER = 0.03
local METABOLIC_POWER = 6
local METABOLIC_MAX_HUNGER = 0.6

local function metabolicHour(p, rec)
    local entry, eff = sourceEntry(rec, "food")
    if not entry then return end
    local st = p:getStats()
    if st:get(CharacterStat.HUNGER) >= METABOLIC_MAX_HUNGER then return end
    if S.addPower(rec, METABOLIC_POWER * eff) then
        local bits = {}
        addStat(st, bits, "HUNGER", METABOLIC_HUNGER)
        syncStats(p, bits)
    end
end

local function everyHour()
    local drainMul = B.sandbox("PowerDrain", 1)
    local speed = B.sandbox("GeneticsSpeed", 1)
    for _, p in ipairs(S.players()) do
        local rec = S.record(p)
        local over = S.overCapacity(p, rec)
        for slotId, entry in pairs(rec.slots) do
            local def = B.implants[entry.item]
            if def.kind == "cyber" then
                if not entry.off then
                    local before = entry.power or 0
                    local leak = entry.fault == "leak" and 2 or 1
                    entry.power = clamp(before - (def.drain or 1) * drainMul * leak, 0, 100)
                    local grade = B.TIERS[B.tierOf(def, entry.tier)]
                    local worked = (entry.cond or 100) > 0
                    entry.cond = clamp((entry.cond or 100) - (def.wear or 0) * grade.wear + (grade.mendsPerHour or 0), 0, 100)
                    if worked and entry.cond <= 0 then S.tell(p, "UI_rvfbody_wornOut", false, getItemNameFromFullType(entry.item)) end
                    if B.needsPower(def) and before > 0 and entry.power <= 0 then S.tell(p, "UI_rvfbody_noPower", false, getItemNameFromFullType(entry.item)) end
                    faultHour(p, slotId, entry)
                    shortHour(p, slotId, entry)
                end
            elseif (entry.settle or 0) < 100 then
                entry.hrs = (entry.hrs or 0) + 1
                entry.settle = math.min(100, entry.hrs * 100 / (def.settleHours or 72))
                if ZombRandFloat(0, 100) < rejectionRisk(rec, entry, over) then
                    reject(p, rec, slotId, entry)
                elseif entry.settle >= 100 then
                    S.tell(p, "UI_rvfbody_settled", true, getItemNameFromFullType(entry.item))
                end
            end
        end
        if over > 0 then overloadHour(p, rec, over) end
        metabolicHour(p, rec)
        organHour(rec)
        addGenes(p, rec, speed)
        local h = B.heritages[rec.heritage]
        if h and h.drawback == "fading" then fadingHour(p, rec) end
        S.refresh(p, rec)
        S.save(user(p), rec)
    end
end

local function takeItem(character, item)
    local inv = item:getContainer() or character:getInventory()
    inv:Remove(item)
    if isServer() then sendRemoveItemFromContainer(inv, item) end
end

function B.markTier(item, tier)
    local def = B.implants[item:getFullType()]
    if not def or def.kind == "bio" or def.legend then return end
    tier = B.tierOf(def, tier)
    item:getModData()[B.TIER_ITEM_KEY] = tier
    item:setName(getItemNameFromFullType(item:getFullType()) .. " (" .. getText("UI_rvfbody_tier_" .. tier) .. ")")
    item:setCustomName(true)
    B.dress(item)
end

local function giveItem(character, fullType, cond, tier, fault)
    local inv = character:getInventory()
    local item = inv:AddItem(fullType)
    if item then
        item:setCondition(math.floor(clamp(cond or 100, 1, 100)))
        if tier then B.markTier(item, tier) end
        B.dress(item, true)
        if fault then item:getModData()[B.FAULT_ITEM_KEY] = fault end
        if isServer() then sendAddItemToContainer(inv, item) end
    end
    return item
end

local function useTools(tools)
    if tools.kit then
        tools.kit:UseAndSync()
    elseif tools.suture then
        tools.suture:UseAndSync()
    end
    if tools.sterile and tools.sterile:getType() == "AlcoholWipes" then tools.sterile:UseAndSync() end
end

local function wound(patient, slotId, failed, sterile)
    local part = B.bodyPartFor(patient, slotId)
    if not part then return end
    if failed then
        part:generateDeepWound()
        part:setAdditionalPain(part:getAdditionalPain() + 60)
    else
        part:setCut(true)
        part:setAdditionalPain(part:getAdditionalPain() + 30)
    end
    if not sterile and ZombRand(4) == 0 then
        part:setInfectedWound(true)
        part:setWoundInfectionLevel(math.max(part:getWoundInfectionLevel(), 1))
    end
    if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
end
S.wound = wound

local CRUDE_FAULT_CHANCE = 25
local ROUGH_HANDLING = 40
local LEGEND_MIN_COND = 10

local function condAfterDamage(def, cond, damage)
    return def.legend and math.max(LEGEND_MIN_COND, cond - damage) or cond - damage
end

function S.changeImplant(holder, patient, item, implantType, slotId, mode, chance, ok)
    local rec, def = S.record(patient), B.implants[implantType]
    local news, good
    if mode == "install" then
        local cond = item:getCondition()
        local tier = B.itemTier(item)
        local fault = item:getModData()[B.FAULT_ITEM_KEY]
        takeItem(holder, item)
        local seatFaulty = not ok and def.kind == "cyber" and ZombRand(100) < B.sandbox("FaultChance", 40) * B.TIERS[tier].faults
        if ok or seatFaulty then
            if def.kind == "cyber" and not fault and (seatFaulty or (tier == "crude" and ZombRand(100) < CRUDE_FAULT_CHANCE)) then
                fault = B.FAULTS[ZombRand(#B.FAULTS) + 1]
            end
            rec.slots[slotId] = { item = implantType, cond = cond, tier = tier, power = def.kind == "cyber" and 50 or nil,
                settle = def.kind == "bio" and 0 or nil, q = chance / 100, fault = fault, at = getGameTime():getWorldAgeHours() }
            news, good = fault and "UI_rvfbody_installedFaulty" or "UI_rvfbody_installed", not fault
        else
            local left = condAfterDamage(def, cond, ROUGH_HANDLING)
            if left > 0 then giveItem(holder, implantType, left, tier, fault) end
            news, good = "UI_rvfbody_failed", false
        end
    else
        local entry = rec.slots[slotId]
        rec.slots[slotId] = nil
        local cond = ok and (entry.cond or 100) or condAfterDamage(def, entry.cond or 100, ROUGH_HANDLING)
        if ok or cond > 0 then giveItem(holder, implantType, cond, entry.tier, entry.fault) end
        news, good = ok and "UI_rvfbody_removed" or "UI_rvfbody_removedBadly", ok
    end
    S.refresh(patient, rec)
    S.save(user(patient), rec)
    return news, good
end

function S.operate(surgeon, patient, item, slotId, mode)
    local tools = B.findTools(surgeon)
    if not tools.ok then return false end
    local rec = S.record(patient)
    local implantType = mode == "install" and item and item:getFullType() or (rec.slots[slotId] and rec.slots[slotId].item)
    if not implantType then return false end
    if mode == "install" then
        local can, why = B.canInstall(rec, implantType, patient)
        if not can then
            S.tell(surgeon, why, false)
            return false
        end
        slotId = B.implants[implantType].slot
    end
    local chance = B.chance(surgeon, patient, slotId, implantType, tools)
    local ok = ZombRand(100) < chance
    useTools(tools)
    wound(patient, slotId, not ok, tools.sterile ~= nil)
    addXp(surgeon, Perks.Doctor, ok and 25 or 10)
    local news, good = S.changeImplant(surgeon, patient, item, implantType, slotId, mode, chance, ok)
    S.tell(patient, news, good, getItemNameFromFullType(implantType))
    return ok
end

function S.charge(p)
    local inv = p:getInventory()
    local battery = inv:getFirstTypeRecurse("Battery")
    if not battery or battery:getCurrentUsesFloat() <= 0 then
        S.tell(p, "UI_rvfbody_noBattery", false)
        return
    end
    local rec = S.record(p)
    local gain = 60 * battery:getCurrentUsesFloat()
    local any = false
    for _, entry in pairs(rec.slots) do
        local def = B.implants[entry.item]
        if B.needsPower(def) and (entry.power or 0) < 100 then
            entry.power = clamp((entry.power or 0) + gain, 0, 100)
            any = true
        end
    end
    if not any then return end
    takeItem(p, battery)
    S.tell(p, "UI_rvfbody_charged", true)
    S.refresh(p, rec)
    S.save(user(p), rec)
end

function S.toggle(p, slotId)
    local rec = S.record(p)
    local entry = rec.slots[slotId]
    local def = entry and B.implants[entry.item]
    if not def or def.kind ~= "cyber" then return false end
    entry.off = not entry.off or nil
    S.tell(p, entry.off and "UI_rvfbody_turnedOff" or "UI_rvfbody_turnedOn", not entry.off, getItemNameFromFullType(entry.item))
    S.refresh(p, rec)
    S.save(user(p), rec)
    return true
end

function S.repair(p, slotId)
    local rec = S.record(p)
    local entry = rec.slots[slotId]
    local def = entry and B.implants[entry.item]
    local kit = p:getInventory():getFirstTypeRecurse(B.REPAIR_KIT_TYPE)
    if not def or def.kind ~= "cyber" or def.legend or not kit or kit:getCurrentUsesFloat() <= 0 then return false end
    local beyondSkill = entry.fault and p:getPerkLevel(Perks.Electricity) < B.FIX_FAULT_SKILL
    if beyondSkill and (entry.cond or 0) >= 100 then
        S.tell(p, "UI_rvfbody_faultSkill", false, tostring(B.FIX_FAULT_SKILL))
        return false
    end
    local gain = 15 + 5 * p:getPerkLevel(Perks.Electricity) + 2 * p:getPerkLevel(Perks.Doctor)
    entry.cond = clamp((entry.cond or 0) + gain, 0, 100)
    local news = beyondSkill and "UI_rvfbody_repairedNotFault" or entry.fault and "UI_rvfbody_faultFixed" or "UI_rvfbody_repaired"
    if not beyondSkill then entry.fault = nil end
    kit:UseAndSync()
    addXp(p, Perks.Electricity, 5)
    S.tell(p, news, true, getItemNameFromFullType(entry.item))
    S.refresh(p, rec)
    S.save(user(p), rec)
    return true
end

local function rollImplant(body)
    local md = B.corpseData(body)
    if md and (md[B.CORPSE_IMPLANT_KEY] or md[B.CORPSE_ROLLED_KEY]) then return end
    local outfit = body:getOutfitName()
    if not B.zombiePool(outfit) then return end
    md = body:getModData()
    md[B.CORPSE_ROLLED_KEY] = true
    md[B.CORPSE_IMPLANT_KEY] = B.rollZombieImplant(outfit, B.sandbox("ZombieImplants", 1))
end

local function besideCorpse(character, corpse)
    return corpse ~= nil and corpse:getStaticMovingObjectIndex() >= 0 and not corpse:isAnimal()
        and math.abs(corpse:getZ() - character:getZ()) < 1 and corpse:DistTo(character) <= B.SURGERY_RANGE
end

function S.searchCorpse(character, corpse)
    if not besideCorpse(character, corpse) then return false end
    rollImplant(corpse)
    local md = corpse:getModData()
    md[B.CORPSE_SEARCHED_KEY] = true
    local found = md[B.CORPSE_IMPLANT_KEY]
    local def = found and B.implants[found.item]
    if isServer() then corpse:transmitModData() end
    S.tell(character, def and ("UI_rvfbody_scar_" .. def.slot) or "UI_rvfbody_noScar", def ~= nil)
    return def ~= nil
end

function S.dissect(character, corpse)
    local md = besideCorpse(character, corpse) and B.corpseData(corpse)
    local found = md and md[B.CORPSE_SEARCHED_KEY] and md[B.CORPSE_IMPLANT_KEY]
    local tools = B.findTools(character)
    if not (found and B.implants[found.item] and B.canDissect(tools)) then return false end
    local ok = ZombRand(100) < B.dissectChance(character, tools)
    md[B.CORPSE_IMPLANT_KEY] = nil
    if isServer() then corpse:transmitModData() end
    addXp(character, Perks.Doctor, ok and 15 or 5)
    local cond = (found.cond or 50) - (ok and 0 or B.CUT_DAMAGE)
    local name = getItemNameFromFullType(found.item)
    if cond <= 0 then
        S.tell(character, "UI_rvfbody_cutRuined", false, name)
        return false
    end
    giveItem(character, found.item, cond, found.tier, found.fault)
    S.tell(character, ok and "UI_rvfbody_cutOut" or "UI_rvfbody_cutDamaged", ok, name)
    return ok
end

function RVFBody_OnAntiRejection(item, character)
    if not character then return end
    local rec = S.record(character)
    rec.antiRej = getGameTime():getWorldAgeHours() + ANTI_REJECTION_HOURS
    S.tell(character, "UI_rvfbody_antiRejection", true)
    S.save(user(character), rec)
end

local DRAW_MIN_PCT = 0.8
local REACTION_SICKNESS = 40

function S.drawBlood(surgeon, patient, bag)
    local rec = S.record(patient)
    if not bag or bag:getType() ~= B.BLOOD_BAG_EMPTY_TYPE or B.bloodPct(rec) < DRAW_MIN_PCT then
        S.tell(surgeon, "UI_rvfbody_cantDraw", false)
        return false
    end
    rec.blood.ml = rec.blood.ml - B.BLOOD_BAG_ML
    takeItem(surgeon, bag)
    local inv = surgeon:getInventory()
    local full = inv:AddItem(B.BLOOD_BAG_FULL_TYPE)
    if full then
        full:getModData().RVFBodyBloodType = rec.blood.type
        full:setName(getItemNameFromFullType(B.BLOOD_BAG_FULL_TYPE) .. " (" .. rec.blood.type .. ")")
        full:setCustomName(true)
        if isServer() then sendAddItemToContainer(inv, full) end
    end
    addXp(surgeon, Perks.Doctor, 5)
    S.tell(patient, "UI_rvfbody_bloodDrawn", true, rec.blood.type)
    S.save(user(patient), rec)
    return true
end

function S.transfuse(surgeon, patient, bag)
    local donor = bag and bag:getFullType() == B.BLOOD_BAG_FULL_TYPE and bag:getModData().RVFBodyBloodType
    if not donor then return false end
    local rec = S.record(patient)
    takeItem(surgeon, bag)
    addXp(surgeon, Perks.Doctor, 5)
    if B.canGiveBlood(donor, rec.blood.type) then
        rec.blood.ml = math.min(B.BLOOD_FULL, rec.blood.ml + B.BLOOD_BAG_ML)
        S.tell(patient, "UI_rvfbody_transfused", true, donor)
    else
        local st, bits = patient:getStats(), {}
        addStat(st, bits, "FOOD_SICKNESS", REACTION_SICKNESS)
        syncStats(patient, bits)
        S.tell(patient, "UI_rvfbody_transfusionReaction", false, donor)
    end
    S.save(user(patient), rec)
    return true
end

B.START_WINDOW_HOURS = 1

function S.grantStartingImplants(p, types)
    local rec = S.record(p)
    if rec.started or p:getHoursSurvived() > B.START_WINDOW_HOURS then return {} end
    rec.started = true
    local done, limbs, cap = {}, B.tocLimbs(p), B.capacity(p)
    for _, t in ipairs(type(types) == "table" and types or {}) do
        local def = B.implants[tostring(t)]
        if def and B.canStartWith(rec.heritage, def.item) and B.canInstall(rec, def.item)
            and B.load(rec, limbs) + B.strain(def) <= cap then
            rec.slots[def.slot] = { item = def.item, cond = 100, tier = B.tierOf(def), q = 1,
                power = def.kind == "cyber" and 100 or nil, settle = def.kind == "bio" and 100 or nil,
                at = getGameTime():getWorldAgeHours() }
            table.insert(done, def.item)
        end
    end
    S.refresh(p, rec)
    S.save(user(p), rec)
    return done
end

B.LOOK_KEYS = { body = "^[%w_]+$", ears = "^[%w_]+$", skin = "^[%w_]+/?[%w_]*$", height = "^%d%d%d?$" }

function S.singStave(p, itemId, wood)
    local F = B.fletcher()
    local item = F and p:getInventory():getItemWithIDRecursiv(tonumber(itemId) or -1)
    if not (item and B.ELVEN_STAVES[item:getFullType()]) then return false end
    local known = false
    for _, id in ipairs(B.songsOf(S.record(p))) do
        if id == wood then known = true end
    end
    if not known or not F.setWood(item, wood) then return false end
    if isServer() and syncItemModData then syncItemModData(p, item) end
    S.tell(p, "UI_rvfbody_sungStave", true, F.woodName(wood))
    return true
end

function S.setLook(p, look)
    if type(look) ~= "table" then return false end
    local rec = S.record(p)
    rec.look = rec.look or {}
    for k, pattern in pairs(B.LOOK_KEYS) do
        local v = look[k]
        if type(v) == "string" and #v <= 40 and v:match(pattern) then rec.look[k] = v end
    end
    if rec.look.height then
        local range = B.heightRange(rec.heritage)
        rec.look.height = string.format("%d", clamp(tonumber(rec.look.height), range.min, range.max))
    end
    S.save(user(p), rec)
    return true
end

local CONSENT_MODES = { install = true, remove = true, draw = true, transfuse = true }
local asks, consents = {}, {}

local function inReach(surgeon, patient)
    return math.floor(surgeon:getZ()) == math.floor(patient:getZ()) and surgeon:DistTo(patient) <= B.SURGERY_RANGE + 1
end

local function askedFor(patient, mode, args)
    if mode == "install" then
        local def = B.implants[tostring(args.item)]
        return def and def.slot, def and def.item
    end
    if mode == "remove" then
        local slotId = tostring(args.slot)
        local entry = S.record(patient).slots[slotId]
        return entry and slotId, entry and entry.item
    end
    return "blood", nil
end

local function heldByAnother(entry, surgeon, patient)
    if not entry or entry.by == user(surgeon) or getTimestampMs() - entry.at > B.CONSENT_MS then return false end
    for _, p in ipairs(S.players()) do
        if user(p) == entry.by then return inReach(p, patient) end
    end
    return false
end

function S.ask(surgeon, args)
    local patient = getPlayerByOnlineID(tonumber(args.patient) or -1)
    local mode = tostring(args.mode)
    if not patient or patient == surgeon or patient:isDead() or not CONSENT_MODES[mode] or not inReach(surgeon, patient) then return false end
    local slotId, implantType = askedFor(patient, mode, args)
    if not slotId then return false end
    if heldByAnother(asks[user(patient)], surgeon, patient) or heldByAnother(consents[user(patient)], surgeon, patient) then
        S.tell(surgeon, "UI_rvfbody_patientBusy", false)
        return false
    end
    asks[user(patient)] = { by = user(surgeon), mode = mode, slot = slotId, at = getTimestampMs() }
    sendServerCommand(patient, B.MODULE, "ask", { from = surgeon:getOnlineID(), name = surgeon:getDisplayName(), mode = mode, item = implantType })
    return true
end

function S.answer(patient, args)
    local surgeon = getPlayerByOnlineID(tonumber(args.from) or -1)
    local ask = asks[user(patient)]
    if not surgeon or not ask or ask.by ~= user(surgeon) or getTimestampMs() - ask.at > B.CONSENT_MS then return false end
    asks[user(patient)] = nil
    local yes = args.yes == true
    if yes then consents[user(patient)] = { by = ask.by, mode = ask.mode, slot = ask.slot, at = getTimestampMs() } end
    sendServerCommand(surgeon, B.MODULE, "answer", { patient = patient:getOnlineID(), yes = yes })
    return true
end

function S.mayOperate(surgeon, patient, mode, slotId)
    if not patient or patient:isDead() then return false end
    if surgeon == patient then return true end
    local c = consents[user(patient)]
    if not (c and c.by == user(surgeon) and c.mode == mode and c.slot == slotId and getTimestampMs() - c.at <= B.CONSENT_MS) then
        S.tell(surgeon, "UI_rvfbody_noConsent", false)
        return false
    end
    consents[user(patient)] = nil
    return inReach(surgeon, patient)
end

local function onClientCommand(module, command, p, args)
    if module ~= B.MODULE or not p then return end
    if command == "hello" then
        S.save(user(p), S.record(p))
        sendServerCommand(p, B.MODULE, "hello", { name = user(p) })
        S.log(p, "joined, record sent")
    elseif command == "charge" then
        S.charge(p)
    elseif command == "branch" and type(args) == "table" then
        S.chooseBranch(p, tostring(args.id))
    elseif command == "reverie" then
        S.startReverie(p)
    elseif command == "startImplants" and type(args) == "table" then
        S.grantStartingImplants(p, args.types)
    elseif command == "look" then
        S.setLook(p, args)
    elseif command == "sing" and type(args) == "table" then
        S.singStave(p, args.item, tostring(args.wood))
    elseif command == "toggle" and type(args) == "table" then
        S.toggle(p, tostring(args.slot))
    elseif command == "ask" and type(args) == "table" then
        S.ask(p, args)
    elseif command == "answer" and type(args) == "table" then
        S.answer(p, args)
    end
end

local function logSettings()
    local list = {}
    for name, value in pairs(SandboxVars.RVFBody or {}) do table.insert(list, name .. "=" .. tostring(value)) end
    table.sort(list)
    print("[RVFBody] settings: " .. table.concat(list, " "))
end

Events.OnGameStart.Add(logSettings)
Events.OnServerStarted.Add(logSettings)
Events.OnClientCommand.Add(onClientCommand)
Events.EveryOneMinute.Add(everyMinute)
Events.EveryTenMinutes.Add(everyTenMinutes)
Events.EveryHours.Add(everyHour)
Events.OnPlayerGetDamage.Add(onPlayerGetDamage)
Events.OnCharacterDeath.Add(S.markDead)
Events.OnZombieDead.Add(rollImplant)
