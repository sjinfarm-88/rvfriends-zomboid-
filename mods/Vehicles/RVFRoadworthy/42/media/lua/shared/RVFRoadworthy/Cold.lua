require "RVFRoadworthy/Kinds"

-- Diesels in the cold: starting, fuel that turns to wax, and what a driver can do about both. Sources are in the manual's sources
local R = RVFRoadworthy
local Cold = {}
R.Cold = Cold

local OFF, HARSH = 1, 3

-- Temperatures in degrees Fahrenheit, times in minutes of the game's clock
Cold.FREEZING, Cold.DEEP, Cold.BITTER, Cold.EXTREME = 32, 20, 10, 0
Cold.HARSH_IS_COLDER = 10
Cold.WINTER = 50
Cold.WARM = 100
Cold.FULL_POWER = 140
Cold.LOSES_POWER = 0.2
Cold.FLOORED = 0.8
Cold.WEARS_A_MINUTE = 0.15
Cold.HELPED_WHEN_EXTREME = 0.5
Cold.UNHELPED = { deep = 0.35, extreme = 0.1 }
Cold.NEGLECTED = { freezing = 0.5, deep = 0.25, bitter = 0.1 }
Cold.PLUGS_WEAK_FROM = 0.85
Cold.BATTERY = { keeps = 0.65, keepsAtZero = 0.4, weak = 0.2, aTry = 0.015 }
Cold.TIRED_ENGINE = 40
Cold.SHOTS = 20
Cold.BLAST = 25
Cold.WARMER = { adds = 110, takes = 60, reach = 8, level = 2 }
Cold.WAX = { from = 0.9, clogsIn = 120, thawsIn = 60, shows = 0.3, stallsFrom = 0.4, power = 0.5 }

local function clamp(x, low, high)
    return math.max(low, math.min(high, x))
end

local function chance(share)
    return ZombRandFloat(0, 1) < share
end

local function mode()
    return SandboxVars and SandboxVars.RVFRoadworthy and SandboxVars.RVFRoadworthy.Cold or 2
end

-- How cold it is to a diesel; nil while the weather is no business of this vehicle
function Cold.feels(state)
    if mode() == OFF or not state.outside or not R.KINDS[state.kind].diesel then return nil end
    return state.outside - (mode() == HARSH and Cold.HARSH_IS_COLDER or 0)
end

-- What the engine has to warm its own intake: "plugs", "heater", "flame" (only while it cranks) or nothing
function Cold.aid(state)
    if state.kind == "dieselpickup" or state.kind == "dieselvan" then return state.noTurbo and "plugs" or "heater" end
    return state.kind == "coach" and "heater" or state.kind == "armytruck" and "flame" or nil
end

local function warmth(state)
    return state.heat or state.outside
end

function Cold.soaked(state)
    local feels = Cold.feels(state)
    return feels ~= nil and feels <= Cold.FREEZING and warmth(state) < Cold.WARM
end

function Cold.wait(state)
    local aid = Cold.aid(state)
    if not Cold.soaked(state) or not aid or aid == "flame" then return 0 end
    return 1 + 2 * clamp((Cold.FREEZING - Cold.feels(state)) / Cold.FREEZING, 0, 1)
end

function Cold.wantsFluid(state)
    return Cold.soaked(state) and not Cold.aid(state) and Cold.feels(state) < Cold.DEEP
end

local function weakBattery(feels, charge)
    local battery = Cold.BATTERY
    local share = battery.keepsAtZero + (battery.keeps - battery.keepsAtZero) * clamp(feels / Cold.FREEZING, 0, 1)
    return clamp(1 - charge * share / battery.weak, 0, 1)
end

