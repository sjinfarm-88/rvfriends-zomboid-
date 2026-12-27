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

local level = 0
local grid, power, rooms, openings, plan = {}, true, {}, {}, { x = 2, y = 2, w = 26, h = 26 }
function syncItemFields() end
ItemTag = { CAR_BATTERY = "battery" }
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local roomObjects = setmetatable({}, { __index = function(t, name)
    local def = { getX = function() return plan.x end, getY = function() return plan.y end,
        getX2 = function() return plan.x + plan.w end, getY2 = function() return plan.y + plan.h end }
    t[name] = { getRoomDef = function() return def end }
    return t[name]
end })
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
    if not grid[key] and (z == level or z == 0) and x >= 0 and y >= 0 and x < 30 and y < 30 then
        local s = { objs = {}, room = "op" }
        function s:getX() return x end
        function s:getY() return y end
        function s:getZ() return z end
        function s:getObjects() return list(self.objs) end
        function s:isFree()
            for _, o in ipairs(self.objs) do if not o.loose then return false end end
            return true
        end
        function s:has(flag) return flag == "BlocksPlacement" and #self.objs > 0 end
        function s:isWallTo(o) return self.room ~= o.room and not s:opensTo(o) and not s:isWindowTo(o) end
        function s:opensTo(o) return openings[key .. ">" .. o:getX() .. "," .. o:getY()] == "out" end
        function s:isWindowTo(o) return openings[key .. ">" .. o:getX() .. "," .. o:getY()] == "window" end
        function s:isBlockedTo(o) return s:isWallTo(o) or s:isWindowTo(o) end
        function s:isDoorTo() return false end
        function s:HasStairs() return false end
        function s:getRoom() return roomObjects[self.room] end
        function s:getBuilding() return { getDef = function() return hospital end } end
        function s:haveElectricity() return power end
        function s:hasGridPower() return false end
        function s:transmitAddObjectToSquare(o) table.insert(self.objs, o) end
        grid[key] = s
    end
    return grid[key]
end
local unloaded
local cell = { getGridSquare = function(_, x, y, z) return not (unloaded and unloaded(x, y)) and square(x, y, z) or nil end }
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

