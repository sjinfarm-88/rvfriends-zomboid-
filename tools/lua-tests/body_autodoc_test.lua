local ROOT = "mods/Body/RVFBody/42/media/"
local failed = 0
local function check(name, ok, got)
    print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "  got " .. tostring(got)))
    if not ok then failed = failed + 1 end
end
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end

local handlers, onNew, onLoad = {}, {}, {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end }
    rawset(t, k, e)
    return e
end })
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end
MapObjects = {
    OnNewWithSprite = function(list, f) for _, s in ipairs(list) do onNew[s] = f end end,
    OnLoadWithSprite = function(list, f) for _, s in ipairs(list) do onLoad[s] = f end end,
}
function isClient() return false end
function isServer() return false end
function getModInfoByID() return nil end
function getText(k) return k end
function getItemNameFromFullType(t) return t end
SandboxVars = { RVFBody = {} }
local clock, roll, noises = 1000, 0, 0
function getTimestampMs() return clock end
function ZombRand() return roll end
function addSound() noises = noises + 1 end
local store = {}
ModData = { getOrCreate = function(k) store[k] = store[k] or {}; return store[k] end }

local grid, power, rooms = {}, true, {}
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local hospital = { getX = function() return 1 end, getY = function() return 1 end, getRooms = function() return list(rooms) end }
local function sprite(name) return { getName = function() return name end } end
IsoObject = { new = function(_, sq, name)
    local o = { sq = sq, name = name }
    function o:getSprite() return sprite(self.name) end
    function o:setSpriteFromName(n) self.name = n end
    function o:getSquare() return self.sq end
    function o:getObjectIndex() for i, x in ipairs(self.sq.objs) do if x == self then return i - 1 end end return -1 end
    return o
end }
local function square(x, y, z)
    local key = x .. "," .. y .. "," .. z
    if not grid[key] and z == 0 and x >= 0 and y >= 0 and x < 30 and y < 30 then
        local s = { objs = {}, room = "op" }
        function s:getX() return x end
        function s:getY() return y end
        function s:getZ() return z end
        function s:getObjects() return list(self.objs) end
        function s:isFree() return #self.objs == 0 end
        function s:isWallTo(o) return self.room ~= o.room end
        function s:isWindowTo() return false end
        function s:isDoorTo() return false end
        function s:HasStairs() return false end
        function s:getRoom() return self.room end
        function s:getBuilding() return { getDef = function() return hospital end } end
        function s:haveElectricity() return power end
        function s:hasGridPower() return false end
        function s:transmitAddObjectToSquare(o) table.insert(self.objs, o) end
        grid[key] = s
    end
    return grid[key]
end
local cell = { getGridSquare = function(_, x, y, z) return square(x, y, z) end }
function getCell() return cell end
local function place(x, y, name)
    local o = IsoObject.new(cell, square(x, y, 0), name)
    table.insert(square(x, y, 0).objs, o)
    return o
end

local loaded = {}
function require(name)
    if name == "RVFBody_Server" or loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFBody/") then dofile(ROOT .. "lua/shared/" .. name .. ".lua") end
end
require "RVFBody/Core"
local B = RVFBody
B.implants = { ["RVFBody.Eye"] = { slot = "eyes", kind = "cyber" }, ["RVFBody.Leaf"] = { slot = "skin", kind = "bio" } }
B.heritages = { human = {}, woodelf = { noImplants = true } }
B.slots = { eyes = { part = "Head" } }
require "RVFBody/Autodoc"
local A = B.Autodoc

local rec, told, wounds, changed, zombies = nil, {}, {}, 0, false
B.Server = {
    user = function() return "kate" end, log = function() end, record = function() return rec end,
    tell = function(_, key) table.insert(told, key) end, zombieNear = function() return zombies end,
    wound = function(_, slot, bad) table.insert(wounds, slot .. (bad and " deep" or " cut")) end,
    changeImplant = function(_, _, _, implant, slot, mode, _, ok)
        changed = changed + 1
        rec.slots[slot] = mode == "install" and ok and { item = implant } or nil
        return ok and "installed" or "failed", ok
    end,
}
local S = B.Server
local seen = {}
B.Client = { onAutodoc = function(a) table.insert(seen, a) end }
dofile(ROOT .. "lua/server/RVFBody_Autodoc.lua")
dofile(ROOT .. "lua/server/RVFBody_AutodocPlaces.lua")
local D = S.Autodoc

