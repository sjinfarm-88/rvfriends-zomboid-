-- The player's side of the seat belt: the key it shares with crafting, the prompt, the light, the chime and getting out.
local G = dofile("tools/lua-tests/game.lua")
local check = G.check
local ROOT = "mods/Vehicles/RVFSeatBelts/42/media/lua/"
local handlers = {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end }
    rawset(t, k, e)
    return e
end })
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end

local inGame = false
local now, sent, sounds, stopped, crafted, queued, slices = 1000000, {}, {}, 0, 0, {}, {}
function getTimestampMs() return now end
-- Forced by the game: it passes messages on to a server only from the first frame of play on (LuaManager.sendClientCommand asks GameClient.ingame).
function sendClientCommand(_, module, command, args)
    if inGame then sent[#sent + 1] = command == "hello" and "hello" or args.on end
end
function getSoundManager() return { playUISound = function(_, n) sounds[#sounds + 1] = n; return #sounds end, stopUISound = function() stopped = stopped + 1 end } end
function getText(k) return k end
function getTexture(k) return k end
function getKeyName() return "B" end
Keyboard = { KEY_B = 48 }
KeybindId = { CRAFTING_UI = "craft" }
MoodleType = { PANIC = "panic" }
PZAPI = nil
HaloTextHelper = { addBadText = function() end }
function getCore() return { isKey = function(_, _, key) return key == 48 end, getScreenWidth = function() return 1000 end, getScreenHeight = function() return 1000 end } end
local function class() return { derive = function(self) return setmetatable({}, { __index = self }) end } end
ISUIElement = class()
function ISUIElement:new() return setmetatable({}, { __index = self }) end
function ISUIElement:initialise() end
function ISUIElement:addToUIManager() self.shown = true end
function ISUIElement:removeFromUIManager() self.shown = false end
ISBaseTimedAction = class()
function ISBaseTimedAction.new(self, character) return setmetatable({ character = character }, { __index = self }) end
function ISBaseTimedAction.perform() end
ISTimedActionQueue = { add = function(a) queued[#queued + 1] = a end }

local seat, running, stopped_, driver = 0, false, true, true
local car = { getSeat = function() return seat end, isEngineRunning = function() return running end, isKeysInIgnition = function() return running end,
    isStopped = function() return stopped_ end, isDriver = function() return driver end,
    getScript = function() return { getName = function() return "CarNormal" end, getPassengerCount = function() return 2 end,
        getPassenger = function(_, i) return { getId = function() return i == 0 and "FrontLeft" or "FrontRight" end } end } end }
local vehicle, panic = nil, 0
local player = { isDead = function() return false end, getVehicle = function() return vehicle end, getPlayerNum = function() return 0 end,
    isBlockMovement = function() return false end, getMoodles = function() return { getMoodleLevel = function() return panic end } end }
function getPlayer() return player end
local exits = 0
ISVehicleMenu = { onExit = function() exits = exits + 1 end, onSwitchSeat = function() end, showRadialMenu = function() slices = { "exit" } end }
function getPlayerRadialMenu() return { isEmpty = function() return #slices == 0 end, addSlice = function(_, text) slices[#slices + 1] = text end } end
ISVehicleDashboard = {}
ISEntityUI = { IsWindowOpen = function() return false end, OpenHandcraftWindow = function() crafted = crafted + 1 end }

function isClient() return true end
function player:getUsername() return "rider" end
local real = require
function require(name)
    if name == "RVFSeatBelts/Belts" then return dofile(ROOT .. "shared/RVFSeatBelts/Belts.lua") end
    return true
end
dofile(ROOT .. "client/RVFSeatBelts_Client.lua")
require = real
local T = RVFSeatBelts.Client
-- Forced by the game: it sends an empty table as no table at all (GameServer.sendServerCommand).
local function serverSays(seatNumber) fire("OnServerCommand", "RVFSeatBelts", "belt", seatNumber and { seat = seatNumber }) end
local function tick(ms) now = now + (ms or 16); fire("OnTick") end
fire("OnGameStart")
inGame = true
tick()
check(#sent == 1 and sent[1] == "hello", "joining asks the server whether the belt is on")
tick()
check(#sent == 1, "not again in every frame")
tick(4000)
check(#sent == 2, "but again when no answer comes")
vehicle, running = car, true
serverSays(0)
check(T.worn(player) and not T.lampOn() and not T.promptWanted(), "back in the seat after joining again, the belt is still on")
tick(4000)
check(#sent == 2, "the answer ends the asking")
vehicle, running, sent = nil, false, {}
serverSays(nil)
tick()

local function tap(ms)
    fire("OnKeyStartPressed", 48)
    now = now + (ms or 100)
    fire("OnKeyPressed", 48)
end

tap(); ISEntityUI.OpenHandcraftWindow(player)
check(crafted == 1 and #sent == 0, "on foot the key opens crafting as always")
vehicle = car
tick()
check(T.prompt and T.prompt.shown, "sitting down shows the buckle prompt")
running = true
tick()
check(sounds[#sounds] == "RVFSeatBeltsChime" and T.lampOn(), "starting the engine without a belt: chime and light")
fire("OnKeyStartPressed", 48); ISEntityUI.OpenHandcraftWindow(player); now = now + 100; fire("OnKeyPressed", 48); ISEntityUI.OpenHandcraftWindow(player)
check(crafted == 1 and T.buckling ~= nil, "a tap in the seat buckles and opens no crafting")
tick(500)
check(#sent == 0, "buckling takes about a second")
tick(700)
check(sent[1] == true and sounds[#sounds] == "RVFSeatBeltsClick", "then it clicks and tells the server")
serverSays(0)
tick()
check(stopped == 1 and not T.lampOn() and not T.promptWanted(), "belted: chime, light and prompt are gone")
tap(500); tick(150)
check(crafted == 2 and #sent == 1, "holding the key opens crafting instead")
ISVehicleMenu.showRadialMenu(player)
check(slices[2] == "UI_RVFSeatBelts_off", "the wheel offers to take the belt off")
ISVehicleMenu.onExit(player)
check(#queued == 1 and queued[1].maxTime == 25 and exits == 1, "getting out takes the belt off first, in one press")
panic = 4
ISVehicleMenu.onExit(player)
check(queued[2].maxTime == 73, "panic makes it slower")
driver, stopped_ = false, false
ISVehicleMenu.onExit(player)
check(#queued == 2, "a passenger who can't get out of a moving car keeps the belt on")
queued[1]:perform()
check(sent[2] == false, "the belt comes off on the server")
serverSays(nil)
check(not T.worn(player), "and the server's answer counts")
serverSays(0)
vehicle = nil
tick(16)
check(#sent == 2, "just after an answer nothing is sent twice")
tick(12000)
check(sent[3] == false, "leaving in any other way also takes it off")
serverSays(0)
vehicle, seat = car, 1
tick(3000)
check(sent[4] == false, "a belt noted for another seat comes off")
G.finish()
