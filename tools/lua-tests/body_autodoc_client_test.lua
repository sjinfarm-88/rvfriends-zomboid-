local ROOT = "mods/Body/RVFBody/42/media/lua/"
local failed = 0
local function check(name, ok, got)
    print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "  got " .. tostring(got)))
    if not ok then failed = failed + 1 end
end
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end
local handlers = {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end }
    rawset(t, k, e)
    return e
end })
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end

local shown, texts, rects = {}, {}, 0
local Base = {}
function Base:derive() local c = setmetatable({}, { __index = self }); c.__index = c; return c end
function Base:new(x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, self) end
function Base:initialise() if self.createChildren then self:createChildren() end end
function Base:addToUIManager() shown[self] = true end
function Base:removeFromUIManager() shown[self] = nil end
function Base:addChild() end
function Base:prerender() end
function Base:drawRect(_, _, w, h, a) assert(w and h and a, "rect"); rects = rects + 1; self.dark = a end
function Base:drawText(t, x, y, r, g, b, a, font) assert(t and x and y and r and g and b and a and font, "text"); table.insert(texts, t) end
ISUIElement, ISPanel, ISButton = Base, Base:derive(), Base:derive()
ISPanel.__index, ISButton.__index = ISPanel, ISButton
UIFont = { Small = 1, Medium = 2 }
function getTextManager() return { getFontHeight = function() return 16 end } end
function getCore() return { getScreenWidth = function() return 2560 end, getScreenHeight = function() return 1440 end } end
function getPlayerScreenLeft() return 0 end
function getPlayerScreenTop() return 0 end
function getPlayerScreenWidth() return 2560 end
function getPlayerScreenHeight() return 1440 end
function getText(k, a) return k .. (a and "(" .. a .. ")" or "") end
function getItemNameFromFullType(t) return t end
local clock, played, sent = 100000, {}, {}
function getTimestampMs() return clock end
function getWorld() return { getFreeEmitter = function() return { playSound = function(_, n) played[n] = (played[n] or 0) + 1 end } end } end
function isClient() return true end
function isServer() return false end
function getModInfoByID() return nil end
function sendClientCommand(_, _, c, a) table.insert(sent, { c, a }) end
SandboxVars = { RVFBody = {} }
local queue = {}
ISTimedActionQueue = { add = function(a) table.insert(queue, a) end, clear = function() queue = {} end }
ISWalkToTimedAction = { new = function(_, _, sq) return { walk = sq } end }
RVFBodyLieOnTable = { new = function(_, _, robot, item, slot, mode) return { robot = robot, item = item, slot = slot, mode = mode } end }
ISInventoryPaneContextMenu = { transferIfNeeded = function() end }
ISContextMenu = {}
local function menu()
    local m = { options = {} }
    function m:addOption(label, target, fn, ...) local o = { label = label, target = target, fn = fn, args = { ... } }; table.insert(self.options, o); return o end
    function m:addSubMenu(o, sub) o.sub = sub end
    return m
end
function ISContextMenu:getNew() return menu() end
function require(name)
    if name:find("^RVFBody/") then dofile(ROOT .. "shared/" .. name .. ".lua") end
end
require "RVFBody/Core"
local B = RVFBody
B.implants = { ["RVFBody.Eye"] = { slot = "eyes", kind = "cyber" }, ["RVFBody.Leaf"] = { slot = "skin", kind = "bio" }, ["RVFBody.Heart"] = { slot = "heart", kind = "cyber" } }
B.heritages, B.slots, B.slotOrder = { human = {} }, { eyes = {}, heart = {} }, { "eyes", "heart" }
local rec = { heritage = "human", slots = { heart = { item = "RVFBody.Heart" } } }
B.Client = { get = function() return rec end, toolTip = function(o, t) o.tip = t end }
function require(name) if name == "RVFBody/Autodoc" and not B.Autodoc then dofile(ROOT .. "shared/RVFBody/Autodoc.lua") end end
local registered
Viewpoint = { ModelPacks = { register = function(id, path) registered = id .. " " .. path; return true end } }
dofile(ROOT .. "client/RVFBody_Autodoc.lua")
local A, C = B.Autodoc, B.Client
local K = C.Autodoc
check("the 3D models go to Viewpoint once", registered == "RVFBody media/rvf_autodoc_3d/package.properties" and K.packed)