for i = 0, 39 do
    local p = A.parse(A.SHEET .. i)
    local back = p.kind == "table" and A.tableSprite(p.face, p.head) or p.kind == "sleep" and A.sleepSprite(p.face, p.on) or p.kind == "robot" and A.robotSprite(p.face, p.pose)
    if back ~= A.SHEET .. i then check("tile " .. i .. " reads back", false, back) end
end
check("other tiles are not ours", A.parse("rvf_autodoc_01_40") == nil and A.parse("furniture_01_3") == nil)

local function clearGrid() grid = {} end
local function setUp(face, side)
    clearGrid()
    local f = A.FEET[face]
    place(10, 10, A.tableSprite(face, true))
    place(10 + f[1], 10 + f[2], A.tableSprite(face, false))
    local s = side == 1 and { -f[2], f[1] } or { f[2], -f[1] }
    local toTable
    for n, v in pairs(A.FEET) do if v[1] == -s[1] and v[2] == -s[2] then toTable = n end end
    local robot = place(10 + s[1], 10 + s[2], A.robotSprite(toTable, "park"))
    local gas = place(10 + s[1] - f[1], 10 + s[2] - f[2], A.sleepSprite("S", false))
    return robot, gas, s, f
end
for _, face in ipairs({ "E", "S", "W", "N" }) do
    for side = 1, 2 do
        local robot, gas, s, f = setUp(face, side)
        local set, why = A.find(square(10 + f[1], 10 + f[2], 0))
        check("table facing " .. face .. ", side " .. side .. ": found as one machine", not why and set.robot == robot and set.sleep == gas, why)
        check("  you climb on from the free side", set.step == square(10 - s[1], 10 - s[2], 0))
        local x, y, dx, dy = A.lyingAt(set.head, face)
        check("  you lie on the head tile with the feet to the foot end", math.floor(x) == 10 and math.floor(y) == 10 and dx == f[1] and dy == f[2])
    end
end

local function why() local _, w = A.find(square(10, 10, 0)); return w end
local robot, gas = setUp("E", 1)
robot.name = A.robotSprite("E", "park")
check("a robot turned away is refused", why() == "UI_rvfbody_autodoc_turnRobot", why())
robot.sq.objs = {}
check("no robot", why() == "UI_rvfbody_autodoc_noRobot", why())
robot, gas = setUp("E", 1)
gas.sq.objs = {}
check("no sleep machine", why() == "UI_rvfbody_autodoc_noSleep", why())
setUp("E", 1)
robot = A.find(square(10, 10, 0)).robot
robot.sq.room = "next door"
check("a robot behind a wall doesn't count", why() == "UI_rvfbody_autodoc_noRobot", why())
clearGrid()
check("nothing there", why() == "UI_rvfbody_autodoc_noTable", why())

local bottle, eye, inventory
local function player()
    bottle = { uses = 1, getCurrentUsesFloat = function(s) return s.uses end, UseAndSync = function(s) s.uses = s.uses - 0.25 end }
    eye = { getFullType = function() return "RVFBody.Eye" end }
    inventory = { [bottle] = true, [eye] = true }
    local p = { x = 10.5, y = 9.5 }
    function p:getInventory() return {
        getFirstTypeRecurse = function(_, t) return t == A.GAS_TYPE and inventory[bottle] and bottle or nil end,
        containsRecursive = function(_, it) return inventory[it] == true end } end
    function p:isDead() return self.dead == true end
    function p:getVehicle() return nil end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:getOnlineID() return 7 end
    function p:getCurrentSquare() return square(10, 10, 0) end
    function p:DistTo(o) return math.abs(self.x - o.x) + math.abs(self.y - o.y) end
    return p
end
local function begin()
    robot, gas = setUp("E", 1)
    rec, told, wounds, changed, zombies, power, roll, seen, noises = { heritage = "human", slots = {} }, {}, {}, 0, false, true, 0, {}, 0
    local p = player()
    return p, D.start(p, square(10, 10, 0), eye, nil, "install")