-- The odds of one turn of the key, and what is most to blame when they are bad
function Cold.odds(state, charge, condition)
    if not Cold.soaked(state) then return 1 end
    local feels, odds, why = Cold.feels(state), 1, nil
    if Cold.wantsFluid(state) then
        if (state.shots or 0) < 1 then
            odds, why = feels >= Cold.EXTREME and Cold.UNHELPED.deep or Cold.UNHELPED.extreme, "aid"
        end
    elseif feels < Cold.EXTREME then
        odds, why = Cold.HELPED_WHEN_EXTREME, "extreme"
    end
    local worst, blame = weakBattery(feels, charge), "battery"
    local plugs = Cold.aid(state) == "plugs" and clamp(((state.glowWorn or 0) - Cold.PLUGS_WEAK_FROM) / (1 - Cold.PLUGS_WEAK_FROM), 0, 1) or 0
    local tired = clamp(1 - condition / Cold.TIRED_ENGINE, 0, 1)
    if plugs > worst then worst, blame = plugs, "plugs" end
    if tired > worst then worst, blame = tired, "engine" end
    if worst > 0 then
        local left = feels >= Cold.DEEP and Cold.NEGLECTED.freezing or feels >= Cold.BITTER and Cold.NEGLECTED.deep or Cold.NEGLECTED.bitter
        odds, why = odds * (1 - worst * (1 - left)), odds < 1 and why or blame
    end
    return odds, why
end

-- One turn of the key. Remembers why it failed, so that the driver can be told
function Cold.try(state, charge, condition)
    if state.sprayed then
        state.sprayed = nil
        state.engineWear = (state.engineWear or 0) + Cold.BLAST
        state.coldTry = { why = "blast", n = (state.coldTry and state.coldTry.n or 0) + 1 }
        return false
    end
    local odds, why = Cold.odds(state, charge, condition)
    if Cold.wantsFluid(state) and (state.shots or 0) >= 1 then state.shots = state.shots - 1 end
    if odds >= 1 or chance(odds) then return true end
    state.coldTry = { why = why, n = (state.coldTry and state.coldTry.n or 0) + 1 }
    return false
end

function Cold.warmerAdds(state)
    return state.warmerOn and Cold.WARMER.adds or 0
end

-- Burning or siphoning fuel takes its share of the additive along, filling up thins it
local function mix(state, litres)
    local before = state.litres or litres
    if state.additive and litres < before then state.additive = before > 0 and state.additive * litres / before or nil end
    state.litres = litres
end

function Cold.treated(state)
    if not state.litres or state.litres <= 0 then return 1 end
    return math.min(1, (state.additive or 0) / state.litres)
end

function Cold.treat(state)
    state.additive = math.max(state.additive or 0, state.tankSize or 0)
end

local function wax(state, minutes)
    local feels = Cold.feels(state)
    if not feels or feels >= Cold.FREEZING then
        state.waxed = math.max(0, (state.waxed or 0) - minutes / Cold.WAX.thawsIn)
    elseif feels < Cold.DEEP and Cold.treated(state) < Cold.WAX.from then
        state.waxed = clamp((state.waxed or 0) + minutes / Cold.WAX.clogsIn * (1 - Cold.treated(state)), state.waxed or 0, 1)
    end
    if state.waxed == 0 then state.waxed = nil end
end

function Cold.step(state, running, minutes, revs, litres, size)
    state.tankSize, state.running = size, running or nil
    mix(state, litres)
    wax(state, minutes)
    local feels = Cold.feels(state)
    state.warmingUp = running and feels ~= nil and feels <= Cold.FREEZING and warmth(state) < Cold.FULL_POWER or nil
    if state.warmingUp and revs >= Cold.FLOORED then
        state.engineWear = (state.engineWear or 0) + math.min(minutes, 5) * Cold.WEARS_A_MINUTE * (mode() == HARSH and 2 or 1)
    end
end

function Cold.power(state)
    return (state.warmingUp and 1 - Cold.LOSES_POWER or 1) * (1 - Cold.WAX.power * (state.waxed or 0))
end

