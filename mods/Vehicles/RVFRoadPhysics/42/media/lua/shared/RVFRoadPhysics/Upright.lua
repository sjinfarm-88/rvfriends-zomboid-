require "RVFRoadPhysics/Winch"

-- What it takes to put a car that lies on its side or roof back on its wheels, in three ways.
local R = RVFRoadPhysics
local Upright = {}
R.Upright = Upright

Upright.WAYS = { "push", "jack", "rope" }
Upright.ROPE_REACH = 10

local ON_ITS_WHEELS = 0.7
local STANDS_STILL = 1
local PUSH_PER_KG = 0.2
local PERSON, PER_STRENGTH = 45, 15
local JACK_LIFTS = 2400
local PLANKS = 2
local PULLER_SHARE = 0.5
local COST = { push = 0.25, jack = 0.25, rope = 0.05 }
local STRAIN = { push = 3, jack = 2, rope = 0 }
local REACH_BESIDE_CAR = 2
local SAME_FLOOR = 0.9

function Upright.isLying(vehicle)
    return vehicle:getUpVectorDot() < ON_ITS_WHEELS and not vehicle:getDriver() and vehicle:getCurrentAbsoluteSpeedKmHour() < STANDS_STILL
end

function Upright.weight(vehicle)
    local figures = R.figures(vehicle)
    return math.max(figures and figures.kg or 0, vehicle:getMass())
end

local function everyone()
    return (isClient() or isServer()) and getOnlinePlayers() or IsoPlayer.getPlayers()
end

local function isBeside(person, vehicle)
    local reach = vehicle:getScript():getExtents():z() / 2 + REACH_BESIDE_CAR
    local dx, dy = person:getX() - vehicle:getX(), person:getY() - vehicle:getY()
    return dx * dx + dy * dy <= reach * reach and math.abs(person:getZ() - vehicle:getZ()) < SAME_FLOOR
end
Upright.isBeside = isBeside

--- Everyone standing at the car lends a hand; the one who asks counts wherever they are
function Upright.helpers(character, vehicle)
    local people, push = 0, 0
    local all = everyone()
    for i = 0, all:size() - 1 do
        local person = all:get(i)
        if person and not person:isDead() and not person:getVehicle() and (person == character or isBeside(person, vehicle)) then
            people = people + 1
            push = push + PERSON + PER_STRENGTH * person:getPerkLevel(Perks.Strength)
        end
    end
    return people, push
end

function Upright.puller(vehicle, near)
    local needed = Upright.weight(vehicle) * PULLER_SHARE
    for _, other in ipairs(near) do
        if other:isEngineRunning() and other:getUpVectorDot() > ON_ITS_WHEELS and Upright.weight(other) >= needed then return other end
    end
    return nil
end

local function need(text, met)
    return { text = text, met = met }
end

local NEEDS = {}

function NEEDS.push(character, vehicle)
    local people, push = Upright.helpers(character, vehicle)
    local kg = Upright.weight(vehicle) * PUSH_PER_KG
    local who = people == 1 and "you alone manage" or people .. " people here manage"
    return { need(string.format("%d kg of pushing: %s %d", kg, who, push), push >= kg) }
end

function NEEDS.jack(character, vehicle)
    local kg, inventory = Upright.weight(vehicle), character:getInventory()
    local planks = inventory:getCountTypeRecurse("Plank")
    return {
        need("Car jack", inventory:containsTypeRecurse("Jack")),
        need(string.format("Planks to block it up: %d of %d", math.min(planks, PLANKS), PLANKS), planks >= PLANKS),
        need(string.format("At most %d kg, this one weighs %d kg", JACK_LIFTS, kg), kg <= JACK_LIFTS),
    }
end

function NEEDS.rope(character, vehicle, near)
    if R.Winch.forRolled(vehicle) then return { need("A truck with a winch", true) } end
    local inventory = character:getInventory()
    return {
        need("Rope or heavy chain", inventory:containsTypeRecurse("Rope") or inventory:containsTypeRecurse("HeavyChain")),
        need(string.format("Another vehicle within %d squares, engine running, at least %d kg, or a truck with a winch", Upright.ROPE_REACH, Upright.weight(vehicle) * PULLER_SHARE),
            Upright.puller(vehicle, near) ~= nil),
    }
end

--- @return whether it can be done now, and every need with its text and whether it is met
function Upright.check(way, character, vehicle, near)
    local needs = NEEDS[way](character, vehicle, near)
    needs[#needs + 1] = need("Enough breath left", character:getStats():get(CharacterStat.ENDURANCE) > COST[way])
    for _, one in ipairs(needs) do
        if not one.met then return false, needs end
    end
    return true, needs
end

function Upright.missing(needs)
    for _, one in ipairs(needs) do
        if not one.met then return one.text end
    end
end

--- In the game's own units, 50 to a second; the jack takes 20 minutes of a one-hour day, less with skill
function Upright.duration(way, character)
    if way == "push" then return 250 end
    if way == "rope" then return 500 end
    return 2500 - 60 * (character:getPerkLevel(Perks.Strength) + character:getPerkLevel(Perks.Mechanics))
end

function Upright.tire(way, character)
    character:getStats():remove(CharacterStat.ENDURANCE, COST[way])
end

function Upright.strain(way, character)
    if STRAIN[way] > 0 then character:addBackMuscleStrain(STRAIN[way]) end
end