local function person(id)
    local p = { id = id, x = 12.5, y = 9.5, vars = {}, calls = {} }
    for _, m in ipairs({ "setCollidable", "setIgnoreMovement", "setIgnoreAimingInput", "setBlockMovement", "setLastX", "setLastY" }) do
        p[m] = function(self, v) self.calls[m] = v end
    end
    function p:setX(v) self.x = v end
    function p:setY(v) self.y = v end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:setTargetAndCurrentDirection(x, y) self.dir = { x, y } end
    function p:setVariable(k, v) self.vars[k] = v end
    function p:clearVariable(k) self.vars[k] = nil end
    function p:getOnlineID() return self.id end
    function p:getPlayerNum() return 0 end
    function p:isDead() return false end
    function p:DistToSquared(x, y) return (self.x - x) ^ 2 + (self.y - y) ^ 2 end
    function p:getCurrentSquare() return nil end
    function p:getInventory() return {
        getFirstTypeRecurse = function() return self.bottle end,
        getFirstEvalRecurse = function(_, f) return self.battery and f(self.battery) and self.battery or nil end,
        getAllEvalRecurse = function(_, f)
            local l = {}
            for _, it in ipairs(self.items) do if f(it) then table.insert(l, it) end end
            return { size = function() return #l end, get = function(_, i) return l[i + 1] end }
        end } end
    return p
end
local me, other = person(4), person(9)
function getPlayer() return me end
function getSpecificPlayer() return me end
function getPlayerByOnlineID(id) return id == 4 and me or id == 9 and other or nil end
local function item(ft, name) return { getFullType = function() return ft end, getName = function() return name end } end

local PHASE = { key = "10,10,0", id = 4, implant = "RVFBody.Eye", mode = "install", x = 10.8, y = 10.5, z = 0, dx = 1, dy = 0, bx = 10.5, by = 9.5 }
local function server(phase, id)
    local a = {}
    for k, v in pairs(PHASE) do a[k] = v end
    a.phase, a.id = phase, id or 4
    fire("OnServerCommand", B.MODULE, "autodoc", a)
end
local function pass(secs)
    for _ = 1, secs * 10 do
        clock = clock + 100
        fire("OnTick")
        for ui in pairs(shown) do if ui.render then ui:render() end if ui.prerender then ui:prerender() end end
    end
end
server(1)
pass(1)
check("you are on the table, facing the foot end, and can't move", me.x == 10.8 and me.y == 10.5 and me.dir[1] == 1 and me.calls.setIgnoreMovement and me.calls.setCollidable == false)
check("lying pose on", me.vars.RVFAutodoc == "lie")
pass(5)
check("asleep: the screen is black with the robot's monitor", K.sleep and K.sleep:darkness() == 0.97 and #texts > 0, K.sleep and K.sleep:darkness())
check("breathing and beeps, no saw yet", played.RVFBodyAutodocBeep and played.RVFBodyAutodocBreath and not played.RVFBodyAutodocSaw)
server(3)
pass(3)
check("saw and motor while cutting", played.RVFBodyAutodocSaw and played.RVFBodyAutodocMotor)
server(6)
pass(3.9)
check("you open your eyes while waking", K.sleep:darkness() < 0.1, K.sleep:darkness())
server(0)
check("you stand beside the table and can move", me.x == 10.5 and me.y == 9.5 and me.calls.setIgnoreMovement == false and me.calls.setCollidable and me.vars.RVFAutodoc == nil)
pass(2)
check("and the black screen is gone", K.sleep == nil and table.isempty(shown) and table.isempty(K.ops))

server(1, 9)
pass(1)
check("someone else on the table lies there too, my screen stays clear", other.vars.RVFAutodoc == "lie" and K.sleep == nil and me.x == 10.5)

local objs = {}
local function thing(name) return { getSprite = function() return { getName = function() return name end } end } end
local squares = {}
local function square(x, y)
    local k = x .. "," .. y
    squares[k] = squares[k] or { objs = {}, getX = function() return x end, getY = function() return y end, getZ = function() return 0 end,
        getObjects = function(s) return { size = function() return #s.objs end, get = function(_, i) return s.objs[i + 1] end } end,
        isWallTo = function() return false end, isWindowTo = function() return false end, isFree = function(s) return #s.objs == 0 end,
        haveElectricity = function() return true end, hasGridPower = function() return false end }
    return squares[k]
end
function getCell() return { getGridSquare = function(_, x, y) return square(x, y) end } end
table.insert(square(10, 10).objs, thing(A.tableSprite("E", true)))
table.insert(square(11, 10).objs, thing(A.tableSprite("E", false)))
local robot = thing(A.robotSprite("S", "park"))
robot.getSquare = function() return square(10, 9) end
table.insert(square(10, 9).objs, robot)
table.insert(square(9, 9).objs, thing(A.sleepSprite("S", false)))
me.items, me.bottle = { item("RVFBody.Eye", "Eye (Medical)"), item("RVFBody.Leaf", "Leaf") }, { getCurrentUsesFloat = function() return 1 end }
local function open() local m = menu(); fire("OnFillWorldObjectContextMenu", 0, m, { robot }, false); return m.options[1] end
local top = open()
check("while it runs: look at the screen or stop it", #top.sub.options == 2)
local watch, stop = top.sub.options[1], top.sub.options[2]
watch.fn(watch.target, unpack(watch.args))
pass(1)
check("a friend sees the monitor", K.window and shown[K.window])
stop.fn(stop.target, unpack(stop.args))
check("and the stop button asks the server", sent[#sent][1] == "autodocStop" and sent[#sent][2].key == "10,10,0")
server(0, 9)
pass(1)
check("the window closes with the operation", K.window == nil and other.vars.RVFAutodoc == nil)
top = open()
check("idle: one machine implant to put in, one to take out, no graft", #top.sub.options == 2 and top.sub.options[1].label:find("Eye") and top.sub.options[2].label:find("Heart"), #top.sub.options)
check("and it says the odds", not top.sub.options[1].notAvailable and top.sub.options[1].tip == "UI_rvfbody_autodoc_about(90)", top.sub.options[1].tip)
local o = top.sub.options[1]
o.fn(o.target, unpack(o.args))
check("choosing it walks you there and lies you down", queue[1].walk == square(10, 11) and queue[2].mode == "install" and queue[2].slot == "eyes" and queue[2].robot == robot)
queue = {}
me.getCurrentSquare = function() return square(10, 11) end
o.fn(o.target, unpack(o.args))
check("standing there already, you lie down without a walk", #queue == 1 and queue[1].mode == "install", #queue)

ISBaseTimedAction = Base:derive()
dofile(ROOT .. "shared/TimedActions/RVFBodyLieOnTable.lua")
local turning, faced = true, nil
local lie = setmetatable({ robot = robot }, { __index = RVFBodyLieOnTable })
lie.character = { faceThisObject = function(_, what) faced = what end, shouldBeTurning = function() return turning end }
check("you turn to the machine first", lie:waitToStart() == true and faced == robot)
clock = clock + 2400
check("and wait for the turn to end", lie:waitToStart() == true)
clock = clock + 200
check("a turn that never ends doesn't hold you up", lie:waitToStart() == false)
lie.turningSince, turning = nil, false
check("facing it already, you start at once", lie:waitToStart() == false)
me.bottle = nil
check("without anaesthetic it is greyed out", open().sub.options[1].notAvailable and open().sub.options[1].tip == "UI_rvfbody_autodoc_noGas")
square(9, 9).objs = {}
check("an incomplete machine says what is missing", open().notAvailable and open().tip == "UI_rvfbody_autodoc_noSleep_robot")

local power = false
ItemTag = { CAR_BATTERY = "battery" }
for _, sq in pairs(squares) do sq.objs = {} end
square(10, 9).haveElectricity = function() return power end
table.insert(square(10, 10).objs, thing(A.tableSprite("E", true, "field")))
table.insert(square(11, 10).objs, thing(A.tableSprite("E", false, "field")))
robot = thing(A.robotSprite("S", "park", "field"))
robot.getSquare = function() return square(10, 9) end
table.insert(square(10, 9).objs, robot)
me.bottle = { getCurrentUsesFloat = function() return 1 end }
top = open()
check("the field unit has its own name and needs no sleep machine", top.label == "UI_rvfbody_autodoc_field" and not top.notAvailable, top.tip)
check("without power it asks for a battery", top.sub.options[1].tip == "UI_rvfbody_autodoc_noPowerField", top.sub.options[1].tip)
me.battery = { hasTag = function(_, t) return t == "battery" end, getCurrentUsesFloat = function() return 0.6 end }
top = open()
check("with one it says so and gives its own odds", top.sub.options[1].tip == "UI_rvfbody_autodoc_about(85) UI_rvfbody_autodoc_onBattery", top.sub.options[1].tip)
power = true
check("with power it leaves the battery alone", open().sub.options[1].tip == "UI_rvfbody_autodoc_about(85)")

print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
