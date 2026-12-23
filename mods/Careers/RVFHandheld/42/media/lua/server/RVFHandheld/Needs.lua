if isClient() then return end
require "RVFHandheld/Records"

local H = RVFHandheld
local Server = H.Server

local STAT_ORDER = { "ANGER", "BOREDOM", "DISCOMFORT", "ENDURANCE", "FATIGUE", "FITNESS", "FOOD_SICKNESS", "HUNGER", "IDLENESS", "INTOXICATION",
    "MORALE", "NICOTINE_WITHDRAWAL", "PAIN", "PANIC", "POISON", "SANITY", "SICKNESS", "STRESS", "TEMPERATURE", "THIRST", "UNHAPPINESS",
    "WETNESS", "ZOMBIE_FEVER", "ZOMBIE_INFECTION" }
local STAT_MASK = {}
for i, name in ipairs(STAT_ORDER) do STAT_MASK[name] = 2 ^ (i - 1) end

local ALL_PART_FLAGS = 0xFFFFFFFFFFF
local FIELD_HOSPITAL_RANGE = 10
local BERSERKER_HEALTH = 50
local WOUND_TIMES = { "ScratchTime", "CutTime", "DeepWoundTime", "BurnTime", "BiteTime", "FractureTime" }

function Server.setStats(player, values)
    local stats, mask = player:getStats(), 0
    for name, value in pairs(values) do
        stats:set(CharacterStat[name], value)
        mask = mask + STAT_MASK[name]
    end
    if mask > 0 and isServer() then syncPlayerStats(player, mask) end
end

function Server.addStat(player, name, amount)
    local value = player:getStats():get(CharacterStat[name])
    Server.setStats(player, { [name] = H.clamp(value + amount, 0, 1) })
end

local lastStats, lastWounds = {}, {}

local function isDriving(player)
    local vehicle = player:getVehicle()
    return vehicle ~= nil and vehicle:isDriver(player) and math.abs(vehicle:getCurrentSpeedKmHour()) > 1
end

local function rates(player)
    local bonuses = H.bonusesOf(player)
    local tires = 1 - (bonuses.needsSleep or 0)
    if isDriving(player) then tires = tires * (1 - (bonuses.driveRest or 0)) end
    local rests = player:isAsleep() and player:getVehicle() and 1 + (bonuses.vehicleSleep or 0) or 1
    local spirits = 1 - (bonuses.spirits or 0)
    return {
        FATIGUE = { rise = tires, fall = rests },
        PANIC = { rise = 1 - (bonuses.nerve or 0), fall = 1 + (bonuses.calm or 0) },
        HUNGER = { rise = 1 - (bonuses.appetite or 0), fall = 1 },
        UNHAPPINESS = { rise = spirits, fall = 1 },
        BOREDOM = { rise = spirits, fall = 1 },
        FOOD_SICKNESS = { rise = 1, fall = 1 + (bonuses.stomach or 0) },
    }
end

local function adjustNeeds(player)
    local name = H.nameOf(player)
    local seen, changes = lastStats[name], {}
    local now = {}
    for stat, rate in pairs(rates(player)) do
        local value = player:getStats():get(CharacterStat[stat])
        local before = seen and seen[stat]
        local factor = before and (value > before and rate.rise or rate.fall) or 1
        if before and factor ~= 1 and value ~= before then
            value = math.max(0, before + (value - before) * factor)
            changes[stat] = value
        end
        now[stat] = value
    end
    lastStats[name] = now
    Server.setStats(player, changes)
end

local function hasHospitalNear(player)
    for _, other in ipairs(H.livingPlayers()) do
        local bonus = H.bonus(other, "fieldHospital")
        if bonus > 0 and other:DistTo(player) <= FIELD_HOSPITAL_RANGE then return bonus end
    end
    return 0
end

function Server.healing(player)
    local bonuses = H.bonusesOf(player)
    local bonus = bonuses.heal or 0
    if player:getVehicle() then bonus = bonus + (bonuses.vehicleHeal or 0) end
    if player:isAsleep() then bonus = bonus + hasHospitalNear(player) end
    return bonus
end

local dressings = {}

function Server.dress(patient, partIndex, bonus)
    local name = H.nameOf(patient)
    dressings[name] = dressings[name] or {}
    dressings[name][tostring(partIndex)] = bonus
