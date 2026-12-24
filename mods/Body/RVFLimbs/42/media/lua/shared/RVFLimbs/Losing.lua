require "RVFBody/Content"
require "RVFLimbs/Catalogue"

local L = RVFLimbs
local B = RVFBody

local BANDS = { "Base.Belt2", "Base.RopeBelt", "Base.LeatherStrips", "Base.RippedSheets" }
local STICKS = { "Base.WoodenStick2", "Base.TreeBranch2", "Base.Screwdriver" }
local SAWS = { "SAW", "SMALL_SAW", "METAL_SAW", "CRUDE_SAW" }
local BLADES = { "SHARP_KNIFE", "MEAT_CLEAVER" }

-- Chance in 100 that the cut stops a bite's infection, by hours since the bite.
local CURE = { { 0.25, 95 }, { 0.5, 85 }, { 1, 65 }, { 3, 30 }, { 12, 5 } }
local FEVER = 25

L.fromServer = {}

function L.option(name, default)
    local options = SandboxVars and SandboxVars.RVFLimbs
    if options and options[name] ~= nil then return options[name] end
    return default
end

-- What we keep of a player beside RVF Body's record: straps, healing stumps, who may cut.
function L.state(player)
    local states = isClient() and L.fromServer or ModData.getOrCreate(L.MODULE)
    return states[player:getUsername()] or {}
end

function L.record(player)
    if isClient() then return B.Client.get(player) end
    return B.Server.record(player)
end

local function entry(state, kind, slot) return state[kind] and state[kind][slot.id] end
function L.strapped(player, slot) return entry(L.state(player), "strap", slot) end
function L.healing(player, slot) return entry(L.state(player), "stump", slot) end
function L.cutHigh(player, slot) return entry(L.state(player), "high", slot) end

function L.isOwn(record, slot)
    return not (record.gone and record.gone[slot.id] or record.slots and record.slots[slot.id])
end

function L.works(record, slot)
    local strength = B.limbStrength(record, slot.cap, slot.side)
    return strength == nil or strength > 0
end

function L.workingHands(record, without)
    local hands = 0
    for _, slot in ipairs(L.SLOTS) do
        if slot.kind == "Arm" and slot ~= without and L.works(record, slot) then hands = hands + 1 end
    end
    return hands
end

function L.parts(player, slot)
    local body = player:getBodyDamage()
    local function part(name) return body:getBodyPart(BodyPartType[name]) end
    return { upper = part(slot.upperSkin[1]), lower = part(slot.upperSkin[2]), tip = part(slot.tipSkin[1]) }
end

function L.stumpPart(player, slot)
    local parts = L.parts(player, slot)
    return L.cutHigh(player, slot) and parts.upper or parts.lower
end

function L.slotOfPart(bodyPart)
    for _, slot in ipairs(L.SLOTS) do
        for _, name in ipairs({ slot.upperSkin[1], slot.upperSkin[2], slot.tipSkin[1] }) do
            if bodyPart:getType() == BodyPartType[name] then return slot end
        end
    end
end

local function firstOf(find, names)
    for _, name in ipairs(names) do
        local item = find(name)
        if item then return item end
    end
end

function L.tools(player)
    local inventory = player:getInventory()
    local function free(item) return not item:isBroken() and not player:isEquippedClothing(item) end
    local function tagged(name) return inventory:getFirstTagEvalRecurse(ItemTag[name], free) end
    local function typed(name) return inventory:getFirstTypeEvalRecurse(name, free) end
    return { saw = firstOf(tagged, SAWS), blade = firstOf(tagged, BLADES), axe = tagged("CHOP_TREE"),
        band = firstOf(typed, BANDS), stick = firstOf(typed, STICKS) }
end

function L.mayCut(doctor, patient, slot)
    if doctor == patient or not isMultiplayer() then return true end
    local yes = L.state(patient).allow
    return yes ~= nil and yes.by == doctor:getUsername() and yes.slot == slot.id and getGameTime():getWorldAgeHours() < yes.till
