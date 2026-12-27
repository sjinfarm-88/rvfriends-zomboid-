if isClient() then return end
require "RVFRoadPhysics/Winch"

local R = RVFRoadPhysics
local Winch = R.Winch
local Winches = {}
R.Winches = Winches

local BATTERY = 60 * 3600
local MOST_AT_ONCE = 5000
local HEARD = 20
local CONTROLS_REACH = 10
local SILENT_MS = 5000
local HALF_LOAD_AMPS, QUICKER_THAN_REAL, RIGHTING_SECONDS = 285, 5, 10

local out = {}
Winches.out = out
local heardAt = {}

local function tell(rope)
    if isServer() then sendServerCommand("RVFRoadPhysics", "rope", rope)
    elseif R.Ropes then R.Ropes.hear(rope) end
end

local function targetOf(rope)
    return { load = rope.load and getVehicleById(rope.load) or false, front = rope.front, x = rope.x, y = rope.y, z = rope.z }
end

local function away(rope, why)
    out[rope.truck] = nil
    local truck = getVehicleById(rope.truck)
    if truck then Winch.showHook(truck, true) end
    tell({ truck = rope.truck, away = true, why = why, by = rope.by, carrier = rope.carrier })
end

local function stop(rope, why)
    rope.reels = false
    rope.why = why
    tell(rope)
    rope.why = nil
end

function Winches.take(player, truck)
    local piece = Winch.of(truck)
    if out[truck:getId()] or not piece or Winch.broken(truck) then return false end
    local rope = { truck = truck:getId(), kg = piece.winch, line = piece.line, carrier = Winch.idOf(player), by = Winch.idOf(player) }
    out[rope.truck] = rope
    Winch.showHook(truck, false)
    tell(rope)
    return true
end

function Winches.tie(player, truck, target)
    local rope = out[truck:getId()]
    if not rope or rope.carrier ~= Winch.idOf(player) or Winch.whyNot(truck, target, player) then return false end
    rope.carrier = nil
    rope.load = target.load and target.load:getId() or nil
    rope.front, rope.x, rope.y, rope.z = target.front == true, target.x, target.y, target.z
    tell(rope)
    return true
end

function Winches.free(_, truck)
    local rope = out[truck:getId()]
    if rope then away(rope) end
    return rope ~= nil
end

local function mayRun(player, truck)
    return Winch.apart(player:getX(), player:getY(), truck:getX(), truck:getY()) <= Winch.of(truck).line + CONTROLS_REACH
end

local function reel(player, rope, truck, on)
    if rope.carrier or not mayRun(player, truck) then return end
    local why = on and Winch.broken(truck) or nil
    rope.by = Winch.idOf(player)
    if why or not on then return stop(rope, why) end
    heardAt[rope.truck] = getTimestampMs()
    rope.reels = true
    tell(rope)
end

local function drain(truck, ampSeconds)
    local battery = truck:getBattery()
    local item = battery and battery:getInventoryItem()
    if not item then return end
    item:setUsedDelta(math.max(0, item:getCurrentUsesFloat() - ampSeconds / BATTERY))
    truck:transmitPartUsedDelta(battery)
end

function Winches.righted(truck)
    drain(truck, HALF_LOAD_AMPS * QUICKER_THAN_REAL * RIGHTING_SECONDS)
end

local function used(player, rope, truck, args)
    if not rope.reels or rope.by ~= Winch.idOf(player) then return end
    heardAt[rope.truck] = getTimestampMs()
    drain(truck, math.max(0, math.min(MOST_AT_ONCE, tonumber(args.ampSeconds) or 0)))
    addSound(truck, math.floor(truck:getX()), math.floor(truck:getY()), math.floor(truck:getZ()), HEARD, HEARD)
    local why = Winch.broken(truck)
    if why or args.stop then stop(rope, why or args.stuck and "It won't move any further" or nil) end
end

local COMMANDS = {
    reel = function(player, rope, truck, args) reel(player, rope, truck, args.on == true) end,
    used = used,
    drop = function(player, rope)
        if rope.carrier == Winch.idOf(player) then away(rope, "The hook is back at the truck") end
    end,
}

function Winches.command(module, command, player, args)
    if module ~= "RVFRoadPhysics" then return end
    if command == "ropes" and isServer() then
        for _, rope in pairs(out) do sendServerCommand(player, "RVFRoadPhysics", "rope", rope) end
        sendServerCommand(player, "RVFRoadPhysics", "thoseWereAllRopes", {})
        return
    end
    local rope = COMMANDS[command] and args and out[args.truck]
    local truck = rope and getVehicleById(rope.truck)
    if truck then COMMANDS[command](player, rope, truck, args) end
end

local function lostHold(rope)
    if rope.carrier then return nil end
    if rope.load then return not getVehicleById(rope.load) and "The hook came off" or nil end
    local square = getCell():getGridSquare(math.floor(rope.x), math.floor(rope.y), rope.z)
    if not square then return "The hook came off" end
    return not square:getTree() and "The tree is gone" or nil
end

--- Forced by the game: a paused one sends nothing either, but only one without a server can be paused by its player
local function isSilent(rope)
    return isServer() and getTimestampMs() - heardAt[rope.truck] >= SILENT_MS
end

local function endedBy(rope)
    local truck = getVehicleById(rope.truck)
    if not truck or not Winch.of(truck) then return "The winch is gone" end
    local lost = lostHold(rope)
    if lost then return lost end
    local person = Winch.person(rope.carrier)
    if rope.carrier and (not person or person:isDead() or person:getVehicle()) then return "The hook is back at the truck" end
    local length = person and Winch.apart(person:getX(), person:getY(), truck:getX(), truck:getY()) or Winch.length(truck, targetOf(rope))
    return length > rope.line + Winch.MORE_ROPE and "The rope ran out and the hook came off" or nil
end

function Winches.look()
    local gone = {}
    for _, rope in pairs(out) do
        local why = endedBy(rope)
        if why then gone[#gone + 1] = { rope = rope, why = why }
        elseif rope.reels and (not Winch.person(rope.by) or isSilent(rope)) then stop(rope, "The winch stopped because nobody was there to run it") end
    end
    for _, one in ipairs(gone) do away(one.rope, one.why) end
end

Events.OnClientCommand.Add(Winches.command)
Events.EveryOneMinute.Add(Winches.look)