end
local function run(secs)
    for _ = 1, secs * 4 do clock = clock + 250; fire("OnTick") end
end
local total = 0
for _, ph in ipairs(A.PHASES) do total = total + ph.secs end

local p, started = begin()
check("the operation starts, uses a quarter bottle and wakes the machines", started and bottle.uses == 0.75 and A.parse(robot.name).pose == "ready" and A.parse(gas.name).on)
check("a second operation on the same table is refused", not D.start(p, square(10, 10, 0), eye, nil, "install") and told[1] == "UI_rvfbody_autodoc_busy", told[1])
run(9)
check("the arms move while scanning", A.parse(robot.name).pose:find("work") or A.parse(robot.name).pose == "ready")
run(total - 9 + 2)
check("done after " .. total .. " s: implant in, one clean cut", rec.slots.eyes and changed == 1 and wounds[1] == "eyes cut" and #wounds == 1 and told[#told] == "installed", tostring(wounds[1]))
check("the robot parks and the sleep machine goes off", A.parse(robot.name).pose == "park" and not A.parse(gas.name).on and table.isempty(D.running))
check("the last word to the players is the end", seen[#seen].phase == 0 and #seen == #A.PHASES + 1, #seen)
check("it was loud", noises >= 6, noises)

begin()
roll = 95
run(total + 2)
check("a bad operation leaves a deep wound", wounds[1] == "eyes deep" and told[#told] == "failed")

begin()
run(3)
power = false
run(1)
check("a power cut before the cut does no harm", #wounds == 0 and told[1] == "UI_rvfbody_autodoc_powerCut" and A.parse(robot.name).pose == "park", told[1])
begin()
run(20)
power = false
run(1)
check("a power cut during the cut leaves you open", wounds[1] == "eyes deep" and told[1] == "UI_rvfbody_autodoc_powerCut_open" and changed == 0, told[1])
begin()
run(20)
zombies = true
run(1)
check("a zombie beside you ends it", wounds[1] == "eyes deep" and told[1] == "UI_rvfbody_autodoc_attacked_open", told[1])
begin()
run(39)
power = false
run(1)
check("a power cut while closing keeps the implant", rec.slots.eyes ~= nil and wounds[1] == "eyes deep" and told[2] == "installed", told[2])
p = begin()
run(3)
inventory[eye] = nil
run(total)
check("an implant that is gone stops it", changed == 0 and told[1] == "UI_rvfbody_autodoc_implantGone_open", told[1])

p = begin()
local key
for k in pairs(D.running) do key = k end
check("you can't stop your own operation", not D.stopBy(p, key))
local friend = player()
friend.x = 25
check("nor can a friend far away", not D.stopBy(friend, key))
friend.x = 11
check("a friend beside the table can", D.stopBy(friend, key) and #wounds == 0 and told[1] == "UI_rvfbody_autodoc_friendStopped", told[1])

begin()
run(3)
clock = clock + 3600000
fire("OnTick")
check("a paused game doesn't finish the operation", not table.isempty(D.running))
run(total)

local function refusal(change)
    robot, gas = setUp("E", 1)
    rec, told, power = { heritage = "human", slots = {} }, {}, true
    local q = player()
    local implant = change(q) or eye
    D.start(q, square(10, 10, 0), implant, nil, "install")
    return table.isempty(D.running) and told[1]
end
check("no power", refusal(function() power = false end) == "UI_rvfbody_autodoc_noPower")
check("no anaesthetic", refusal(function() inventory[bottle] = nil end) == "UI_rvfbody_autodoc_noGas")
check("no living grafts", refusal(function() return { getFullType = function() return "RVFBody.Leaf" end } end) == "UI_rvfbody_autodoc_noGrafts")
check("no elves", refusal(function() rec.heritage = "woodelf" end) == "UI_rvfbody_noImplants")

local left = IsoObject.new(cell, square(3, 3, 0), A.robotSprite("W", "work2"))
onLoad[left.name](left)
check("a robot left at work by a closed game parks itself", left.name == A.robotSprite("W", "park"))

local BEDS = { S = { 17, 16 }, N = { 18, 19 }, W = { 21, 20 }, E = { 22, 23 } }
for face, b in pairs(BEDS) do
    clearGrid()
    store, rooms, roll = {}, { { getName = function() return "hospitalroom" end } }, 10
    local f = A.FEET[face]
    local head = place(10, 10, "location_community_medical_01_" .. b[1])
    place(10 + f[1], 10 + f[2], "location_community_medical_01_" .. b[2])
    onNew[head.name](head)
    fire("EveryOneMinute")
    local set, no = A.find(square(10, 10, 0))
    check("hospital bed facing " .. face .. " becomes a complete machine", set and not no and set.face == face, no)
    place(20, 20, "location_community_medical_01_22")
    place(21, 20, "location_community_medical_01_23")
    onNew["location_community_medical_01_22"](square(20, 20, 0).objs[1])
    fire("EveryOneMinute")
    check("  and only one per building", A.pieceOn(square(20, 20, 0)) == nil)
end
clearGrid()
store, rooms, roll = {}, { { getName = function() return "medical" end } }, 30
local head = place(10, 10, "location_community_medical_01_22")
place(11, 10, "location_community_medical_01_23")
onNew[head.name](head)
fire("EveryOneMinute")
check("a small clinic has a third of the chance", A.pieceOn(square(10, 10, 0)) == nil)

local function read(path) local f = assert(io.open(ROOT .. path, "rb"), path); local s = f:read("*a"); f:close(); return s end
local props, bound, missing = read("rvf_autodoc_3d/package.properties"), 0, nil
for i = 0, 39 do
    local model = props:match("bind%.rvf_autodoc_01_" .. i .. "=([%w_]+),")
    if model then
        bound = bound + 1
        local obj = read("rvf_autodoc_3d/" .. props:match("model%." .. model .. "=([%w_%.]+)"))
        local art = read("rvf_autodoc_3d/" .. obj:match("mtllib ([%w_%.]+)")):match("map_Kd ([%w_%.]+)")
        if #read("rvf_autodoc_3d/" .. art) == 0 then missing = art end
    end
end
check("all 40 tiles have a 3D model with a picture", bound == 40 and not missing, bound)
local pack = read("texturepacks/RVFAutodoc.pack")
local pictures = 0
for _ in pack:gmatch("rvf_autodoc_01_%d+") do pictures = pictures + 1 end
check("and a flat picture", pack:sub(1, 4) == "PZPK" and pictures == 40, pictures)
local tiles = read("RVFAutodoc.tiles")
check("the tile file is ours", tiles:sub(1, 4) == "tdef" and tiles:find("rvf_autodoc_01\n", 1, true))
local names = read("lua/shared/Translate/EN/Moveables.json")
for _, n in ipairs({ "Table", "Sleep Machine", "Robot" }) do
    check("furniture name for " .. n, tiles:find("CustomName\n" .. n .. "\n", 1, true) and names:find('"Autodoc_' .. n:gsub(" ", "_") .. '"', 1, true))
end

local ui, wanted = read("lua/shared/Translate/EN/UI.json"), {}
for _, path in ipairs({ "lua/shared/RVFBody/Autodoc.lua", "lua/client/RVFBody_Autodoc.lua", "lua/server/RVFBody_Autodoc.lua" }) do
    for k in read(path):gmatch('"(UI_rvfbody_autodoc[%w_]*)"') do wanted[k] = true end
end
for _, k in ipairs({ "stopped", "moved", "powerCut", "attacked", "friendStopped", "implantGone" }) do wanted["UI_rvfbody_autodoc_" .. k .. "_open"] = true end
for _, ph in ipairs(A.PHASES) do wanted["UI_rvfbody_autodoc_phase_" .. ph.id] = true end
for k in pairs(wanted) do
    if k:sub(-1) ~= "_" and not ui:find('"' .. k .. '"', 1, true) then check("text " .. k, false) end
end
local anim = read("AnimSets/player/idle/RVFAutodoc/RVFOnOperatingTable.xml"):match("<m_AnimName>(.-)</m_AnimName>")
check("the lying pose exists", read("anims_X/" .. anim .. ".x"):find("AnimationSet " .. anim .. " {", 1, true))

print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