function Cold.starves(state)
    return math.max(0, (state.waxed or 0) - Cold.WAX.stallsFrom)
end

function Cold.clogged(state)
    return (state.waxed or 0) >= Cold.WAX.shows
end

local function inWinter(state)
    return Cold.feels(state) ~= nil and state.outside <= Cold.WINTER
end

Cold.OFFERS = {
    treatFuel = function(state) return inWinter(state) and Cold.treated(state) < Cold.WAX.from and not Cold.clogged(state) end,
    fitWarmer = function(state) return inWinter(state) and not state.warmer end,
    plugIn = function(state) return inWinter(state) and state.warmer == true and not state.pluggedIn and not state.running end,
    fluidHolder = function(state) return inWinter(state) and not Cold.aid(state) and (state.shots or 0) < 1 end,
    sprayFluid = function(state) return Cold.soaked(state) and Cold.aid(state) ~= nil and Cold.feels(state) < Cold.DEEP and not state.sprayed end,
}

Cold.DONE = {
    glowPlugs = function(state) state.glowWorn = 0 end,
    treatFuel = Cold.treat,
    clearWax = function(state, now)
        Cold.treat(state)
        state.done.fuelFilter = { miles = state.miles, engineHours = state.engineHours, at = now }
        state.waxed, state.spoiltFilter, state.airInFuel = nil, nil, nil
    end,
    fitWarmer = function(state) state.warmer = true end,
    fluidHolder = function(state) state.shots = Cold.SHOTS end,
    sprayFluid = function(state) state.sprayed = true end,
}

function Cold.view(state)
    if not Cold.feels(state) then return nil end
    return {
        wait = math.floor(Cold.wait(state) * 10 + 0.5) / 10, try = state.coldTry, plugged = state.pluggedIn ~= nil or nil, heating = state.warmerOn,
        warmer = state.warmer, shots = state.shots, treated = math.floor(Cold.treated(state) * 10 + 0.5) / 10, clogged = Cold.clogged(state) or nil,
        warmingUp = state.warmingUp,
    }
end

function Cold.key(view)
    if not view then return "" end
    return table.concat({ view.wait, view.try and view.try.n or 0, tostring(view.plugged), tostring(view.heating), tostring(view.warmer), view.shots or "",
        view.treated, tostring(view.clogged), tostring(view.warmingUp) }, ",")
end

local function live(square)
    if square:getRoom() then return square:hasGridPower() or square:haveElectricity() end
    local generator = square:getGenerator()
    return generator ~= nil and generator:isActivated()
end

-- Where an extension cord from this vehicle finds power, the nearest place first
function Cold.outlet(vehicle)
    local x, y, z, best, nearest = vehicle:getX(), vehicle:getY(), vehicle:getZ(), nil, nil
    local reach = Cold.WARMER.reach
    for dy = -reach, reach do
        for dx = -reach, reach do
            local far = dx * dx + dy * dy
            if far <= reach * reach and (not nearest or far < nearest) then
                local square = getCell():getGridSquare(x + dx, y + dy, z)
                if square and live(square) then best, nearest = square, far end
            end
        end
    end
    return best
end

function Cold.plugIn(state, vehicle)
    local square = Cold.outlet(vehicle)
    if square then state.pluggedIn = { x = square:getX(), y = square:getY(), z = square:getZ() } end
end

-- The cord comes off by itself when the engine starts or the vehicle moves
function Cold.checkCord(state, vehicle, running)
    local at = state.pluggedIn
    state.warmerOn = nil
    if not at then return end
    local dx, dy = vehicle:getX() - at.x, vehicle:getY() - at.y
    if running or dx * dx + dy * dy > (Cold.WARMER.reach + 2) ^ 2 then
        state.pluggedIn = nil
        return
    end
    local square = getCell():getGridSquare(at.x, at.y, at.z)
    if not square or live(square) then state.warmerOn = true end
end
