local G = dofile("tools/lua-tests/game.lua")
local LUA = "mods/Body/RVFCarry/42/media/lua/"
local STRENGTH_9, STRENGTH_10, STRENGTH_0 = 2.26, 2.5, 0.8

SandboxVars = { RVFCarry = { StopTimes = 2 } }
local sent = {}
function sendServerCommand(player, module, command, args) sent[#sent + 1] = { player, module, command, args } end
function sendClientCommand(player, module, command) sent[#sent + 1] = { player, module, command } end

local function newPlayer(strength, delta)
    local p = { base = 8, mod = strength, delta = delta or 1, capacity = 50, sets = 0 }
    local inventory = {}
    function inventory:getCapacity() return math.min(p.capacity, 100) end
    function inventory:setCapacity(n) p.capacity = n; p.sets = p.sets + 1 end
    function p:getInventory() return inventory end
    function p:getMaxWeightBase() return self.base end
    function p:setMaxWeightBase(n) self.base = math.floor(n) end
    function p:getMaxWeightDelta() return self.delta end
    function p:getWeightMod() return self.mod end
    function p:getUsername() return "Rex" end
    function p:getPlayerNum() return 0 end
    function p:getOnlineID() return 7 end
    function p:isDead() return self.dead == true end
    return p
end

local function load(server, client, framework)
    G.server, G.client, G.events, UnifiedCarryWeightFramework, RVFCarry = server, client, {}, framework, nil
    for name in pairs(Events) do Events[name] = nil end
    sent = {}
    dofile(LUA .. "shared/RVFCarry.lua")
    dofile(LUA .. "client/RVFCarry_Client.lua")
    dofile(LUA .. "server/RVFCarry_Server.lua")
end
local function minutes(n) for _ = 1, n do G.fire("EveryOneMinute") end end

load(false, false)
G.same(G.logged("[RVFCarry] 1.0.0 ready"), 1, "one ready line with the version")
for _, case in ipairs({ { STRENGTH_0, 1, 50 }, { STRENGTH_10, 1, 50 }, { STRENGTH_9, 1.875 * 1.09, 72 },
    { STRENGTH_10, 1.875 * 1.3, 96 }, { STRENGTH_10, 5, 100 } }) do
    G.players = { newPlayer(case[1], case[2]) }
    minutes(1)
    G.same(G.players[1].capacity, case[3], "strength factor " .. case[1] .. " and multiplier " .. case[2])
end

for name, broken in pairs({ nothing = 0 / 0, endless = 1 / 0 }) do
    local dying = newPlayer(STRENGTH_0, broken)
    G.players = { dying }
    minutes(4)
    G.same(dying.capacity, 50, "a carry mod that divides by a dying player's 0 (" .. name .. ") leaves the game's stop")
end

local p = newPlayer(STRENGTH_9, 2)
G.players = { p }
minutes(1)
p.delta = 1
minutes(2)
for _ = 1, 5 do RVFCarry.refresh(p) end
G.same(p.capacity, 72, "two minutes of a lower number and any refreshes leave the stop alone")
p.delta = 2
minutes(1)
p.delta = 1
minutes(2)
G.same(p.capacity, 72, "a number that came back starts the count again")
minutes(1)
G.same(p.capacity, 50, "a number that stays lower brings the stop down")
local sets = p.sets
minutes(5)
G.same(p.sets, sets, "nothing is written while nothing changes")
p.dead, p.delta = true, 2
minutes(1)
G.same(p.capacity, 50, "a dead player is left alone")

p = newPlayer(STRENGTH_9)
G.players = { p }
local spine, perk = 3, 4
RVFCarry.addSource("spine", function() return spine end)
RVFCarry.addSource("perk", function() return perk end)
minutes(3)
G.same(p.base, 15, "two bonuses are added once, not every minute")
p.base = 8
minutes(1)
G.same(p.base, 15, "a wiped bonus comes back")
p.base = p.base + 2
minutes(1)
G.same(p.base, 17, "another mod's own bonus stays")
p.base, spine = 8, 0
minutes(1)
G.same(p.base, 12, "a bonus given up after a wipe never takes the base below the game's 8")
perk = 0
RVFCarry.refresh(p)
G.same(p.base, 8, "refresh counts at once, back to the game's 8")
RVFCarry.addSource("broken", function() error("no such perk") end)
perk = 4
minutes(3)
G.same(p.base, 12, "a broken bonus doesn't stop the others")
G.same(G.logged("broken failed"), 1, "and is named once")

local framework = { base = nil, runs = 0 }
function framework.registerBaseModifier(def) framework.base = def end
function framework.recomputeAll(player)
    framework.runs = framework.runs + 1
    player:setMaxWeightBase(8 + framework.base.resolve({ player = player }).add)
end
load(false, false, framework)
p = newPlayer(STRENGTH_9)
G.players = { p }
minutes(2)
G.same(framework.runs, 0, "without a bonus the framework is left alone")
RVFCarry.addSource("spine", function() return 3 end)
minutes(3)
G.same(framework.runs, 1, "a new bonus asks the framework once")
framework.recomputeAll(p)
G.same(p.base, 11, "the framework's hourly pass keeps the bonus")

load(true, false)
p = newPlayer(STRENGTH_9, 2)
G.players = { p }
minutes(3)
G.same(#sent, 1, "the server tells the player's game once")
G.same(sent[1][4].id .. " " .. sent[1][4].stop, "7 72", "with the player and the stop")
G.fire("OnClientCommand", "RVFCarry", "ask", p, {})
G.same(#sent, 2, "and again when asked")
G.fire("OnClientCommand", "Other", "ask", p, {})
G.same(#sent, 2, "but not for another mod's message")

load(false, true)
p = newPlayer(STRENGTH_9)
G.players = { p }
minutes(1)
G.same(sent[1] and sent[1][3], "ask", "a player's game asks the server until it knows")
G.fire("OnServerCommand", "RVFCarry", "stop", { id = 7, stop = 72 })
G.same(p.capacity, 72, "and copies the answer")
p.capacity = 50
minutes(1)
G.same(p.capacity .. " " .. #sent, "72 1", "it puts the stop back when something resets it, without asking again")
G.players = { newPlayer(STRENGTH_0) }
minutes(1)
G.same(#sent, 2, "a new character asks again")

G.finish()