end

local function whoCan(doctor, patient, slot)
    local record = L.record(doctor)
    return record ~= nil and L.workingHands(record, doctor == patient and slot or nil) > 0
end

-- Why it can't be done, as a text key; nil when it can.
function L.strapProblem(doctor, patient, slot)
    local record = L.record(patient)
    if not record or record.dead or patient:isDead() then return "UI_RVFLimbs_NotNow" end
    if record.slots and record.slots[slot.id] then return "UI_RVFLimbs_NotFlesh" end
    if L.strapped(patient, slot) then return "UI_RVFLimbs_StrappedAlready" end
    if not whoCan(doctor, patient, slot) then return "UI_RVFLimbs_NeedHand" end
end

function L.cutProblem(doctor, patient, slot)
    local record = L.record(patient)
    if not record or record.dead or patient:isDead() then return "UI_RVFLimbs_NotNow" end
    if not L.option("AllowCutting", true) then return "UI_RVFLimbs_TurnedOff" end
    if not L.isOwn(record, slot) then return "UI_RVFLimbs_NotFlesh" end
    if not whoCan(doctor, patient, slot) then return "UI_RVFLimbs_NeedHand" end
end

local function infected(part) return part:IsInfected() or part:bitten() end

local function onlyIn(player, slot)
    local mine = {}
    for _, part in pairs(L.parts(player, slot)) do mine[part:getType()] = true end
    local parts = player:getBodyDamage():getBodyParts()
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        if part:IsInfected() and not mine[part:getType()] then return false end
    end
    return true
end

function L.infectionAge(player)
    local body = player:getBodyDamage()
    if not body:isInfected() then return 0 end
    return math.max(0, player:getHoursSurvived() - body:getInfectionTime())
end

function L.cureByAge(hours)
    local last = CURE[1]
    if hours <= last[1] then return last[2] end
    for i = 2, #CURE do
        local point = CURE[i]
        if hours <= point[1] then
            return math.floor(last[2] + (point[2] - last[2]) * (hours - last[1]) / (point[1] - last[1]) + 0.5)
        end
        last = point
    end
    return last[2]
end

-- nil when no bite is involved.
function L.cureChance(player, slot)
    local here = false
    for _, part in pairs(L.parts(player, slot)) do here = here or infected(part) end
    if not here then return player:getBodyDamage():isInfected() and 0 or nil end
    if not L.option("CutStopsInfection", true) or not onlyIn(player, slot) then return 0 end
    if player:getStats():get(CharacterStat.ZOMBIE_INFECTION) > FEVER then return 0 end
    return L.cureByAge(L.infectionAge(player))
end

function L.cutPlan(doctor, patient, slot, withAxe)
    local skill = doctor:getPerkLevel(Perks.Doctor)
    local strapped = L.strapped(patient, slot) ~= nil
    local arm = slot.kind == "Arm"
    local blood = strapped and (arm and 600 or 800) or (arm and 1900 or 2600)
    local high = infected(L.parts(patient, slot).upper)
    local minutes = (doctor == patient and 30 or 12) * (1 - 0.04 * skill)
    return {
        high = high,
        strapped = strapped,
        minutes = withAxe and minutes / 6 or minutes,
        blood = math.floor(blood * (high and 1.3 or 1) * (withAxe and 1.25 or 1) * (1 - 0.03 * skill)),
        faint = patient:getPainEffect() > 0 and 8 or 35,
        dirt = withAxe and 50 or 25,
        cure = L.cureChance(patient, slot),
    }
end

-- Game minutes to the units of a timed action, 50 to a second.
function L.workTime(minutes, least, most)
    local seconds = minutes * getGameTime():getMinutesPerDay() / 24
    return math.max(least, math.min(most, seconds)) * 50
end

return L
