if isClient() then return end
require "RVFSeatBelts/Belts"

local B = RVFSeatBelts
local S = {}
B.Server = S

local MPH_PER_CRASH_DAMAGE = 0.746
local BRUISE_HOURS, BRUISE_PAIN = 24, 25
local ALL_PART_FLAGS = 0xFFFFFFFFFFF

local function log(p, text)
    print("[RVFSeatBelts] " .. B.user(p) .. ": " .. text)
end

local function allPlayers()
    local out = {}
    if not isServer() then
        for i = 0, getNumActivePlayers() - 1 do table.insert(out, getSpecificPlayer(i)) end
        return out
    end
    local list = getOnlinePlayers()
    for i = 0, (list and list:size() or 0) - 1 do table.insert(out, list:get(i)) end
    return out
end

local function isPlayer(character)
    if not instanceof(character, "IsoPlayer") then return false end
    for _, p in ipairs(allPlayers()) do
        if p == character then return true end
    end
    return false
end

local function tell(p, key)
    if isServer() then
        sendServerCommand(p, B.MODULE, "msg", { key = key })
    else
        HaloTextHelper.addBadText(p, getText(key))
    end
end

-- Hours survived going back means a new character under the same name.
local function record(p)
    local u, hours = B.user(p), p:getHoursSurvived()
    local rec = B.records[u]
    if not rec or hours + 0.5 < (rec.hours or 0) then
        rec = {}
        B.records[u] = rec
    end
    rec.hours = hours
    return rec
end

local function send(p)
    if isServer() then sendServerCommand(p, B.MODULE, "belt", { seat = record(p).seat }) end
end

function S.belt(p, on)
    local vehicle = p:getVehicle()
    local seat = vehicle and vehicle:getSeat(p)
    local buckled = on and B.beltFor(vehicle, seat) ~= nil
    record(p).seat = buckled and seat or nil
    send(p)
    return buckled
end

local ONE_PART, TWO_PARTS, THREE_PARTS = 1, 1.5, 2.5

local function partsHit(damage)
    return damage > 70 and THREE_PARTS or damage > 40 and TWO_PARTS or ONE_PART
end

-- The game hits more body parts above 40 and 70, so a share of the harm is not the same share of the damage.
local function damageForShare(damage, share)
    if damage <= 20 then return damage * share end
    local harm = partsHit(damage) * (damage - 7.5) * share
    if harm / ONE_PART + 7.5 <= 40 then return harm / ONE_PART + 7.5 end
    if harm / TWO_PARTS + 7.5 <= 70 then return math.max(40, harm / TWO_PARTS + 7.5) end
    return math.max(70, harm / THREE_PARTS + 7.5)
end

-- Called by our Java add-on before the game hurts someone in a crash.
function B.crashDamage(character, damage, zone)
    if not isPlayer(character) then return damage end
    local belt = B.worn(character)
    return belt and damageForShare(damage, 1 - B.CUT[belt][B.zone(zone)]) or damage
end

local BRUISE_FROM, RIB_FROM = 20, 35

-- A lap belt bruises the belly, a shoulder belt the chest, and that one can crack a rib.
local function beltMark(p, belt, damage)
    local mph = damage * MPH_PER_CRASH_DAMAGE
    if mph < BRUISE_FROM then return end
    local where = belt == "lap" and "Torso_Lower" or "Torso_Upper"
    if ZombRand(100) < math.min(80, 30 + (mph - BRUISE_FROM) * 2) then
        record(p).bruise = { part = where, ends = getGameTime():getWorldAgeHours() + BRUISE_HOURS }
        tell(p, "UI_RVFSeatBelts_bruise_" .. belt)
        log(p, "belt bruise on " .. where)
    end
    if belt ~= "shoulder" or mph < RIB_FROM or SandboxVars.BoneFracture == false then return end
    local part = p:getBodyDamage():getBodyPart(BodyPartType[where])
    if part:getFractureTime() <= 0 and ZombRand(100) < math.min(20, 5 + mph - RIB_FROM) then
        part:setFractureTime(20 + ZombRand(15))
        if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
        tell(p, "UI_RVFSeatBelts_rib")
        log(p, "cracked rib from the belt")
    end
end

local function onPlayerGetDamage(character, damageType, damage)
    if damageType ~= "CARCRASHDAMAGE" or (damage or 0) < 10 or not isPlayer(character) then return end
    local belt = B.worn(character)
    log(character, "crash " .. math.floor(damage) .. " (" .. math.floor(damage * MPH_PER_CRASH_DAMAGE + 0.5) .. " mph lost), " .. (belt or "no") .. " belt")
    if belt then beltMark(character, belt, damage) end
end

local function bruiseMinute(p)
    local rec = record(p)
    if not rec.bruise then return end
    local left = rec.bruise.ends - getGameTime():getWorldAgeHours()
    if left <= 0 then
        rec.bruise = nil
        return
    end
    local part = p:getBodyDamage():getBodyPart(BodyPartType[rec.bruise.part])
    local pain = BRUISE_PAIN * left / BRUISE_HOURS
    if part:getAdditionalPain() >= pain then return end
    part:setAdditionalPain(pain)
    if isServer() then syncBodyPart(part, ALL_PART_FLAGS) end
end

local function everyMinute()
    for _, p in ipairs(allPlayers()) do
        if not p:isDead() then bruiseMinute(p) end
    end
end

local function onClientCommand(module, command, p, args)
    if module ~= B.MODULE then return end
    if command == "belt" and type(args) == "table" then
        S.belt(p, args.on == true)
    elseif command == "hello" then
        send(p)
    end
end

Events.OnInitGlobalModData.Add(function() B.records = ModData.getOrCreate(B.MODULE) end)
Events.OnClientCommand.Add(onClientCommand)
Events.OnPlayerGetDamage.Add(onPlayerGetDamage)
Events.EveryOneMinute.Add(everyMinute)
