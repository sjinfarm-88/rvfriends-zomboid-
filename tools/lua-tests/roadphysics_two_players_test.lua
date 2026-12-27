local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Vehicles/RVFRoadPhysics/42/media/lua/"

local ANNA, BEN, CORA = 7, 9, 11
local RANGER, WRECK, SECOND_RANGER, ROLLED = 21, 22, 23, 24
local TEN_SECONDS_AT_HALF_LOAD, WHOLE_BATTERY = 285 * 5 * 10, 60 * 3600

local people = {
    [ANNA] = { x = 100, y = 104, known = true, breath = 1, strain = 0 },
    [BEN] = { x = 103, y = 110, known = true, breath = 1, strain = 0 },
    [CORA] = { x = 100, y = 108, known = false, breath = 1, strain = 0 },
}
local cars = {
    [RANGER] = { x = 100, y = 100, winch = true, charge = 0.5 },
    [WRECK] = { x = 100, y = 120 },
    [ROLLED] = { x = 110, y = 118, up = 0 },
}
local trees = { ["104,112,0"] = true }
local mail, machines, clock = {}, {}, 0

local function vec(x, y, z) return { x = function() return x end, y = function() return y end, z = function() return z end } end

-- Forced by the game: it sends an empty table as none at all.
local function travels(message)
    local copy
    for key, value in pairs(message) do
        local kind = type(value)
        if kind ~= "number" and kind ~= "string" and kind ~= "boolean" then error(key .. " can't be sent: it is a " .. kind) end
        copy = copy or {}
        copy[key] = value
    end
    return copy
end

local function newVehicle(machine, id)
    local car, server = cars[id], machine.isServer()
    machine.hook[id] = true
    local emitter = { playSound = function() machine.whines[id] = true return 1 end, stopSoundByName = function() machine.whines[id] = nil end }
    local battery = { getInventoryItem = function() return {
        getCurrentUsesFloat = function() return car.charge end,
        setUsedDelta = function(_, left)
            if not server then error("only the server may change a battery") end
            car.charge = left
        end,
    } end }
    local bumper = { getCondition = function() return 50 end, setModelVisible = function(_, _, there)
        machine.hook[id] = there
        for _, other in pairs(server and machines or {}) do
            if other.sees(id) then other.hook[id] = there end
        end
    end }
    return {
        getId = function() return id end,
        getX = function() return car.x end,
        getY = function() return car.y end,
        getZ = function() return 0 end,
        getMass = function() return 1500 end,
        getScript = function() return { getExtents = function() return vec(1.8, 1.5, 5) end, getCenterOfMassOffset = function() return vec(0, 0.3, 0) end } end,
        getWorldPos = function(_, x, _, z) return vec(car.x + x, car.y + z, 0) end,
        getUpVectorDot = function() return car.up or 1 end,
        getBatteryCharge = function() return car.charge end,
        getBattery = function() return battery end,
        transmitPartUsedDelta = function() end,
        getDriver = function() end,
        isEngineRunning = function() return false end,
        getCurrentAbsoluteSpeedKmHour = function() return 0 end,
        isRemovedFromWorld = function() return false end,
        getEmitter = function() return emitter end,
        getPartById = function() return car.winch and bumper or nil end,
    }
end

local function newPerson(id, me)
    local person = people[id]
    local stats = { get = function() return person.breath end, remove = function(_, _, amount) person.breath = person.breath - amount end }
    return {
        getOnlineID = function() return id end,
        getX = function() return person.x end,
        getY = function() return person.y end,
        getZ = function() return 0 end,
        getVehicle = function() end,
        getStats = function() return stats end,
        getInventory = function() return { containsTypeRecurse = function() return false end } end,
        getPerkLevel = function() return 5 end,
        addBackMuscleStrain = function(_, amount) person.strain = person.strain + amount end,
        isLocalPlayer = function() return id == me end,
        isDead = function() return false end,
        isRunning = function() return person.runs == true end,
        isSprinting = function() return false end,
        isTimedActionInstant = function() return false end,
    }
end

local function events(machine)
    local handlers = {}
    machine.Events = setmetatable({}, { __index = function(_, name)
        return { Add = function(handler)
            handlers[name] = handlers[name] or {}
            table.insert(handlers[name], handler)
        end, Remove = function() end }
    end })
    machine.fire = function(name, ...)
        for _, handler in ipairs(handlers[name] or {}) do handler(...) end
    end
end

