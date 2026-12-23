require "RVFHandheld/Tree"

local H = RVFHandheld
local Tree = H.Tree

H.BONUSES = {
    ["haul-a1"] = { fuel = { 0.10, 0.20, 0.30 } },
    ["haul-a2"] = { jobPay = { 0.08, 0.16, 0.25 } },
    ["haul-a3"] = { garageReach = { 20, 200, 100000 } },
    ["haul-k1"] = { ownRig = { 1 } },
    ["haul-b1"] = { driveRest = { 0.35, 0.70 } },
    ["nomad-a0"] = { vehicleSleep = { 0.10, 0.20, 0.30 } },
    ["nomad-a2"] = { carry = { 1, 2, 3 } },
    ["nomad-b1"] = { forecast = { 2, 5 } },
    ["nomad-c1"] = { signs = { 3 } },
    ["nomad-b3"] = { explore = { 40, 100 } },
    ["nomad-k0"] = { rollingStone = { 1 } },
    ["prof-a0"] = { read = { 0.20, 0.40, 0.60 } },
    ["prof-a1"] = { books = { 0.10, 0.20, 0.30 } },
    ["prof-a2"] = { teach = { 0.10, 0.20, 0.30 } },
    ["prof-a3"] = { broadcasts = { 0.15, 0.30, 0.50 } },
    ["prof-b3"] = { weakest = { 3, 6 } },
    ["prof-k0"] = { specialist = { 1 } },
    ["prof-k1"] = { skillXP = { 0.15 }, openMind = { 1 } },
    ["prof-c0"] = { lecture = { 1 } },
    ["gun-a0"] = { reload = { 0.08, 0.16, 0.25 } },
    ["gun-a1"] = { gun = { 0.06, 0.12, 0.18 } },
    ["gun-a3"] = { ammoFind = { 0.10, 0.20, 0.30 } },
    ["gun-c1"] = { magazine = { 0.40 } },
    ["melee-a0"] = { melee = { 0.06, 0.12, 0.18 } },
    ["melee-a1"] = { swing = { 0.10, 0.20, 0.30 } },
    ["melee-b1"] = { killRush = { 0.02, 0.04 } },
    ["melee-b2"] = { chop = { 0.25, 0.50 } },
    ["melee-k0"] = { berserker = { 1 } },
    ["melee-k1"] = { duelist = { 1 } },
    ["melee-c2"] = { shareSwing = { 1 } },
    ["ghost-a2"] = { calm = { 0.15, 0.30, 0.50 } },
    ["ghost-a3"] = { transfer = { 0.10, 0.20, 0.30 } },
    ["medic-a0"] = { treat = { 0.15, 0.30, 0.45 } },
    ["medic-a2"] = { dressing = { 0.10, 0.20, 0.30 } },
    ["medic-b3"] = { stomach = { 0.30, 0.60 } },
    ["medic-k0"] = { combatMedic = { 1 } },
    ["medic-k1"] = { needsSleep = { 0.25 }, heal = { -0.15 } },
    ["medic-c1"] = { fieldHospital = { 0.30 } },
    ["mech-a2"] = { vehicleWork = { 0.15, 0.30, 0.45 } },
    ["mech-b1"] = { tireCare = { 0.30, 0.60 } },
    ["mech-b2"] = { salvage = { 0.25, 0.50 } },
    ["mech-c2"] = { fleetCare = { 2 } },
    ["build-a0"] = { build = { 0.15, 0.30, 0.45 } },
    ["build-a3"] = { barricade = { 0.20, 0.40, 0.60 } },
    ["home-a1"] = { cook = { 0.15, 0.30, 0.50 } },
    ["home-a3"] = { forage = { 0.10, 0.20, 0.30 } },
    ["home-k0"] = { offTheLand = { 1 } },
    ["home-k1"] = { ironBelly = { 1 } },
    ["scav-a0"] = { loot = { 0.05, 0.10, 0.15 } },
    ["scav-b1"] = { pockets = { 0.10, 0.20 } },
    ["scav-b2"] = { tips = { 1, 3 } },
    ["scav-k0"] = { carry = { 4 }, swing = { -0.15 } },
    ["j1"] = { vehicleHeal = { 0.25 } },
    ["j10"] = { closeQuarters = { 0.25 } },
    ["j11"] = { larder = { 0.25 } },
}

H.HABIT_POINTS = 3
H.HABITS = {
    haul = { fuel = 0.01 }, nomad = { spirits = 0.02 }, prof = { skillXP = 0.02 }, gun = { gun = 0.01 }, melee = { melee = 0.01 },
    ghost = { nerve = 0.02 }, medic = { heal = 0.02 }, mech = { vehicleWork = 0.02 }, build = { buildXP = 0.03 },
    home = { appetite = 0.02 }, scav = { loot = 0.01 },
}

-- Switches are on or off, so the host's strength setting leaves them alone
local SWITCHES = { rollingStone = true, weakest = true, specialist = true, openMind = true, lecture = true, berserker = true, duelist = true,
    shareSwing = true, combatMedic = true, offTheLand = true, ironBelly = true, garageReach = true, ownRig = true, forecast = true, signs = true, tips = true }
local HIGHEST = { jobPay = 0.5, fleetCare = 6, fuel = 0.6, driveRest = 0.9, vehicleSleep = 0.6, carry = 10, gun = 0.4, melee = 0.4, swing = 0.6, killRush = 0.08, calm = 1,
    ammoFind = 0.6, loot = 0.4, pockets = 0.4, forage = 0.6, larder = 0.5, needsSleep = 0.5, spirits = 0.4, nerve = 0.4, appetite = 0.4 }

local function add(sum, key, value)
    sum[key] = (sum[key] or 0) + value
end

function H.sumBonuses(ranks, strength)
    local sum = {}
    for id, count in pairs(ranks) do
        for key, steps in pairs(H.BONUSES[id] or {}) do
            add(sum, key, steps[math.min(count, #steps)] or 0)
        end
    end
    for roadId, habit in pairs(H.HABITS) do
        local times = math.floor(Tree.pointsOn(ranks, roadId) / H.HABIT_POINTS)
        if times > 0 then
            for key, value in pairs(habit) do add(sum, key, value * times) end
        end
    end
    for key, value in pairs(sum) do
        if not SWITCHES[key] then
            sum[key] = math.min(value * (strength or 1), HIGHEST[key] or 1)
        end
    end
    return sum
end

H.people = {}
local NOTHING = {}

function H.setPerson(username, ranks, picks)
    H.people[username] = { ranks = ranks or {}, picks = picks or {}, bonuses = nil }
end

function H.person(player)
    return H.people[H.nameOf(player)]
end

function H.bonusesOf(player)
    local person = instanceof(player, "IsoPlayer") and H.person(player)
    if not person or H.isResting() then return NOTHING end
    if not person.bonuses then person.bonuses = H.sumBonuses(person.ranks, H.sandbox("BonusStrength", 1)) end
    return person.bonuses
end

function H.bonus(player, key)
    return H.bonusesOf(player)[key] or 0
end
