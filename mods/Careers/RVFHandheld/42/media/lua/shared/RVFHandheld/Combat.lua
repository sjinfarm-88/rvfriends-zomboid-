require "RVFHandheld/Bonuses"

local H = RVFHandheld
local Combat = {}
H.Combat = Combat

local BERSERKER, BERSERKER_HEALTH = 0.40, 50
local DUEL_ONE, DUEL_MANY, DUEL_CROWD, DUEL_RANGE = 0.35, -0.20, 3, 3

function Combat.zombiesNear(player, range)
    local square = player:getCurrentSquare()
    if not square then return 0 end
    local found = 0
    for x = square:getX() - range, square:getX() + range do
        for y = square:getY() - range, square:getY() + range do
            local near = getCell():getGridSquare(x, y, square:getZ())
            local movers = near and near:getMovingObjects()
            for i = 0, (movers and movers:size() or 0) - 1 do
                local mover = movers:get(i)
                if instanceof(mover, "IsoZombie") and not mover:isDead() then found = found + 1 end
            end
        end
    end
    return found
end

local shotReady = {}

function Combat.damageBonus(player, weapon)
    local bonuses = H.bonusesOf(player)
    if weapon:isRanged() then
        local extra = 0
        if shotReady[H.nameOf(player)] then
            shotReady[H.nameOf(player)] = nil
            extra = bonuses.closeQuarters or 0
        end
        return (bonuses.gun or 0) + extra
    end
    local bonus = bonuses.melee or 0
    if bonuses.berserker and player:getBodyDamage():getOverallBodyHealth() < BERSERKER_HEALTH then bonus = bonus + BERSERKER end
    if bonuses.duelist then
        local near = Combat.zombiesNear(player, DUEL_RANGE)
        if near <= 1 then
            bonus = bonus + DUEL_ONE
        elseif near >= DUEL_CROWD then
            bonus = bonus + DUEL_MANY
        end
    end
    return bonus
end

-- A hit of D with a bonus b on health H ends like a hit of D on H / (1 + b), scaled back by (1 + b) if the zombie lives.
-- Done this way the killing blow is always the game's own, so kills, XP and animations stay right.
local shrunk = {}

local function restore(zombie)
    local entry = shrunk[zombie]
    if not entry then return end
    shrunk[zombie] = nil
    local health = zombie:getHealth()
    if health > 0 and not zombie:isDead() then zombie:setHealth(math.min(entry.health, health * entry.factor)) end
end

function Combat.beforeHit(player, target, weapon)
    if not weapon or not instanceof(target, "IsoZombie") or not instanceof(player, "IsoPlayer") then return end
    if isClient() and target:isRemoteZombie() then return end
    restore(target)
    local bonus = Combat.damageBonus(player, weapon)
    if bonus == 0 or target:isDead() then return end
    local health = target:getHealth()
    shrunk[target] = { health = health, factor = 1 + bonus }
    target:setHealth(health / (1 + bonus))
end

function Combat.afterHits()
    for zombie in pairs(shrunk) do restore(zombie) end
end

function Combat.killerOf(zombie)
    local killer = zombie:getAttackedBy()
    if killer and instanceof(killer, "IsoPlayer") then return killer end
    return nil
end

local function onZombieDead(zombie)
    shrunk[zombie] = nil
    local killer = Combat.killerOf(zombie)
    if not killer or H.bonus(killer, "closeQuarters") <= 0 then return end
    local weapon = killer:getPrimaryHandItem()
    if not (weapon and instanceof(weapon, "HandWeapon") and weapon:isRanged()) then shotReady[H.nameOf(killer)] = true end
end

Events.OnWeaponHitCharacter.Add(Combat.beforeHit)
Events.OnTick.Add(Combat.afterHits)
Events.OnZombieDead.Add(onZombieDead)
