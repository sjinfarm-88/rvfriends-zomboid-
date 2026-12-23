if isClient() then return end
require "RVFHandheld/Records"
require "RVFHandheld/Combat"

local H = RVFHandheld
local Server = H.Server

local KILL_XP = { crawler = 12, walker = 16, fast = 22, sprinter = 32 }
local SAME_BODY_MS = 10000
local KILL_CHAIN_MS = 10000
local SKILL_SHARE, SKILL_CAP, SKILL_XP_PER_DAY = 0.2, 50, 200
local AREA_SIZE, AREA_XP, MAX_AREAS = 100, 10, 4000
local TEACH_RANGE, LECTURE_RANGE, LECTURE_HOURS, LECTURE_BONUS = 12, 15, 2, 0.5
local WEAK_BONUS, SPECIALIST_BONUS, SPECIALIST_COST = 0.5, 1, -0.2
local CAMP_RANGE, CAMP_BONUS, CAMP_COST, STALE_NIGHTS = 200, 0.25, -0.1, 3

local function kindOf(zombie)
    if zombie:isCrawling() then return "crawler" end
    local walk = tostring(zombie:getWalkType() or "")
    if walk:find("^sprint") then return "sprinter" end
    if walk == "" or walk:find("^slow") then return "walker" end
    return "fast"
end

local function awardXp(player, amount, reason)
    local record = Server.record(player)
    if H.bonus(player, "rollingStone") > 0 then
        amount = amount * (1 + (record.campBonus or 0))
    end
    Server.addXp(player, amount, reason)
end

local bodies, lastKill = {}, {}

local function onZombieDead(zombie)
    local now = getTimestampMs()
    if bodies[zombie] and now - bodies[zombie] < SAME_BODY_MS then return end
    bodies[zombie] = now
    local killer = H.Combat.killerOf(zombie)
    if not killer or killer:isNpc() then return end
    local record = Server.record(killer)
    record.kills = record.kills + 1
    awardXp(killer, KILL_XP[kindOf(zombie)], "kill")
    if Server.jobKill then Server.jobKill(zombie) end
    local name, rush = H.nameOf(killer), H.bonus(killer, "killRush")
    if rush > 0 and lastKill[name] and now - lastKill[name] <= KILL_CHAIN_MS then
        Server.addStat(killer, "ENDURANCE", rush)
    end
    lastKill[name] = now
end

local function forgetBodies()
    local now = getTimestampMs()
    for zombie, at in pairs(bodies) do
        if now - at > SAME_BODY_MS then bodies[zombie] = nil end
    end
end

local lectures = {}
local listening = false

local function isPicked(record, skillId)
    return record.picks[1] == skillId or record.picks[2] == skillId
end

local function teaching(player)
    local best = 0
    for _, other in ipairs(H.livingPlayers()) do
        if other ~= player and other:DistTo(player) <= TEACH_RANGE then best = math.max(best, H.bonus(other, "teach")) end
    end
    return best
end

function Server.skillBonus(player, skillId)
    if H.isBodySkill(skillId) then return 0 end
    local bonuses, record = H.bonusesOf(player), Server.record(player)
    local bonus = (bonuses.skillXP or 0) + teaching(player)
    if H.isBuildingSkill(skillId) then bonus = bonus + (bonuses.buildXP or 0) end
    if listening then bonus = bonus + (bonuses.broadcasts or 0) end
    if bonuses.weakest and H.weakestSkills(player, bonuses.weakest)[skillId] then bonus = bonus + WEAK_BONUS end
    if bonuses.specialist and record.picks[1] then
        bonus = bonus + (isPicked(record, skillId) and SPECIALIST_BONUS or SPECIALIST_COST)
    end
    local lecture = lectures[H.nameOf(player)]
    if lecture and lecture.skill == skillId and Server.hoursNow() < lecture.untilHour then bonus = bonus + LECTURE_BONUS end
    return bonus
end

local function xpFromSkill(player, amount)
    local record = Server.record(player)
    if record.skillDay ~= H.day() then record.skillDay, record.skillXp = H.day(), 0 end
    local gain = math.min(math.min(amount, SKILL_CAP) * SKILL_SHARE, SKILL_XP_PER_DAY - record.skillXp)
    if gain <= 0 then return end
    record.skillXp = record.skillXp + gain
    awardXp(player, gain, "skill")
end

local addingBonus = false

local function onAddXP(character, perk, amount)
    if addingBonus or amount <= 0 or not instanceof(character, "IsoPlayer") or character:isNpc() then return end
    local skill = PerkFactory.getPerk(perk)
    if not skill then return end
    local id = skill:getId()
    local extra = amount * Server.skillBonus(character, id)
    if extra < 0 then
        local aboveLevel = character:getXp():getXP(perk) - skill:getTotalXpForLevel(character:getPerkLevel(perk))
        extra = -math.min(-extra, math.max(0, aboveLevel))
    end
    if extra ~= 0 then
        addingBonus = true
        addXpNoMultiplier(character, perk, extra)
        addingBonus = false
    end
    if H.isWorkSkill(id) then xpFromSkill(character, amount) end
end

function Server.lecture(player)
    local record = Server.record(player)
    if H.bonus(player, "lecture") <= 0 or record.lectureDay == H.day() then return false end
    local skill = H.bestSkill(player)
    if not skill then return false end
    record.lectureDay = H.day()
    for _, other in ipairs(H.livingPlayers()) do
        if other ~= player and other:DistTo(player) <= LECTURE_RANGE then
            lectures[H.nameOf(other)] = { skill = skill, untilHour = Server.hoursNow() + LECTURE_HOURS }
            Server.send(other, "lecture", { user = H.nameOf(other), from = player:getDisplayName(), skill = skill })
        end
    end
    Server.sendState(player)
    return true
end

local function visitArea(player)
    local record = Server.record(player)
    local key = math.floor(player:getX() / AREA_SIZE) .. "," .. math.floor(player:getY() / AREA_SIZE)
    if record.areas[key] or (record.areaCount or 0) >= MAX_AREAS then return end
    local isStart = record.areaCount == nil
    record.areas[key] = true
    record.areaCount = (record.areaCount or 0) + 1
    if not isStart then awardXp(player, AREA_XP + H.bonus(player, "explore"), "area") end
end

local function moveCamp(player)
    if not player:isAsleep() then return end
    local record, day = Server.record(player), H.day()
    local camp = record.camp
    if camp and camp.day == day then return end
    local x, y = math.floor(player:getX()), math.floor(player:getY())
    local moved = camp and (math.abs(camp.x - x) > CAMP_RANGE or math.abs(camp.y - y) > CAMP_RANGE)
    local nights = camp and not moved and camp.nights + 1 or 1
    record.camp = { x = x, y = y, day = day, nights = nights }
    record.campBonus = moved and CAMP_BONUS or (nights >= STALE_NIGHTS and CAMP_COST or 0)
end

local function everyMinute()
    forgetBodies()
    listening = false
    for _, player in ipairs(H.livingPlayers()) do
        visitArea(player)
        moveCamp(player)
    end
end

local function listenToBroadcasts()
    local radio = ISRadioInteractions:getInstance()
    local checkPlayer = radio.checkPlayer
    radio.checkPlayer = function(...)
        listening = true
        checkPlayer(...)
        listening = false
    end
end

Events.OnZombieDead.Add(onZombieDead)
Events.AddXP.Add(onAddXP)
Events.EveryOneMinute.Add(everyMinute)
listenToBroadcasts()