local function messages(machine, me)
    machine.sendServerCommand = function(first, second, third, fourth)
        if fourth then mail[#mail + 1] = { to = first:getOnlineID(), second, third, travels(fourth) }
        else mail[#mail + 1] = { first, second, travels(third) } end
    end
    -- Forced by the game: it sends nothing before its first update (GameClient.ingame)
    machine.sendClientCommand = function(player, module, command, args)
        if machine.inGame then mail[#mail + 1] = { from = player:getOnlineID(), module, command, travels(args) } end
    end
end

local function world(machine, me)
    local vehicles, persons = {}, {}
    machine.hook, machine.whines, machine.outOfView = {}, {}, {}
    machine.sees = function(id) return cars[id] ~= nil and not machine.outOfView[id] end
    machine.comesIntoView = function(id)
        machine.outOfView[id], vehicles[id] = nil, nil
        machine.getVehicleById(id)
    end
    machine.getVehicleById = function(id)
        if not machine.sees(id) then return nil end
        vehicles[id] = vehicles[id] or newVehicle(machine, id)
        return vehicles[id]
    end
    machine.getPlayerByOnlineID = function(id)
        if not people[id] then return nil end
        persons[id] = persons[id] or newPerson(id, me)
        return persons[id]
    end
    machine.getPlayer = function() return machine.getPlayerByOnlineID(me) end
    machine.getOnlinePlayers = function()
        local all = {}
        for id in pairs(people) do all[#all + 1] = machine.getPlayerByOnlineID(id) end
        return G.list(all)
    end
    machine.getCell = function()
        local all = {}
        for id in pairs(cars) do all[#all + 1] = machine.getVehicleById(id) end
        return {
            getVehicles = function() return G.set(all) end,
            getGridSquare = function(_, x, y, z) return { getTree = function() return trees[x .. "," .. y .. "," .. z] and {} or nil end } end,
        }
    end
end

local function javaPart(machine)
    machine.java = {}
    machine.RVFRoadPhysics_winch = function(truck, state)
        machine.java[truck:getId()] = state
        return state ~= nil
    end
    machine.RVFRoadPhysics_winchNow = function(truck) return machine.java[truck:getId()] and machine.now end
    machine.RVFRoadPhysics_works = function() return true end
    machine.RVFRoadPhysics_raise = function(vehicle)
        machine.raised = vehicle:getId()
        return true
    end
    machine.RVFRoadPhysics_near = function()
        local all = {}
        for id in pairs(cars) do all[#all + 1] = machine.getVehicleById(id) end
        return all
    end
end

local function load(machine, file)
    local source = io.open(MOD .. file)
    local chunk = loadstring(source:read("*a"), file)
    source:close()
    setfenv(chunk, machine)
    chunk()
end

local BaseAction = {}
function BaseAction.derive(base, name) return setmetatable({ Type = name }, { __index = base }) end
function BaseAction.new(class, character) return setmetatable({ character = character }, { __index = class }) end
function BaseAction.perform() end

local function computer(me, isDedicatedServer, withoutJava)
    local machine = setmetatable({}, { __index = _G })
    machine._G = machine
    machine.isServer = function() return isDedicatedServer == true end
    machine.isClient = function() return not isDedicatedServer end
    machine.require = function() end
    machine.RVFRoadPhysics = { figures = function() return { kg = 1500 } end }
    machine.RVFVehicles = { fitted = function(vehicle) return cars[vehicle:getId()].winch and { winch = 3600, line = 30 } or nil end }
    machine.Vector3f = { new = function() return {} end }
    machine.LosUtil = { lineClear = function() return "Clear" end }
    machine.CharacterStat, machine.Perks = { ENDURANCE = "endurance" }, { Strength = "strength", Mechanics = "mechanics" }
    machine.addSound = function() machine.noises = (machine.noises or 0) + 1 end
    machine.getTimestampMs = function() return clock end
    machine.HaloTextHelper = { addBadText = function(_, text) machine.told = text end, addText = function(_, text) machine.told = text end }
    machine.ISBaseTimedAction = BaseAction
    events(machine)
    messages(machine, me)
    world(machine, me)
    if not isDedicatedServer and not withoutJava then javaPart(machine) end
    for _, file in ipairs({ "shared/RVFRoadPhysics/RVFCrash.lua", "shared/RVFRoadPhysics/Winch.lua", "shared/RVFRoadPhysics/Upright.lua", "shared/TimedActions/RVFWinchHook.lua",
        "shared/TimedActions/RVFRightVehicle.lua", "server/RVFRoadPhysics/Winches.lua" }) do load(machine, file) end
    if not isDedicatedServer then
        load(machine, "client/RVFRoadPhysics/Client.lua")
        load(machine, "client/RVFRoadPhysics/Ropes.lua")
        machines[me] = machine
    end
    return machine
end

local asked = 0
local server = computer(nil, true)

local function deliver()
    while #mail > 0 do
        local letter = table.remove(mail, 1)
        if letter.from then
            if letter[2] == "ropes" then asked = asked + 1 end
            if people[letter.from] and people[letter.from].known then server.fire("OnClientCommand", letter[1], letter[2], server.getPlayerByOnlineID(letter.from), letter[3]) end
        else
            for id, machine in pairs(machines) do
                if not letter.to or letter.to == id then machine.fire("OnServerCommand", letter[1], letter[2], letter[3]) end
            end
        end
    end
end

local function joins(machine)
    machine.fire("OnGameStart")
    deliver()
    machine.inGame = true
end

local function pass(milliseconds)
    for _ = 1, milliseconds / 500 do
        clock = clock + 500
        for _, machine in pairs(machines) do machine.fire("OnTick") end
        deliver()
    end
end

local function minute()
    server.fire("EveryOneMinute")
    deliver()
end

local function hook(id, job, truck, target, front, x, y)
    local action = server.RVFWinchHook:new(server.getPlayerByOnlineID(id), server.getVehicleById(truck), job, target and server.getVehicleById(target) or false, front or false, x or 0, y or 0, 0)
    local done = action:isValid() and action:complete()
    deliver()
    return done
end

local function reel(machine, me, on)
    machine.RVFRoadPhysics.Ropes.reel(machine.getPlayerByOnlineID(me), machine.RVFRoadPhysics.Ropes.list[RANGER], on)
    deliver()
end

local function righted(machine, me, way)
    local there = server.RVFRightVehicle:new(server.getPlayerByOnlineID(me), server.getVehicleById(ROLLED), way):complete()
    deliver()
    machine.raised = nil
    if there then machine.RVFRightVehicle:new(machine.getPlayerByOnlineID(me), machine.getVehicleById(ROLLED), way):perform() end
    return there
end

local anna, ben = computer(ANNA), computer(BEN)
joins(anna)
joins(ben)
pass(1000)
local before = asked
pass(20000)
G.check(before > 0 and asked == before, "a player asks for the ropes that are out until the server has answered, also when none is")

G.same(anna.RVFRoadPhysics.Winches, nil, "a player's machine keeps no list of its own")
G.check(hook(ANNA, "take", RANGER, RANGER, true), "Anna takes the hook")
G.check(anna.java[RANGER].carrier == anna.getPlayer() and ben.java[RANGER].carrier:getOnlineID() == ANNA, "both see it in her hand")
G.check(not server.hook[RANGER] and not anna.hook[RANGER] and not ben.hook[RANGER], "and nobody on the bumper")
people[ANNA].y = 116.5
G.check(hook(ANNA, "tie", RANGER, WRECK), "she ties it to the wreck")
G.check(ben.java[RANGER].load:getId() == WRECK and not ben.java[RANGER].carrier, "Ben sees that too")

local cora = computer(CORA)
joins(cora)
pass(4000)
G.same(cora.java[RANGER], nil, "Cora joins, and the server doesn't know her at once")
people[CORA].known = true
pass(4000)
G.check(cora.java[RANGER] and cora.java[RANGER].load:getId() == WRECK, "a few seconds later she sees the rope that was out before she came")
G.same(cora.hook[RANGER], false, "and no second hook on the bumper")
machines[CORA] = nil

cora = computer(CORA, false, true)
joins(cora)
pass(4000)
G.check(cora.RVFRoadPhysics.Ropes.list[RANGER], "a rope she hears of before our Java part is there isn't lost")
javaPart(cora)
pass(1000)
G.check(cora.java[RANGER] and cora.java[RANGER].load:getId() == WRECK, "it is laid as soon as the Java part is there")

ben.outOfView[RANGER] = true
ben.java = {}
pass(1000)
ben.comesIntoView(RANGER)
G.same(ben.hook[RANGER], true, "a truck that comes into view arrives with its hook on the bumper")
pass(1000)
G.check(ben.java[RANGER] and ben.hook[RANGER] == false, "and is put right within a second")

reel(ben, BEN, true)
G.check(anna.java[RANGER].reels and ben.java[RANGER].by:getOnlineID() == BEN and anna.whines[RANGER], "Ben reels in, and his machine is the one that pulls")
for _, machine in pairs(machines) do machine.now = { still = 0, home = false, ampSeconds = 1080 } end
pass(500)
G.check(math.abs(cars[RANGER].charge - 0.495) < 1e-9 and server.noises > 0, "the server drains the battery once")
for _, machine in pairs(machines) do machine.now = { still = 0, home = false, ampSeconds = 0 } end
for _ = 1, 10 do
    pass(3000)
    minute()
end
G.check(anna.java[RANGER].reels, "a pull goes on as long as his machine reports")
ben.outOfView[RANGER], ben.outOfView[WRECK] = true, true
ben.java = {}
pass(3000)
minute()
G.check(anna.java[RANGER].reels, "it survives a moment of silence")
pass(3000)
minute()
G.check(not anna.java[RANGER].reels and not anna.whines[RANGER] and server.RVFRoadPhysics.Winches.out[RANGER], "after five seconds without a word from him the winch stops, and the rope stays")
G.same(ben.told, "The winch stopped because nobody was there to run it", "he is told why")
ben.comesIntoView(RANGER)
ben.comesIntoView(WRECK)
pass(1000)

reel(ben, BEN, true)
machines[BEN], people[BEN] = nil, nil
minute()
G.check(not anna.java[RANGER].reels and server.RVFRoadPhysics.Winches.out[RANGER], "when he leaves the game while reeling the winch stops at once")

cars[RANGER].charge, anna.told, cora.told = 0, nil, nil
reel(anna, ANNA, true)
G.check(anna.told == "The battery of the winch truck is flat" and not cora.told, "a flat battery is told to the one who asked")
cars[RANGER].charge = 0.5

people[ANNA].x, people[ANNA].y = 110, 115
cars[SECOND_RANGER] = { x = 112, y = 104, winch = true, charge = 0.5 }
G.check(righted(anna, ANNA, "rope") and anna.raised == ROLLED, "a second winch truck rolls a car over, without our Java part on the server")
G.check(math.abs(cars[SECOND_RANGER].charge - (0.5 - TEN_SECONDS_AT_HALF_LOAD / WHOLE_BATTERY)) < 1e-9 and cars[RANGER].charge == 0.5, "it pays for it, not the one whose rope is out")
cars[SECOND_RANGER] = nil
people[ANNA].breath, people[ANNA].strain, server.noises, anna.told = 1, 0, 0, nil
G.check(not righted(anna, ANNA, "rope") and not anna.raised, "when it has driven off before the end the car stays where it is")
G.check(people[ANNA].breath == 1 and people[ANNA].strain == 0 and server.noises == 0, "it costs nothing")
G.check(anna.told and anna.told:find("Needs: ", 1, true) and not cora.told, "and only Anna reads what is missing")

people[ANNA].x, people[ANNA].y = 100, 116.5
G.check(hook(ANNA, "free", RANGER, WRECK) and not anna.java[RANGER] and not cora.java[RANGER], "Anna takes the hook off")
G.check(server.hook[RANGER] and anna.hook[RANGER] and cora.hook[RANGER], "and it is home for everybody")

people[ANNA].y = 104
hook(ANNA, "take", RANGER, RANGER, true)
people[ANNA].x, people[ANNA].y = 104, 111
G.check(hook(ANNA, "tie", RANGER, nil, false, 104.5, 112.5), "a rope is tied to a tree")
minute()
G.check(cora.java[RANGER], "it holds while the tree stands")
trees["104,112,0"], anna.told = nil, nil
minute()
G.check(not cora.java[RANGER] and cora.hook[RANGER], "it comes off when the tree is cut down")

people[ANNA].x, people[ANNA].y = 100, 104
hook(ANNA, "take", RANGER, RANGER, true)
people[ANNA].runs = true
pass(1000)
G.check(not cora.java[RANGER] and anna.told == "The hook is back at the truck", "running drops the hook")
people[ANNA].runs = nil
hook(ANNA, "take", RANGER, RANGER, true)
machines[ANNA], people[ANNA] = nil, nil
minute()
G.check(not cora.java[RANGER] and cora.hook[RANGER], "Anna leaves with the hook in hand: it goes home")

G.finish()
