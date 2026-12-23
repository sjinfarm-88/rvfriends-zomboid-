if isClient() then return end
require "RVFRoadPhysics/Damage"
require "RVFRoadPhysics/Guards"
require "RVFRoadPhysics/RVFCrash"

-- The driver's machine moves the car and notices the hit; what it breaks and whom it hurts is decided here.
local R = RVFRoadPhysics
local Crashes = {}
R.Crashes = Crashes

local FASTEST = 45
local NEAR_THE_DRIVER = 25
local GAME_DAMAGE_PER_SPEED = 3
local SLOW, SLOW_HURTS_LESS = 6, 1 / 3
-- the game's own "damage on impact" option, whose middle setting leaves our figures as they are
local IMPACT_OPTION = { 1.3 / 1.9, 1.3 / 1.6, 1, 1.3 / 1.1, 1.3 / 0.9 }

local function number(value, least, most)
    value = tonumber(value)
    if not value or value ~= value then return nil end
    return math.max(least, math.min(most, value))
end

local HITS = { vehicle = true, wall = true, tree = true, ground = true }

--- A client's message as numbers we can trust the shape of, or nil
function Crashes.read(args)
    local r = {
        id = number(args.id, 0, 1e9), rolls = number(args.rolls, 0, 100), speed = number(args.speed, 0, FASTEST), pulse = number(args.pulse, 0, 2),
        dvLeft = number(args.dvLeft, -FASTEST, FASTEST), dvFront = number(args.dvFront, -FASTEST, FASTEST), dvUp = number(args.dvUp, -FASTEST, FASTEST),
        atLeft = number(args.atLeft, -1, 1), atFront = number(args.atFront, -1, 1),
    }
    for _, field in ipairs({ "id", "rolls", "speed", "pulse", "dvLeft", "dvFront", "dvUp", "atLeft", "atFront" }) do
        if not r[field] then return nil end
    end
    r.hit = HITS[args.hit] and args.hit or "wall"
    r.followUp, r.onWheels = args.followUp == true, args.onWheels == true
    r.otherMass = number(args.otherMass, 1, 60000)
    return r
end

local function mayReport(player, vehicle)
    local driving = player:getVehicle()
    local driver = vehicle:getDriver()
    if driver and driver ~= player and instanceof(driver, "IsoPlayer") then return false end
    local from = driving or player
    return math.abs(from:getX() - vehicle:getX()) < NEAR_THE_DRIVER and math.abs(from:getY() - vehicle:getY()) < NEAR_THE_DRIVER
end

local function isGone(vehicle, id)
    local part = vehicle:getPartById(id)
    return part ~= nil and (part:getInventoryItem() == nil or part:getCondition() <= 0)
end

local LIGHTS = { HeadlightLeft = true, HeadlightRight = true, HeadlightRearLeft = true, HeadlightRearRight = true }

local function damagePart(vehicle, id, points)
    local part = vehicle:getPartById(id)
    if not part or part:getItemType() and not part:getItemType():isEmpty() and not part:getInventoryItem() then return end
    part:damage(points)
    if LIGHTS[id] and part:getCondition() <= 0 then
        part:setInventoryItem(nil)
        vehicle:transmitPartItem(part)
    elseif id == "TruckBed" and part:getInventoryItem() then
        part:doInventoryItemStats(part:getInventoryItem(), 0)
        vehicle:transmitPartItem(part)
    end
end

local function hurtPeople(vehicle, report)
    local amount = report.dv * GAME_DAMAGE_PER_SPEED
    if report.speed < SLOW then amount = amount * SLOW_HURTS_LESS end
    RVFCrash.now = report
    vehicle:damagePlayers(amount)
    RVFCrash.now = nil
    local animals = vehicle:getAnimals()
    if animals then
        for i = animals:size() - 1, 0, -1 do animals:get(i):carCrash(amount, report.dvFront <= 0) end
    end
end

--- What other mods get to see, as RVFCrash promises
function Crashes.report(vehicle, r, seats)
    local dv = R.Damage.speedLost(r)
    local flat = math.max(0.01, math.sqrt(r.dvLeft ^ 2 + r.dvFront ^ 2))
    return {
        id = r.id, followUp = r.followUp, dv = dv, speed = r.speed, dirX = -r.dvLeft / flat, dirZ = -r.dvFront / flat, dvFront = r.dvFront,
        zone = R.Damage.zone(r), pulse = r.pulse, rolls = r.rolls, hit = r.hit, otherMass = r.otherMass, intrusion = seats,
        windshieldBroken = isGone(vehicle, "Windshield"),
    }
end

function Crashes.apply(vehicle, r)
    local parts, seats = R.Damage.of(r, R.guard(vehicle, R.Damage.guardedEnd(r)))
    local report = Crashes.report(vehicle, r, seats)
    for _, listener in ipairs(RVFCrash.listeners) do
        local ok, problem = pcall(listener, vehicle, report)
        if not ok then print("[RVFRoadPhysics] a crash listener failed: " .. tostring(problem)) end
    end
    if #RVFCrash.listeners == 0 or not report.injuriesDone then hurtPeople(vehicle, report) end
    local driver = vehicle:getDriver()
    if driver and driver:isGodMod() then return end
    local scale = 100 * (IMPACT_OPTION[SandboxVars.CarDamageOnImpact] or 1)
    for id, share in pairs(parts) do damagePart(vehicle, id, math.ceil(share * scale)) end
end

function Crashes.command(module, command, player, args)
    if module ~= "RVFRoadPhysics" or command ~= "crash" then return end
    local vehicle = args.vehicle and getVehicleById(args.vehicle)
    local report = vehicle and mayReport(player, vehicle) and Crashes.read(args)
    if report then Crashes.apply(vehicle, report) end
end

Events.OnClientCommand.Add(Crashes.command)
