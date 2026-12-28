local G = dofile("tools/lua-tests/game.lua")

local ROOT = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local LATENCY = 2
SandboxVars = { RVFRoadworthy = {} }
local clock = { hours = 1000, ms = 1000000, turn = 0 }
local world, players, mail = {}, {}, {}

local function overTheWire(value, path)
    if type(value) ~= "table" then
        if value ~= nil and type(value) ~= "number" and type(value) ~= "string" and type(value) ~= "boolean" then
            G.check(false, "only plain values can be sent, not a " .. type(value) .. " at " .. path)
        end
        return value
    end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = overTheWire(inner, path .. "." .. tostring(key)) end
    return copy
end

local function post(to, event, ...)
    mail[#mail + 1] = { at = clock.turn + LATENCY, to = to, event = event, args = { ... } }
end

local function newPeer(role, me)
    local peer = { role = role, me = me, events = {}, brakes = {}, sounds = {}, cars = {} }
    local env = setmetatable({}, { __index = _G })
    env._G, peer.env = env, env
    env.isClient = function() return role == "client" end
    env.isServer = function() return role == "server" end
    env.ZombRandFloat = function(low, high) return low + (high - low) * 0.5 end
    env.getGameTime = function()
        return { getWorldAgeHours = function() return clock.hours end, getMinutesPerDay = function() return 90 end,
        getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return 9 end }
    end
    env.getTimestampMs = function() return clock.ms end
    env.getClimateManager = function() return { getTemperature = function() return 10 end, isRaining = function() return false end } end
    env.getText = function(key) return key end
    env.sendRemoveItemFromContainer = function() end
    env.addXp = function(player, _, amount) player.xp = (player.xp or 0) + amount end
    env.Perks, env.Metabolics = { Mechanics = "Mechanics" }, {}
    env.HaloTextHelper = { addText = function(_, text) peer.told = text end }
    env.print = function() end
    env.getOnlinePlayers = function()
        return { size = function() return #players end, get = function(_, i) return players[i + 1] end }
    end
    env.getSpecificPlayer = function(i) return i == 0 and me or nil end
    env.getVehicleById = function(id) return world[id] and peer.car(world[id]) end
    env.sendClientCommand = function(player, module, command, args)
        post("server", "OnClientCommand", module, command, player, overTheWire(args, command))
    end
    env.sendServerCommand = function(player, module, command, args)
        post(player, "OnServerCommand", module, command, overTheWire(args, command))
    end
    env.RVFRW_setBrakes = function(vehicle, pedal, springs, towed)
        peer.brakes[vehicle:getId()] = { pedal = pedal, springs = springs, towed = towed }
    end
    env.RVFRW_onThrottle = function() return peer.gas == true end
    env.RVFRW_brakesVersion = function() return "test" end
    env.Events = setmetatable({}, { __index = function(_, name)
        return { Add = function(f)
            peer.events[name] = peer.events[name] or {}
            table.insert(peer.events[name], f)
        end }
    end })
    local base = {}
    function base:derive() return setmetatable({}, { __index = self }) end
    function base.new(class, character) return setmetatable({ character = character }, { __index = class }) end
    function base.stop() end
    env.ISBaseTimedAction = base
    local loaded = {}
    function peer.load(path)
        local chunk = assert(loadfile(ROOT .. path))
        setfenv(chunk, env)
        chunk()
    end
    env.require = function(name)
        if loaded[name] or not name:find("^RVFRoadworthy") then return end
        loaded[name] = true
        peer.load((name:find("/") and "shared/" or "client/") .. name .. ".lua")
    end
    function peer.car(real)
        if peer.cars[real.id] then return peer.cars[real.id] end
        local car, data = {}, {}
        peer.cars[real.id] = car
        function car:getId() return real.id end
        function car:getScript() return { getName = function() return real.script end } end
        function car:getModData() return data end
        function car:getPartById() return nil end
        function car:getPartCount() return 0 end
        function car:getX() return real.x end
        function car:getY() return real.y end
        function car:isEngineRunning() return real.engine end
        function car:getEngineSpeed() return 1800 end
        function car:getCurrentSpeedKmHour() return 0 end
        function car:getBatteryCharge() return 1 end
        function car:getDriver() return real.driver end
        function car:isDriver(player) return real.driver == player end
        function car:getStoplightsOn() return real.lights == true end
        function car:getVehicleTowedBy() return real.towedBy and peer.car(real.towedBy) end
        function car:getVehicleTowing() return real.towing and peer.car(real.towing) end
        function car:getSquare() return {} end
        car.power = 1000
        function car:getEnginePower() return self.power end
        function car:getEngineQuality() return 100 end
        function car:getEngineLoudness() return 40 end
        function car:setEngineFeature(_, _, power) self.power = power end
        function car:engineDoStalling() end
        function car:playSound(name) peer.sounds[#peer.sounds + 1] = name end
        function car:getEmitter() return { playSound = function(_, name) car:playSound(name) return 1 end, stopSound = function() end } end
        return car
    end
    return peer
end

local peers = { server = newPeer("server") }
local function join(name)
    local player = { name = name, x = 0, y = 0 }
    local peer = newPeer("client", player)
    peers[player] = peer
    function player:getX() return self.x end
    function player:getY() return self.y end
    function player:DistToProper() return 3 end
    function player:isLocalPlayer() return true end
    function player:getPerkLevel() return self.level or 0 end
    function player:isRecipeActuallyKnown() return true end
    function player:getDescriptor() return { getForename = function() return name end } end
    function player:getVehicle() return self.sits and (peers.now or peer).car(self.sits) end
    function player:getInventory()
        return { getUsesTypeRecurse = function() return 5 end, getItemCountRecurse = function() return 5 end,
            getFirstTypeRecurse = function(_, item)
                player.used = (player.used or 0) + (item == "Base.NormalBrake2" and 1 or 0)
            end }
    end
    peer.env.require("RVFRoadworthy_Client")
    players[#players + 1] = player
    return player, peer
end
peers.server.env.require("RVFRoadworthy/State")
peers.server.load("server/RVFRoadworthy_Server.lua")
for _, peer in pairs(peers) do peer.env.RVFRW.Shop.around = function() return { items = {} } end end

local function fire(peer, event, ...)
    peers.now = peer
    for _, f in ipairs(peer.events[event] or {}) do f(...) end
    peers.now = nil
end

local function run(seconds)
    for _ = 1, seconds * 10 do
        clock.turn, clock.ms, clock.hours = clock.turn + 1, clock.ms + 100, clock.hours + 0.1 / 225
        local due = mail
        mail = {}
        for _, letter in ipairs(due) do
            if letter.at > clock.turn then mail[#mail + 1] = letter else fire(peers[letter.to], letter.event, unpack(letter.args)) end
        end
        fire(peers.server, "OnTick")
        for _, player in ipairs(players) do fire(peers[player], "OnTick") end
    end
end

local function sit(player, vehicle, drives)
    if player.sits and player.sits.driver == player then player.sits.driver = nil end
    player.sits = vehicle
    if vehicle and drives then vehicle.driver = player end
    if vehicle then fire(peers[player], "OnEnterVehicle", player) end
end

local semi = { id = 1, script = "SemiTruckBox", x = 0, y = 0, engine = false }
local box = { id = 2, script = "SemiTrailerVan", x = 0, y = 10, engine = false, towedBy = semi }
semi.towing = box
world[1], world[2] = semi, box
local ann, annPC = join("Ann")
local bo, boPC = join("Bo")
local far, farPC = join("Far")
far.x = 900
local truckOnServer = peers.server.car(semi):getModData()
local boxOnServer = peers.server.car(box):getModData()

sit(ann, semi, true)
sit(bo, semi, false)
run(2)
G.check(annPC.brakes[1] and annPC.brakes[1].springs == 1, "the driver's PC hears that the parking brake is set")
G.check(boPC.brakes[1] and boPC.brakes[1].springs == 1, "and so does the passenger's")
G.same(next(farPC.brakes), nil, "somebody far away is sent nothing")
G.same(next(annPC.car(semi):getModData()), nil, "a client never makes up a history of its own")

semi.engine = true
run(90)
peers.now = boPC
boPC.env.RVFRW.Client.send(bo, "release", boPC.car(semi))
peers.now = nil
run(1)
G.same(truckOnServer.RVFRoadworthy.parked, true, "a passenger can't release the parking brake")
annPC.gas = true
run(2)
G.same(truckOnServer.RVFRoadworthy.parked, false, "the driver releases it with the gas")
G.check(annPC.brakes[1].springs == 0 and boPC.brakes[1].springs == 0, "and both PCs let go of the wheels")
G.same(boPC.sounds[#boPC.sounds], "RVFAirBrakeRelease", "the passenger hears the air")
run(60)
G.check(annPC.brakes[2].springs == 0 and annPC.brakes[2].towed > 0.3, "the driver's PC brakes the trailer")

annPC.gas = false
sit(ann, nil)
run(2)
G.check(truckOnServer.RVFRoadworthy.parked and boPC.brakes[1].springs == 1, "when the driver gets out the truck parks, for the passenger too")
sit(bo, semi, true)
boPC.gas = true
run(3)
G.check(boPC.brakes[1].springs == 0 and boPC.brakes[2].springs == 0, "the passenger takes the wheel and drives off")
run(1)
peers.now = annPC
annPC.env.RVFRW.Client.send(ann, "park", annPC.car(semi))
peers.now = nil
run(1)
G.same(truckOnServer.RVFRoadworthy.parked, false, "somebody beside the truck can't park it")

local late, latePC = join("Late")
run(12)
G.check(latePC.brakes[1] ~= nil and latePC.brakes[2] ~= nil, "a player who joins later knows both within 12 seconds")
boPC.gas = false
sit(bo, nil)
semi.engine = false
run(2)

local function begin(player, id)
    peers.now = peers.server
    local class = peers.server.env.RVFRWJob
    local job = class.new(class, player, peers.server.car(box), id, 0.99)
    local length, started = job.maxTime / 50 * 1000, clock.ms
    job.netAction = {
        getProgress = function() return (clock.ms - started) / length end,
        forceComplete = function() length = clock.ms - started end,
    }
    job:serverStart()
    peers.now = nil
    return job
end

local function finished(job)
    return job.netAction:getProgress() >= 1
end

boxOnServer.RVFRoadworthy.lining = 0.95
ann.level, bo.level = 10, 10
local first = begin(ann, "linings")
G.same(first.done, 0, "a client can't claim that the work is nearly done")
G.same(first:isUsingTimeout(), false, "the game doesn't give up on a long job")
run(150)
local second = begin(bo, "linings")
run(140)
G.check(not finished(first) and not finished(second), "two people are still at it after 290 seconds")
run(12)
G.check(finished(first) and finished(second), "2 shop hours take 450 seconds alone, 300 when the second joins at 150")
peers.now = peers.server
G.check(first:complete() and second:complete(), "both finish together")
peers.now = nil
G.same(boxOnServer.RVFRoadworthy.lining, 0, "the linings are new")
G.same((ann.used or 0) + (bo.used or 0), 2, "one set of parts is used, not two")
G.check(ann.xp == 20 and bo.xp == 20, "both learn from it")

local alone = begin(ann, "brakeAdjust")
local gaveUp = begin(bo, "brakeAdjust")
run(45)
gaveUp:serverStop()
local kept = boxOnServer.RVFRoadworthy.work.brakeAdjust
G.check(kept > 0.35 and kept < 0.45, "somebody who stops leaves their share behind: " .. kept)
run(30)
G.check(finished(alone), "and the other one is done sooner")

G.finish()
