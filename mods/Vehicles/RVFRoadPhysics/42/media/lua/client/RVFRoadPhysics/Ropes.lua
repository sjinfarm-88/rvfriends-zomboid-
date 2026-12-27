require "RVFRoadPhysics/Winch"

local R = RVFRoadPhysics
local Winch = R.Winch
local Ropes = { list = {} }
R.Ropes = Ropes

local LOOK_EVERY = 500
local ASK_EVERY = 3000
local STUCK_AFTER = 4
local WHINE = "RVFWinchReel"
local whines = {}
local lookAgain, askAgain = 0, 0
local knowsAll = false

local function isMine(id)
    local person = id and Winch.person(id)
    return person and person:isLocalPlayer() and person or nil
end

local function whine(truck, on)
    local id = truck:getId()
    if on == (whines[id] ~= nil) then return end
    if on then whines[id] = truck:getEmitter():playSound(WHINE)
    else
        truck:getEmitter():stopSoundByName(WHINE)
        whines[id] = nil
    end
end

local function lay(rope)
    local truck = getVehicleById(rope.truck)
    if not truck then
        whines[rope.truck] = nil
        return
    end
    Winch.showHook(truck, rope.away == true)
    if not RVFRoadPhysics_winch then return end
    local load = rope.load and getVehicleById(rope.load)
    local laid = not rope.away and (load or not rope.load) and RVFRoadPhysics_winch(truck, {
        kg = rope.kg, carrier = Winch.person(rope.carrier), load = load, front = rope.front, x = rope.x, y = rope.y, z = rope.z, reels = rope.reels, by = Winch.person(rope.by),
    })
    if rope.away then RVFRoadPhysics_winch(truck, nil) end
    whine(truck, laid == true and rope.reels == true)
end

local function say(rope)
    local person = isMine(rope.carrier) or isMine(rope.by)
    if person then HaloTextHelper.addBadText(person, rope.why) end
end

function Ropes.hear(rope)
    Ropes.list[rope.truck] = not rope.away and rope or nil
    lay(rope)
    if rope.why then say(rope) end
end

local function send(player, command, args)
    sendClientCommand(player, "RVFRoadPhysics", command, args)
end

local function lostHold(player)
    return player:isRunning() or player:isSprinting() or player:getVehicle() ~= nil or player:isDead()
end

local function look(rope)
    local truck = getVehicleById(rope.truck)
    local now = truck and RVFRoadPhysics_winchNow and RVFRoadPhysics_winchNow(truck)
    if not now then return lay(rope) end
    Winch.showHook(truck, false)
    local carrier, runner = isMine(rope.carrier), rope.reels and isMine(rope.by)
    if carrier and lostHold(carrier) then send(carrier, "drop", { truck = rope.truck }) end
    if runner then
        local stuck = now.still > STUCK_AFTER
        send(runner, "used", { truck = rope.truck, ampSeconds = now.ampSeconds, stop = now.home or stuck, stuck = stuck and not now.home })
    end
end

--- Forced by the game: it sends nothing to a server before the first tick, and the server may not know the player for a while after it
local function askForRopes()
    if knowsAll or not isClient() or getTimestampMs() < askAgain then return end
    askAgain = getTimestampMs() + ASK_EVERY
    send(getPlayer(), "ropes", {})
end

function Ropes.tick()
    if getTimestampMs() < lookAgain then return end
    lookAgain = getTimestampMs() + LOOK_EVERY
    askForRopes()
    local ropes = {}
    for _, rope in pairs(Ropes.list) do ropes[#ropes + 1] = rope end
    for _, rope in ipairs(ropes) do look(rope) end
end

local function ropesThat(fitting)
    local found = {}
    for _, rope in pairs(Ropes.list) do
        if fitting(rope) then found[#found + 1] = rope end
    end
    return found
end

function Ropes.isOut(truck)
    return Ropes.list[truck:getId()] ~= nil
end

function Ropes.at(vehicle)
    local id = vehicle:getId()
    return ropesThat(function(rope) return rope.truck == id or rope.load == id end)
end

function Ropes.atTree(x, y, z)
    return ropesThat(function(rope) return not rope.load and not rope.carrier and rope.x == x and rope.y == y and rope.z == z end)
end

function Ropes.carriedBy(player)
    for _, rope in pairs(Ropes.list) do
        if rope.carrier and rope.carrier == Winch.idOf(player) then return rope end
    end
    return nil
end

function Ropes.reel(player, rope, on)
    send(player, "reel", { truck = rope.truck, on = on })
end

function Ropes.drop(player, rope)
    send(player, "drop", { truck = rope.truck })
end

Events.OnTick.Add(Ropes.tick)
Events.OnServerCommand.Add(function(module, command, rope)
    if module ~= "RVFRoadPhysics" then return end
    if command == "rope" then Ropes.hear(rope)
    elseif command == "thoseWereAllRopes" then knowsAll = true end
end)