end

local function healWounds(player)
    local name = H.nameOf(player)
    local seen, bonus = lastWounds[name] or {}, Server.healing(player)
    local dressed = dressings[name] or {}
    lastWounds[name] = seen
    local parts = player:getBodyDamage():getBodyParts()
    for i = 0, parts:size() - 1 do
        local part, key, changed, hurt = parts:get(i), tostring(i), false, false
        local before, now = seen[key], {}
        local extra = bonus + (dressed[key] or 0)
        for _, wound in ipairs(WOUND_TIMES) do
            local time = part["get" .. wound](part)
            if before and time > 0 and before[wound] > time and extra ~= 0 then
                time = math.max(0, time - (before[wound] - time) * extra)
                part["set" .. wound](part, time)
                changed = true
            end
            now[wound] = time
            hurt = hurt or time > 0
        end
        if not hurt then dressed[key] = nil end
        seen[key] = now
        if changed and isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
    end
end

local function everyMinute()
    for _, player in ipairs(H.livingPlayers()) do
        local bonuses = H.bonusesOf(player)
        adjustNeeds(player)
        healWounds(player)
        H.applyCarry(player)
        if bonuses.berserker and player:getBodyDamage():getOverallBodyHealth() < BERSERKER_HEALTH then
            player:getBodyDamage():setPainReduction(0)
        end
    end
end

local PACKAGED_COST, OFF_THE_LAND = -0.3, 0.4

local function chefOf(food)
    local chef = food:getChef()
    if not chef or chef == "" then return nil end
    for _, player in ipairs(H.players()) do
        if player:getUsername() == chef or player:getFullName() == chef then return player end
    end
    return nil
end

local function fillingFactor(food)
    if food:isPackaged() then return PACKAGED_COST end
    return (food:isCooked() or food:isFresh()) and OFF_THE_LAND or 0
end

-- Runs the game's own Eat and then adds or takes a share of what that meal changed
local function eatWithBonuses(player, food, eat)
    if not instanceof(food, "Food") then return eat() end
    local chef, factor = chefOf(food), fillingFactor(food)
    local stats, before = player:getStats(), {}
    for _, name in ipairs({ "HUNGER", "UNHAPPINESS", "BOREDOM", "FOOD_SICKNESS", "POISON" }) do before[name] = stats:get(CharacterStat[name]) end
    local result = eat()
    local changes, bonuses = {}, H.bonusesOf(player)
    local function change(name) return stats:get(CharacterStat[name]) - before[name] end
    local cooked = chef and H.bonus(chef, "cook") or 0
    if bonuses.offTheLand and change("HUNGER") < 0 and factor ~= 0 then
        changes.HUNGER = H.clamp(before.HUNGER + change("HUNGER") * (1 + factor), 0, 1)
    end
    for _, mood in ipairs({ "UNHAPPINESS", "BOREDOM" }) do
        if change(mood) < 0 then
            if bonuses.ironBelly then
                changes[mood] = before[mood]
            elseif cooked > 0 then
                changes[mood] = math.max(0, before[mood] + change(mood) * (1 + cooked))
            end
        end
    end
    if bonuses.ironBelly then
        for _, illness in ipairs({ "FOOD_SICKNESS", "POISON" }) do
            if change(illness) > 0 then changes[illness] = before[illness] end
        end
    end
    Server.setStats(player, changes)
    lastStats[H.nameOf(player)] = nil
    return result
end

local completeEating, eatPart = ISEatFoodAction.complete, ISEatFoodAction.eat
function ISEatFoodAction:complete()
    return eatWithBonuses(self.character, self.item, function() return completeEating(self) end)
end
function ISEatFoodAction:eat(food, percentage)
    return eatWithBonuses(self.character, food, function() return eatPart(self, food, percentage) end)
end

local completeBandage = ISApplyBandage.complete
function ISApplyBandage:complete()
    local bandaged = completeBandage(self)
    local bonus = self.doIt and H.bonus(self.character, "dressing") or 0
    if bandaged and bonus > 0 then Server.dress(self.otherPlayer, self.bodyPart:getIndex(), bonus) end
    return bandaged
end

Events.EveryOneMinute.Add(everyMinute)
