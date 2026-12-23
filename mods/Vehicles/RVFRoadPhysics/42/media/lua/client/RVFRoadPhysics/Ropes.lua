require "RVFRoadPhysics/Winch"

-- What this machine knows about ropes: Java draws them and pulls, the player who runs a winch reports what it takes.
local R = RVFRoadPhysics
local Winch = R.Winch
local Ropes = { list = {} }
R.Ropes = Ropes

local LOOK_EVERY = 500
local STUCK_AFTER = 4
local WHINE = "RVFWinchReel"
local whines = {}
local lookAgain = 0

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

--- @return whether the rope is laid out here, which takes both vehicles in view
local function lay(rope)
    local truck = getVehicleById(rope.truck)
    if not truck then
        whines[rope.truck] = nil
        return false
    end
    local load = rope.load and getVehicleById(rope.load)
    local laid = not rope.away and (load or not rope.load) and RVFRoadPhysics_winch(truck, {
        kg = rope.kg, carrier = Winch.person(rope.carrier), load = load, front = rope.front, x = rope.x, y = rope.y, z = rope.z, reels = rope.reels, by = Winch.person(rope.by),
    })
    if rope.away then RVFRoadPhysics_winch(truck, nil) end
    whine(truck, laid == true and rope.reels == true)
    return laid
end

local function say(rope)
    local person = isMine(rope.carrier) or isMine(rope.by)
    if person then HaloTextHelper.addBadText(person, rope.why) end
end

function Ropes.hear(rope)
    if not RVFRoadPhysics_winch then return end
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
    local now = truck and RVFRoadPhysics_winchNow(truck)
    if not now then return lay(rope) end
    local carrier, runner = isMine(rope.carrier), rope.reels and isMine(rope.by)
    if carrier and lostHold(carrier) then send(carrier, "drop", { truck = rope.truck }) end
    if runner then
        local stuck = now.still > STUCK_AFTER
        send(runner, "used", { truck = rope.truck, ampSeconds = now.ampSeconds, stop = now.home or stuck, stuck = stuck and not now.home })
    end
end

function Ropes.tick()
    if getTimestampMs() < lookAgain then return end
    lookAgain = getTimestampMs() + LOOK_EVERY
    local ropes = {}
    for _, rope in pairs(Ropes.list) do ropes[#ropes + 1] = rope end
    for _, rope in ipairs(ropes) do look(rope) end
end

--- The rope that goes from or to this vehicle
function Ropes.at(vehicle)
    local id = vehicle:getId()
    if Ropes.list[id] then return Ropes.list[id] end
    for _, rope in pairs(Ropes.list) do
        if rope.load == id then return rope end
    end
    return nil
end

function Ropes.atTree(x, y, z)
    for _, rope in pairs(Ropes.list) do
        if not rope.load and not rope.carrier and rope.x == x and rope.y == y and rope.z == z then return rope end
    end
    return nil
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
    if module == "RVFRoadPhysics" and command == "rope" then Ropes.hear(rope) end
end)
Events.OnGameStart.Add(function()
    if isClient() then sendClientCommand(getPlayer(), "RVFRoadPhysics", "ropes", {}) end
end)
