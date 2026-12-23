local Care = {}

Care.LOOK_A, Care.LOOK_B, Care.LOOK_C = 0, 1, 2
Care.STATES_PER_LOOK = 4
Care.PICTURES = 12

local ROUNDS_TO_FULL_DIRT = 1200
local ROUNDS_TO_DRY_OIL = 600
local HOURS_STORED_TO_DRY = 90 * 24
local RAIN_OIL_PER_HOUR = 34 / 24
local RAIN_RUST_PER_HOUR = 25 / 24
local STORED_RUST_PER_HOUR = 25 / (90 * 24)
local SALTS_RUST_PER_HOUR = 10 / 24
local RAIN_RUST_IN_BAG = 0.25
local STORED_RUST_BY_PLACE = { indoors = 1, car = 2, ground = 8 }

local WORN_BARREL_BELOW = 35
local MOST_HIT_CHANCE_LOST = 1 / 3
local JAM_CHANCE_FULLY_DIRTY = 0.01
local MOST_JAM_CHANCE = 0.08
local DOUBLE_FEED_FROM_DIRT = 50
local MOST_JAM_CHANCE_HAND_WORKED = 0.002

local function clamp(value)
    return math.max(0, math.min(100, value))
end

function Care.new()
    return { dirt = 0, oil = 100, rust = 0, parts = 100, rounds = 0, salts = false }
end

function Care.fromOldGun(condition, conditionMax)
    local care = Care.new()
    care.dirt, care.oil = 30, 50
    care.parts = clamp(100 * condition / conditionMax)
    return care
end

local FOUND = {
    A = { dirt = { 0, 40 }, oil = { 40, 100 }, rust = { 0, 0 }, parts = { 75, 100 } },
    B = { dirt = { 50, 90 }, oil = { 0, 50 }, rust = { 0, 24 }, parts = { 45, 85 } },
    C = { dirt = { 60, 100 }, oil = { 0, 10 }, rust = { 50, 80 }, parts = { 20, 60 } },
}

-- wear: chances of A, B and C in percent. random(low, high) gives a number between the two.
function Care.found(wear, random)
    local roll = random(0, 100)
    local letter = roll < wear.A and "A" or roll < wear.A + wear.B and "B" or "C"
    local care = Care.new()
    for value, range in pairs(FOUND[letter]) do care[value] = random(range[1], range[2]) end
    return care
end

function Care.fire(care, gun, shot)
    local fouling = (shot.fouling or 1) * (shot.suppressed and 2 or 1)
    care.parts = clamp(care.parts - 100 / gun.life * (1 + care.dirt / 100 + care.rust / 33))
    care.dirt = clamp(care.dirt + 100 / ROUNDS_TO_FULL_DIRT * fouling)
    care.oil = clamp(care.oil - 100 / ROUNDS_TO_DRY_OIL / (shot.oilLasts or 1))
    care.rounds = care.rounds + 1
    if shot.salts then care.salts = true end
end

-- exposure: hours since the last look at the gun, how many of them in rain, the place, and whether a bag covered it.
function Care.passTime(care, exposure)
    local hours, rainHours = exposure.hours, math.min(exposure.rainHours or 0, exposure.hours)
    if hours <= 0 then return end
    local rainShare = rainHours / hours
    local oilPerHour = 100 / HOURS_STORED_TO_DRY + rainShare * RAIN_OIL_PER_HOUR
    local hoursDry = math.max(0, hours - care.oil / oilPerHour)
    local rainRust = RAIN_RUST_PER_HOUR * (exposure.inBag and RAIN_RUST_IN_BAG or 1)
    local storedRust = STORED_RUST_PER_HOUR * STORED_RUST_BY_PLACE[exposure.place or "indoors"]
    care.oil = clamp(care.oil - hours * oilPerHour)
    care.rust = clamp(care.rust + hoursDry * (rainShare * rainRust + (1 - rainShare) * storedRust)
        + (care.salts and hours * SALTS_RUST_PER_HOUR or 0))
end

function Care.look(care)
    local finish = care.parts + 100 - (care.finishedAt or 100)
    if care.dirt >= 95 or care.rust >= 50 or finish < 35 then return Care.LOOK_C end
    if care.dirt >= 50 or care.rust >= 25 or finish < 70 then return Care.LOOK_B end
    return Care.LOOK_A
end

function Care.modelIndex(look, isOpen, hasMagazine)
    return look * Care.STATES_PER_LOOK + (isOpen and 1 or 0) + (hasMagazine and 0 or 2)
end

function Care.lookOfModelIndex(index)
    return math.floor(index % Care.PICTURES / Care.STATES_PER_LOOK)
end

function Care.condition(care)
    return math.ceil(care.parts / 10)
end

function Care.takeOverCondition(care, condition)
    if condition ~= Care.condition(care) then care.parts = clamp(condition * 10) end
end

function Care.jamChance(care, gun, harshness)
    local worn = (1 + care.rust / 20) * (1 + (100 - care.parts) / 50)
    if gun.jamBase == 0 then
        local fullyBad = 6 * 3
        return harshness * MOST_JAM_CHANCE_HAND_WORKED * care.dirt / 100 * worn / fullyBad
    end
    local chance = gun.jamBase * (JAM_CHANCE_FULLY_DIRTY / gun.jamBase) ^ (care.dirt / 100) * worn
    return math.min(MOST_JAM_CHANCE, chance * harshness)
end

function Care.jamKind(care, gun, roll)
    if gun.kind == "revolver" then return "bind" end
    if not gun.action and care.dirt >= DOUBLE_FEED_FROM_DIRT and roll < 0.2 then return "double" end
    return roll > 0.7 and "eject" or "feed"
end

function Care.hitChanceFactor(care)
    if care.parts >= WORN_BARREL_BELOW then return 1 end
    return 1 - MOST_HIT_CHANCE_LOST * (WORN_BARREL_BELOW - care.parts) / WORN_BARREL_BELOW
end

return Care