local rec, told, wounds, changed, zombies, logged = nil, {}, {}, 0, false, {}
B.Server = {
    user = function() return "kate" end, log = function(_, text) table.insert(logged, text) end, record = function() return rec end,
    tell = function(_, key) table.insert(told, key) end, 
    zombieNear = function(_, _, counts) return zombies == true or zombies and counts(zombies) end,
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

local TILES = { robot = 52, field = 40, ring = 60 }
for id, count in pairs(TILES) do
    for i = 0, count - 1 do
        local name = A.MACHINES[id].sheet .. i
        local p = A.parse(name)
        local back = p and (p.kind == "table" and A.tableSprite(p.face, p.head, id, p.used)
            or p.kind == "sleep" and A.sleepSprite(p.face, p.on and (p.pose == "on2" and 1 or 0), id)
            or p.kind == "robot" and A.robotSprite(p.face, p.pose, id))
        if back ~= name or p.machine ~= id then check(name .. " reads back", false, back) end
    end
    check(id .. ": " .. count .. " tiles and no more", A.parse(A.MACHINES[id].sheet .. count) == nil)
end
check("other tiles are not ours", A.parse("furniture_01_3") == nil)

local function clearGrid() grid, openings, level, plan = {}, {}, 0, { x = 2, y = 2, w = 26, h = 26 } end
local tableHead
local LEFT, RIGHT = 1, -1
local function setUp(face, id, side)
    clearGrid()
    id, side = id or "robot", side or LEFT
    local f = A.FEET[face]
    tableHead = place(10, 10, A.tableSprite(face, true, id))
    place(10 + f[1], 10 + f[2], A.tableSprite(face, false, id))
    local s = { side * f[2], -side * f[1] }
    local toTable
    for n, v in pairs(A.FEET) do if v[1] == -s[1] and v[2] == -s[2] then toTable = n end end
    local robot = place(10 + s[1], 10 + s[2], A.robotSprite(toTable, "park", id))
    local gas = id ~= "field" and place(10 + s[1] - f[1], 10 + s[2] - f[2], A.sleepSprite(toTable, false, id)) or nil
    return robot, gas, s, f
end
for _, id in ipairs({ "robot", "field", "ring" }) do
    for _, face in ipairs({ "E", "S", "W", "N" }) do
        local robot, gas, s, f = setUp(face, id)
        local set, why = A.find(square(10 + f[1], 10 + f[2], 0))
        check(id .. ", table facing " .. face .. ": found as one machine", not why and set.machine == id and set.robot == robot and set.sleep == gas and set.tableFoot, why)
        check("  you climb on from the free side", set.step == square(10 - s[1], 10 - s[2], 0))
        local x, y, dx, dy = A.lyingAt(set.head, face)
        check("  you lie on the head tile with the feet to the foot end", math.floor(x) == 10 and math.floor(y) == 10 and dx == f[1] and dy == f[2])
        setUp(face, id, RIGHT)
        check("  on the wrong side of the patient it says so", select(2, A.find(square(10, 10, 0))) == "UI_rvfbody_autodoc_otherSide")
    end
end

local function why() local _, w = A.find(square(10, 10, 0)); return w end
do
    local _, cart = setUp("E", "ring")
    cart.name = A.sleepSprite("N", false, "ring")
    check("the picture cart must face the ring's way", why() == "UI_rvfbody_autodoc_noSleep_ring", why())
    cart.name = A.sleepSprite("S", false)
    check("a hospital sleep machine doesn't fit the ring", why() == "UI_rvfbody_autodoc_noSleep_ring", why())
end
local robot, gas = setUp("E")
robot.name = A.robotSprite("E", "park")
check("a robot turned away is refused", why() == "UI_rvfbody_autodoc_turnRobot", why())
robot.sq.objs = {}
check("no robot", why() == "UI_rvfbody_autodoc_noRobot", why())
robot, gas = setUp("E")
gas.sq.objs = {}
check("no sleep machine", why() == "UI_rvfbody_autodoc_noSleep_robot", why())
setUp("E")
robot = A.find(square(10, 10, 0)).robot
robot.sq.room = "next door"
check("a robot behind a wall doesn't count", why() == "UI_rvfbody_autodoc_noRobot", why())
do
    setUp("E")
    place(10, 11, "cupboard")
    place(9, 10, "cupboard")
    square(12, 10, 0).room = "next door"
    check("with only the far side of a wall free there is no room to climb on", why() == "UI_rvfbody_autodoc_noRoom", why())
    openings["11,10,0>12,10"], openings["12,10,0>11,10"] = "out", "out"
    check("  through an opening there is", A.find(square(10, 10, 0)).step == square(12, 10, 0))
end
local function machineAt(x, y, face, id)
    local f = A.FEET[face]
    local s = { f[2], -f[1] }
    local toTable = A.facing(-s[1], -s[2])
    local set = { head = square(x, y, 0), squares = { square(x, y, 0), square(x + f[1], y + f[2], 0), square(x + s[1], y + s[2], 0) } }
    place(x, y, A.tableSprite(face, true, id))
    place(x + f[1], y + f[2], A.tableSprite(face, false, id))
    place(x + s[1], y + s[2], A.robotSprite(toTable, "park", id))
    if A.MACHINES[id].sleepPoses then
        place(x + s[1] - f[1], y + s[2] - f[2], A.sleepSprite(toTable, false, id))
        table.insert(set.squares, square(x + s[1] - f[1], y + s[2] - f[2], 0))
    end
    return set
end
for _, id in ipairs({ "robot", "field", "ring" }) do
    for face in pairs(A.FEET) do
        clearGrid()
        local both = { machineAt(10, 10, face, id) }
        local f = A.FEET[face]
        both[2] = machineAt(10 + 2 * f[2], 10 - 2 * f[1], face, id)
        local wrong
        for i, m in ipairs(both) do
            for _, sq in ipairs(m.squares) do
                local set = A.find(sq)
                if set.head ~= m.head then wrong = "machine " .. i .. " from " .. A.key(sq) .. " gives " .. A.key(set.head) end
            end
        end
        check("two " .. id .. " machines side by side facing " .. face .. " are told apart from every piece", not wrong, wrong)
    end
end
clearGrid()
check("nothing there", why() == "UI_rvfbody_autodoc_noTable", why())

local bottle, eye, inventory, battery
local function player()
    bottle = { uses = 1, getCurrentUsesFloat = function(s) return s.uses end, UseAndSync = function(s) s.uses = s.uses - 0.25 end }
    eye = { getFullType = function() return "RVFBody.Eye" end }
    inventory = { [bottle] = true, [eye] = true }
    local p = { x = 10.5, y = 9.5 }
    function p:getInventory() return {
        getFirstTypeRecurse = function(_, t) return t == A.GAS_TYPE and inventory[bottle] and bottle or nil end,
        getFirstEvalRecurse = function(_, f) return battery and f(battery) and battery or nil end,
        containsRecursive = function(_, it) return inventory[it] == true end } end
    function p:isDead() return self.dead == true end
    function p:getVehicle() return nil end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:getOnlineID() return 7 end
    function p:getPlayerNum() return 0 end
    function p:getCurrentSquare() return square(10, 10, 0) end
    function p:DistTo(o) return math.abs(self.x - o.x) + math.abs(self.y - o.y) end
    return p
end
local function begin(id)
    robot, gas = setUp("E", id)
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
check("and the log says why", logged[#logged] == "autodoc refuses: UI_rvfbody_autodoc_busy", logged[#logged])
p.y = 14
check("from too far away you are told to come closer", not D.start(p, square(10, 10, 0), eye, nil, "install") and told[#told] == "UI_rvfbody_autodoc_tooFar", told[#told])
p.y = 9.5
run(9)
check("the arms move while scanning", A.parse(robot.name).pose:find("work") or A.parse(robot.name).pose == "ready")
run(total - 9 + 2)
check("done after " .. total .. " s: implant in, one clean cut", rec.slots.eyes and changed == 1 and wounds[1] == "eyes cut" and #wounds == 1 and told[#told] == "installed", tostring(wounds[1]))
check("the robot parks and the sleep machine goes off", A.parse(robot.name).pose == "park" and not A.parse(gas.name).on and table.isempty(D.running))
check("the last word to the players is the end", seen[#seen].phase == 0 and #seen == #A.PHASES + 1, #seen)
check("it was loud", noises >= 6, noises)

for _, id in ipairs({ "robot", "field", "ring" }) do
    begin(id)
    check(id .. ": the cloth lies over the patient", A.parse(tableHead.name).used and A.parse(robot.name).machine == id)
    local poses, breaths = {}, {}
    for _ = 1, total + 2 do
        run(1)
        poses[A.parse(robot.name).pose] = true
        if gas then breaths[A.parse(gas.name).pose] = true end
    end
    check("  done, everything back to rest", rec.slots.eyes and not A.parse(tableHead.name).used and A.parse(robot.name).pose == "park" and (not gas or not A.parse(gas.name).on))
    check("  the arms worked", poses.work1 and poses.work2 and poses.work3 and poses.work4)
    if gas then check("  the bellows moved", breaths.on1 and breaths.on2) end
    if id == "ring" then check("  the ring swung for its scan", poses.scan1 and poses.scan2) end
end
begin("field")
roll = 87
run(total + 2)
check("the field unit fails at 87, the hospital robot doesn't", wounds[1] == "eyes deep", wounds[1])
begin()
roll = 87
run(total + 2)
check("  (robot)", wounds[1] == "eyes cut", wounds[1])

local function onBattery(charge, id)
    robot, gas = setUp("E", id)
    rec, told, wounds, changed, zombies, power, roll = { heritage = "human", slots = {} }, {}, {}, 0, false, false, 0
    battery = { uses = charge, getCurrentUsesFloat = function(s) return s.uses end, setUsedDelta = function(s, v) s.uses = v end, hasTag = function(_, t) return t == "battery" end }
    return D.start(player(), square(10, 10, 0), eye, nil, "install")
end
check("without power the field unit runs on a car battery", onBattery(0.8, "field") and math.abs(battery.uses - 0.3) < 1e-6)
run(total + 2)
check("  to the end, on that one charge", rec.slots.eyes and math.abs(battery.uses - 0.3) < 1e-6 and wounds[1] == "eyes cut", battery.uses)
check("a flat battery is refused", not onBattery(0.4, "field") and told[1] == "UI_rvfbody_autodoc_noPowerField" and battery.uses == 0.4, told[1])
check("the ring needs real power", not onBattery(1, "ring") and told[1] == "UI_rvfbody_autodoc_noPower" and battery.uses == 1, told[1])
begin("field")
battery.uses = 1
run(20)
power = false
run(1)
check("if the power fails the battery takes over", #wounds == 0 and battery.uses == 0.5 and not table.isempty(D.running))
run(total)
battery = nil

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
do
    local outside = square(10, 11, 0)
    outside.room = "outside"
    robot, gas = setUp("E")
    square(10, 11, 0).room, square(9, 11, 0).room, square(11, 11, 0).room = "outside", "outside", "outside"
    local step = square(12, 10, 0)
    rec, told, wounds, power, roll = { heritage = "human", slots = {} }, {}, {}, true, 0
    zombies = square(10, 11, 0)
    check("a zombie behind the wall doesn't matter", D.start(player(), square(10, 10, 0), eye, nil, "install") and step, told[1])
    run(total + 2)
    check("  to the end", rec.slots.eyes ~= nil and wounds[1] == "eyes cut", told[1])
    for name, spot in pairs({ beside = { 9, 10 }, ["round the corner"] = { 9, 9 } }) do
        setUp("E")
        rec, told, wounds = { heritage = "human", slots = {} }, {}, {}
        zombies = square(spot[1], spot[2], 0)
        check("a zombie " .. name .. " is noticed before gas or power is used", not D.start(player(), square(10, 10, 0), eye, nil, "install")
            and bottle.uses == 1 and told[1] == "UI_rvfbody_autodoc_zombie" and table.isempty(D.running), told[1])
    end
end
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
    robot, gas = setUp("E")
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
left.name = A.tableSprite("N", true, "ring", true)
onLoad[left.name](left)
check("and the cloth is off the table", left.name == A.tableSprite("N", true, "ring"))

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
for face, b in pairs(BEDS) do
    clearGrid()
    store, rooms, roll = {}, { { getName = function() return "hospitalroom" end } }, 10
    local f = A.FEET[face]
    local head = place(10, 10, "location_community_medical_01_" .. b[1])
    place(10 + f[1], 10 + f[2], "location_community_medical_01_" .. b[2])
    place(10 + f[2], 10 - f[1], "bedside cabinet")
    onNew[head.name](head)
    fire("EveryOneMinute")
    local set, no = A.find(square(10 + f[1], 10 + f[2], 0))
    check("a cabinet beside the pillow of a bed facing " .. face .. ": the table turns round", set and not no and A.FEET[set.face][1] == -f[1] and A.FEET[set.face][2] == -f[2], no)
end
do
    local function bedInHospital()
        clearGrid()
        store, rooms, roll = {}, { { getName = function() return "hospitalroom" end } }, 10
        local bed = place(10, 10, "location_community_medical_01_22")
        place(11, 10, "location_community_medical_01_23")
        onNew[bed.name](bed)
    end
    local function stands() return A.pieceOn(square(10, 10, 0), "table") ~= nil end
    bedInHospital()
    unloaded = function(x) return x >= 20 end
    fire("EveryOneMinute")
    unloaded = function() return true end
    for _ = 1, 60 do fire("EveryOneMinute") end
    unloaded = nil
    check("a bed seen while driving past has no machine yet", not stands())
    fire("EveryOneMinute")
    check("  it stands there when you come back", stands())
    bedInHospital()
    local saved = store
    handlers.EveryOneMinute = {}
    dofile(ROOT .. "lua/server/RVFBody_AutodocPlaces.lua")
    store = saved
    fire("EveryOneMinute")
    check("a game closed within the first minute still gets its machine", stands())
    check("  and the list of beds is empty again", table.isempty(store.RVFBodyAutodocs.beds))

    clearGrid()
    plan = { x = 10, y = 10, w = 3, h = 9 }
    store, roll = {}, 10
    for y = 9, 19 do
        for x = 9, 13 do square(x, y, 0).room = (x > 9 and x < 13 and y > 9 and y < 19) and "op" or "outside" end
    end
    openings["11,18,0>11,19"], openings["11,19,0>11,18"] = "out", "out"
    local bed = place(11, 12, "location_community_medical_01_17")
    place(11, 13, "location_community_medical_01_16")
    place(10, 11, "medicine cabinet")
    place(11, 10, "shelf")
    local function walkable()
        local seen, list = { ["11,18"] = true }, { { 11, 18 } }
        while #list > 0 do
            local s = table.remove(list)
            for _, f in pairs(A.FEET) do
                local x, y = s[1] + f[1], s[2] + f[2]
                if square(x, y, 0).room == "op" and square(x, y, 0):isFree() and not seen[x .. "," .. y] then
                    seen[x .. "," .. y] = true
                    table.insert(list, { x, y })
                end
            end
        end
        return seen
    end
    onNew[bed.name](bed)
    fire("EveryOneMinute")
    local after = walkable()
    check("a narrow room gets its machine and the shelf at its far end stays in reach", A.pieceOn(square(11, 12, 0), "table") and (after["10,10"] or after["12,10"] or after["11,11"]))
    clearGrid()
end
clearGrid()
store, rooms, roll = {}, { { getName = function() return "medical" end } }, 30
local head = place(10, 10, "location_community_medical_01_22")
place(11, 10, "location_community_medical_01_23")
onNew[head.name](head)
fire("EveryOneMinute")
check("a small clinic has a third of the chance", A.pieceOn(square(10, 10, 0)) == nil)

local BED = "location_community_medical_01_"
local SIDES = { N = { 0, -1 }, S = { 0, 1 }, W = { -1, 0 }, E = { 1, 0 } }
local LOOSE, FREE = "o", "."
local MAP = {
    { name = "camp tent, beds to the west", want = "field", names = { "medical" }, tent = true, beds = { { 5, 0, 21 }, { 5, 3, 21 } }, out = { { 1, 0, "N" } }, windows = { { 3, 0, "N" } },
        rows = { "#...##", "#....o", "#....o", "#o..##" } },
    { name = "camp tent, beds to the south", want = "field", names = { "medical" }, tent = true, beds = { { 2, 0, 17 }, { 4, 0, 17 } }, out = { { 4, 3, "S" } }, windows = { { 2, 3, "S" } },
        rows = { "#.#o#o", "#.#.#.", "#.....", "#o...." } },
    { name = "secret laboratory", want = "ring", names = { "laboratory", "medical", "armystorage" }, z = -16, beds = { { 6, 0, 21 }, { 6, 3, 21 }, { 6, 6, 21 } }, out = { { 0, 1, "W" }, { 3, 6, "S" } }, windows = {},
        rows = { "o.#.o##", "......o", "......o", "....o##", ".......", ".#....o", "o#..o##" } },
}
local function build(m)
    clearGrid()
    level, plan = m.z or 0, { x = 10, y = 10, w = #m.rows[1], h = #m.rows }
    store, rooms = {}, {}
    for _, n in ipairs(m.names) do table.insert(rooms, { getName = function() return n end }) end
    for y = -2, plan.h + 1 do
        for x = -2, plan.w + 1 do square(10 + x, 10 + y, level).room = "outside" end
    end
    for y, row in ipairs(m.rows) do
        for x = 1, #row do
            local sq, c = square(9 + x, 9 + y, level), row:sub(x, x)
            sq.room = "op"
            if c ~= FREE then table.insert(sq.objs, IsoObject.new(cell, sq, "thing")); sq.objs[1].loose = c == LOOSE end
        end
    end
    if m.tent then
        local wall = IsoObject.new(cell, square(10, 10, level), "location_military_tent_01_66")
        wall.loose = true
        table.insert(square(10, 10, level).objs, wall)
    end
    for kind, list in pairs({ out = m.out, window = m.windows }) do
        for _, o in ipairs(list) do
            local x, y, d = 10 + o[1], 10 + o[2], SIDES[o[3]]
            openings[x .. "," .. y .. "," .. level .. ">" .. (x + d[1]) .. "," .. (y + d[2])] = kind
            openings[(x + d[1]) .. "," .. (y + d[2]) .. "," .. level .. ">" .. x .. "," .. y] = kind
        end
    end
    for _, b in ipairs(m.beds) do
        local bed = square(10 + b[1], 10 + b[2], level).objs[1]
        bed.name = BED .. b[3]
        onNew[bed.name](bed)
    end
end
local function sketch(m)
    for y = 0, #m.rows - 1 do
        local line = "        "
        for x = 0, #m.rows[1] - 1 do
            local _, piece = A.pieceOn(square(10 + x, 10 + y, level))
            line = line .. (piece and (piece.kind == "table" and (piece.head and "H" or "F") or piece.kind == "robot" and "R" or "C") or m.rows[y + 1]:sub(x + 1, x + 1))
        end
        print(line)
    end
end
local function standing(m)
    local sets, beds = {}, 0
    for y = 0, #m.rows - 1 do
        for x = 0, #m.rows[1] - 1 do
            local sq = square(10 + x, 10 + y, level)
            local o, piece = A.pieceOn(sq, "table")
            if o and piece.head then table.insert(sets, { A.find(sq) }) end
            if sq.objs[1] and sq.objs[1].name:find("^" .. BED) then beds = beds + 1 end
        end
    end
    return sets, beds
end
for _, m in ipairs(MAP) do
    build(m)
    roll = 10
    fire("EveryOneMinute")
    local sets, beds = standing(m)
    local set, no = unpack(sets[1] or {})
    check(m.name .. ": one complete " .. m.want, #sets == 1 and set and not no and set.machine == m.want, no or #sets)
    check("  and every bed stays", beds == #m.beds, beds)
    sketch(m)
    build(m)
    roll = 80
    fire("EveryOneMinute")
    check("  a roll of 80 leaves " .. (m.want == "ring" and "it there" or "the tent as it was"), #standing(m) == (m.want == "ring" and 1 or 0), #standing(m))
end
SandboxVars.RVFBody.AutodocLabChance = 0
build(MAP[3])
roll = 0
fire("EveryOneMinute")
check("chance 0 keeps it out of the laboratory", #standing(MAP[3]) == 0)
SandboxVars.RVFBody.AutodocLabChance = nil
MAP[3].names, MAP[3].z = { "laboratory", "hospitalroom" }, 1
build(MAP[3])
fire("EveryOneMinute")
check("a hospital with a laboratory can have the ring", #standing(MAP[3]) == 1 and standing(MAP[3])[1][1].machine == "ring")
clearGrid()

local function read(path) local f = assert(io.open(ROOT .. path, "rb"), path); local s = f:read("*a"); f:close(); return s end
local props, pack, tiles = read("rvf_autodoc_3d/package.properties"), read("texturepacks/RVFAutodoc.pack"), read("RVFAutodoc.tiles")
local names = read("lua/shared/Translate/EN/Moveables.json")
check("the pack and the tile file are ours", pack:sub(1, 4) == "PZPK" and tiles:sub(1, 4) == "tdef")
for id, count in pairs(TILES) do
    local sheet, bound, missing, pictures = A.MACHINES[id].sheet, 0, nil, 0
    for i = 0, count - 1 do
        local model = props:match("bind%." .. sheet .. i .. "=([%w_]+),")
        if model then
            bound = bound + 1
            local obj = read("rvf_autodoc_3d/" .. props:match("model%." .. model .. "=([%w_%.]+)"))
            local art = read("rvf_autodoc_3d/" .. obj:match("mtllib ([%w_%.]+)")):match("map_Kd ([%w_%.]+)")
            if #read("rvf_autodoc_3d/" .. art) == 0 then missing = art end
        end
    end
    for _ in pack:gmatch(sheet .. "%d+") do pictures = pictures + 1 end
    check(id .. ": all " .. count .. " tiles have a 3D model with a picture", bound == count and not missing, bound)
    check("  and a flat picture", pictures == count, pictures)
    check("  and stand in the tile file", tiles:find(sheet:sub(1, -2) .. "\n", 1, true))
end
for _, n in ipairs({ "Table", "Sleep Machine", "Robot", "Field Table", "Field Unit", "Scan Table", "Scanner Ring", "Picture Cart" }) do
    check("furniture name for " .. n, tiles:find("CustomName\n" .. n .. "\n", 1, true) and names:find('"Autodoc_' .. n:gsub(" ", "_") .. '"', 1, true))
end

local ui, wanted = read("lua/shared/Translate/EN/UI.json"), {}
for _, path in ipairs({ "lua/shared/RVFBody/Autodoc.lua", "lua/client/RVFBody_Autodoc.lua", "lua/server/RVFBody_Autodoc.lua" }) do
    for k in read(path):gmatch('"(UI_rvfbody_autodoc[%w_]*)"') do wanted[k] = true end
end
for _, k in ipairs({ "stopped", "moved", "powerCut", "attacked", "friendStopped", "implantGone" }) do wanted["UI_rvfbody_autodoc_" .. k .. "_open"] = true end
for _, ph in ipairs(A.PHASES) do wanted["UI_rvfbody_autodoc_phase_" .. ph.id] = true end
for id, m in pairs(A.MACHINES) do
    wanted["UI_rvfbody_autodoc_" .. id] = true
    check("sandbox line for the odds of the " .. id, read("sandbox-options.txt"):find("option RVFBody." .. m.oddsOption .. " ", 1, true))
end
for k in pairs(wanted) do
    if k:sub(-1) ~= "_" and not ui:find('"' .. k .. '"', 1, true) then check("text " .. k, false) end
end
local anim = read("AnimSets/player/idle/RVFAutodoc/RVFOnOperatingTable.xml"):match("<m_AnimName>(.-)</m_AnimName>")
check("the lying pose exists", read("anims_X/" .. anim .. ".x"):find("AnimationSet " .. anim .. " {", 1, true))

print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
