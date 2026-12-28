require "RVFBody/Content"
require "RVFLimbs/Catalogue"

local L = RVFLimbs
local B = RVFBody

local TOOLS = {
    band = { types = { "Base.Belt2", "Base.RopeBelt", "Base.LeatherStrips", "Base.RippedSheets" } },
    stick = { types = { "Base.WoodenStick2", "Base.TreeBranch2", "Base.Screwdriver" } },
    saw = { tags = { "SAW", "SMALL_SAW", "METAL_SAW", "CRUDE_SAW" } },
    blade = { tags = { "SHARP_KNIFE", "MEAT_CLEAVER" } },
    axe = { tags = { "CHOP_TREE" } },
}
local REACH = 2

local CURE = { { 0.25, 95 }, { 0.5, 85 }, { 1, 65 }, { 3, 30 }, { 12, 5 } }
local FEVER = 25

L.fromServer = {}

function L.option(name, default)
    local options = SandboxVars and SandboxVars.RVFLimbs
    if options and options[name] ~= nil then return options[name] end
    return default
end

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

local function onOtherScreen(player) return isClient() and not player:isLocalPlayer() end

-- Forced by the game: on a client getBodyDamage() of another player is always healthy; their wounds come in only while the health page is open.
local function bodyOf(player)
    if onOtherScreen(player) then return player:getBodyDamageRemote() end
    return player:getBodyDamage()
end

function L.parts(player, slot)
    local body = bodyOf(player)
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

local function findTool(player, kind, only)
    local inventory = player:getInventory()
    local function fits(item)
        return (only == nil or item == only) and not item:isBroken() and not player:isEquippedClothing(item)
    end
    for _, name in ipairs(TOOLS[kind].types or {}) do
        local item = inventory:getFirstTypeEvalRecurse(name, fits)
        if item then return item end
    end
    for _, name in ipairs(TOOLS[kind].tags or {}) do
        local item = inventory:getFirstTagEvalRecurse(ItemTag[name], fits)
        if item then return item end
    end
end

function L.tools(player)
    local tools = {}
    for kind in pairs(TOOLS) do tools[kind] = findTool(player, kind) end
    return tools
end

function L.hasTool(player, kind, item) return item ~= nil and findTool(player, kind, item) ~= nil end

function L.inReach(doctor, patient)
    if doctor == patient then return true end
    if math.abs(doctor:getX() - patient:getX()) <= REACH and math.abs(doctor:getY() - patient:getY()) <= REACH then return true end
    return doctor:getVehicle() ~= nil and doctor:getVehicle() == patient:getVehicle()
end

function L.mayCut(doctor, patient, slot)
    if doctor == patient then return true end
    local yes = L.state(patient).allow
    return yes ~= nil and yes.by == doctor:getUsername() and yes.slot == slot.id and getGameTime():getWorldAgeHours() < yes.till
end

local function whoCan(doctor, patient, slot)
    local record = L.record(doctor)
    return record ~= nil and L.workingHands(record, doctor == patient and slot or nil) > 0
end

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

local function infected(part) return part:IsInfected() end
-- Forced by the game: a bandage hides the flags of a wound, its times stay.
local function bitten(part) return part:bitten() or part:getBiteTime() > 0 end
local function open(part) return bitten(part) or part:scratched() or part:getScratchTime() > 0 or part:getCutTime() > 0 end

local function elsewhere(player, slot, test)
    local mine = {}
    for _, part in pairs(L.parts(player, slot)) do mine[part:getType()] = true end
    local parts = bodyOf(player):getBodyParts()
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        if not mine[part:getType()] and test(part) then return true end
    end
    return false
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

local function fever(player) return player:getStats():get(CharacterStat.ZOMBIE_INFECTION) > FEVER end

--- What anybody can see of a wounded limb, never whether a scratch is infected:
--- { at = world hour it came, bitten, high = above the elbow or knee, late = no cut can stop the infection any more }.
function L.wound(player, slot)
    local parts, known = L.parts(player, slot), entry(L.state(player), "wound", slot)
    if known and onOtherScreen(player) then return known end
    local hurt, bite = false, false
    for _, part in pairs(parts) do hurt, bite = hurt or open(part), bite or bitten(part) end
    if not hurt then return nil end
    local at = known and known.bitten == bite and known.at or getGameTime():getWorldAgeHours()
    if bite and not known and not elsewhere(player, slot, open) then at = at - L.infectionAge(player) end
    return { at = at, bitten = bite, high = open(parts.upper), late = elsewhere(player, slot, bitten) or bite and fever(player) }
end

local function cureShown(wound)
    if not wound then return nil end
    if wound.late or not L.option("CutStopsInfection", true) then return 0 end
    return L.cureByAge(getGameTime():getWorldAgeHours() - wound.at)
end

--- The true chance, for the side that decides. Players are shown cutPlan's.
function L.cureChance(player, slot, age)
    local parts, here = L.parts(player, slot), false
    for _, part in pairs(parts) do here = here or infected(part) or bitten(part) end
    if not here then return player:getBodyDamage():isInfected() and 0 or nil end
    if not L.option("CutStopsInfection", true) or elsewhere(player, slot, infected) or fever(player) then return 0 end
    if infected(parts.upper) and not open(parts.upper) then return 0 end
    return L.cureByAge(age or L.infectionAge(player))
end

-- Forced by the game: only the server counts a painkiller down.
function L.numb(player)
    if isClient() then return L.state(player).numb == true end
    return player:getPainEffect() > 0
end

function L.faintChance(numb) return numb and 8 or 35 end

local function cutSeconds(minutes, withAxe)
    local seconds = minutes * getGameTime():getMinutesPerDay() / 24
    if withAxe then return math.max(4, math.min(15, seconds / 6)) end
    return math.max(10, math.min(75, seconds))
end

function L.cutPlan(doctor, patient, slot, withAxe)
    local skill = doctor:getPerkLevel(Perks.Doctor)
    local strapped = L.strapped(patient, slot) ~= nil
    local arm = slot.kind == "Arm"
    local blood = strapped and (arm and 600 or 800) or (arm and 1900 or 2600)
    local wound = L.wound(patient, slot)
    local high = wound ~= nil and wound.high
    local seconds = cutSeconds((doctor == patient and 30 or 12) * (1 - 0.04 * skill), withAxe)
    return {
        high = high,
        strapped = strapped,
        seconds = seconds,
        minutes = seconds * 24 / getGameTime():getMinutesPerDay(),
        blood = math.floor(blood * (high and 1.3 or 1) * (withAxe and 1.25 or 1) * (1 - 0.03 * skill)),
        faint = L.faintChance(L.numb(patient)),
        dirt = withAxe and 50 or 25,
        cure = cureShown(wound),
    }
end

return L
