local F = dofile("tools/lua-tests/body_server.lua")
local HEART = "RVFBody.SyntheticHeart"
local failed = 0
local function check(name, ok, got)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "  got: " .. tostring(got)))
end

local Element = { derive = function(self) return setmetatable({}, { __index = self }) end }
ISUIElement, ISPanel = Element, Element
Events.OnReceiveGlobalModData.Add(function() end)

local function copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = copy(v) end
    return out
end

local inGame, serverUp, hellos = false, true, 0
local function toClient(key) if inGame then F.fire("OnReceiveGlobalModData", key, F.store[key] and copy(F.store[key]) or false) end end
ModData.transmit = toClient
ModData.request = toClient
function sendClientCommand(p, _, command, args)
    if not inGame then return end
    if command == "hello" then hellos = hellos + 1 end
    if serverUp then F.cmd(p, command, args) end
end
function sendServerCommand(p, module, command, args) F.fire("OnServerCommand", module, command, args) end

local B, S = F.load()
require "RVFBody_Client"
local C = B.Client

local function seconds(n)
    for _ = 1, n * 10 do
        F.ms = F.ms + 100
        F.fire("OnTick")
    end
end

local function join(name)
    F.online = {}
    local p = F.player(name)
    function getPlayer() return p end
    inGame, hellos = false, 0
    F.fire("OnCreatePlayer", 0, p)
    F.fire("OnGameStart")
    inGame = true
    return p
end

do
    local p = join("newcomer")
    seconds(3)
    check("a first join: the player's game has the record within three seconds", C.get(p) ~= nil and C.get(p).blood ~= nil, C.get(p))
    local before = hellos
    seconds(60)
    check("  and stops asking once the server has answered", hellos == before and hellos <= 2, hellos)
end

do
    F.store["RVFBody_reborn"] = { v = B.VERSION, heritage = "human", dead = true, slots = { heart = { item = HEART, tier = "prototype", cond = 100 } }, organs = {}, genes = {} }
    local p = join("reborn")
    ModData.request("RVFBody_reborn")
    seconds(3)
    check("a new character after a death does not show the dead one's parts", C.get(p) ~= nil and not C.get(p).dead and C.get(p).slots.heart == nil, C.get(p) and C.get(p).dead)
end

do
    serverUp = false
    local p = join("early")
    seconds(20)
    check("while the server is silent it keeps asking, about once a second", C.get(p) == nil and hellos >= 15 and hellos <= 25, hellos)
    serverUp = true
    seconds(3)
    check("  and has the record soon after it answers", C.get(p) ~= nil, C.get(p))
end

do
    local p = join("again")
    seconds(3)
    S.record(p).slots.heart = { item = HEART, tier = "crude", cond = 100 }
    S.markDead(setmetatable({ cls = "IsoPlayer" }, { __index = p }))
    F.fire("OnCreatePlayer", 0, p)
    seconds(3)
    check("a new character in the same session gets a fresh record", C.get(p) and not C.get(p).dead and C.get(p).slots.heart == nil, C.get(p) and C.get(p).dead)
end

do
    F.mode = "single"
    join("alone")
    seconds(5)
    check("alone nothing is asked", hellos == 0, hellos)
end

check("no Lua error", #F.errors == 0, F.errors[1])
print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
