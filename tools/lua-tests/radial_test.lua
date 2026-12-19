local G = dofile("tools/lua-tests/game.lua")
local REAL = os.getenv("RVF_REAL_LUA")

local clock = 1000
function getTimestampMs() return clock end
function getText(key, a) return a and (key .. ":" .. tostring(a)) or key end
function getTexture(path) return { path = path, is = { Texture = true } } end
function getItem(name) return { getNormalTexture = function() return getTexture(name) end } end
function instanceof(o, class) return type(o) == "table" and o.is and o.is[class] == true end
Keyboard = { KEY_CAPITAL = 58, KEY_ESCAPE = 1 }
HaloTextHelper = { addText = function() G.count("halo") end }
DebugContextMenu = { doDebugMenu = function() G.count("debugMenu") end }
Translator = { getMoveableDisplayName = function(n) return n end }
function isoToScreenX() return 400 end
function isoToScreenY() return 300 end
function getPlayerScreenLeft() return 0 end
function getPlayerScreenTop() return 0 end
function getPlayerScreenWidth() return 1920 end
function getPlayerScreenHeight() return 1080 end
function getCore() return { getScreenWidth = function() return 1920 end } end
UIFont = { Small = "small", Medium = "medium" }
local textManager = {
    getFontHeight = function() return 15 end,
    MeasureStringX = function(_, _, text) return #tostring(text) * 7 end,
}
function getTextManager() return textManager end
UIManager = { getSpeedControls = function() return { getCurrentGameSpeed = function() return 1 end } end }
GameKeyboard = { isDoingTextEntry = function() return false end }
local keysDown = {}
function isKeyDown(k) return keysDown[k] == true end
local mouse = { x = 960, y = 540 }
function getMouseX() return mouse.x end
function getMouseY() return mouse.y end
Mouse = { isButtonDown = function() return false end }

local function list(t)
    return { size = function() return #t end, get = function(_, i) return t[i + 1] end }
end

local drag = nil
G.cell.getDrag = function() return drag end
G.cell.setDrag = function(_, d) drag = d end

local square = { x = 10, y = 20, z = 0, objects = {} }
function square:getX() return self.x end
function square:getY() return self.y end
function square:getZ() return self.z end
function square:getObjects() return list(self.objects) end
function square:getDeadBody() return nil end
function square:getChunk() return {} end
G.square = function() return square end

local function object(name, class)
    local o = { name = name, is = { IsoObject = true, [class] = true } }
    function o:getSquare() return square end
    function o:getSprite() return nil end
    function o:HasCurtains() return nil end
    function o:isBarricaded() return false end
    function o:isLocked() return false end
    function o:isLockedByKey() return false end
    return o
end
local door = object("door", "IsoDoor")
local stove = object("stove", "IsoStove")
local floor = object("floor", "IsoObject")
square.objects = { floor, door, stove }

local player = { num = 0, is = { IsoPlayer = true, IsoMovingObject = true } }
function player:getPlayerNum() return 0 end
function player:isDead() return false end
function player:isAsleep() return false end
function player:isAiming() return false end
function player:getVehicle() return nil end
local inHand = nil
function player:getPrimaryHandItem() return inHand end
function player:getCurrentSquare() return square end
function player:getZ() return 0 end
G.players = { player }

local ran = {}
local W = {}
ISWorldObjectContextMenu = W
function W.onOpenCloseDoor(worldobjects, d, p) ran[#ran + 1] = "door:" .. d.name end
function W.onLockDoor(worldobjects, p, d) ran[#ran + 1] = "lock:" .. d.name end
function W.onToggleStove(worldobjects, s, p) ran[#ran + 1] = "stove:" .. s.name end
function W.onWalkTo(worldobjects, sq, p) ran[#ran + 1] = "walk" end
function W.onOpenCloseWindow() end
function W.onBuildWall(worldobjects, p) ran[#ran + 1] = "wall" end
ISContextMenu = { onGetUpAndThen = function() end }

local Context = {}
Context.__index = Context
local function newContext()
    return setmetatable({ options = {}, numOptions = 1, subs = {}, visible = false }, Context)
end
function Context:addOption(name, target, fn, p1, p2, p3)
    local o = { name = name, target = target, onSelect = fn, param1 = p1, param2 = p2, param3 = p3 }
    self.options[self.numOptions] = o
    self.numOptions = self.numOptions + 1
    return o
end
function Context:addSub(name)
    local sub = newContext()
    local o = self:addOption(name)
    o.subOption = #self.subs + 1
    self.subs[o.subOption] = sub
    return sub
end
function Context:getSubMenu(i) return self.subs[i] end
function Context:isEmpty() return self.numOptions <= 1 end
function Context:getIsVisible() return self.visible end
function Context:hideAndChildren() self.visible = false; G.count("hidden") end

local ui = newContext()
function getPlayerContextMenu() return ui end
local built = {}
function W.createMenu(playerNum, worldobjects, x, y)
    built[#built + 1] = worldobjects
    DebugContextMenu.doDebugMenu()
    HaloTextHelper.addText()
    local c = ui
    c.options, c.numOptions, c.subs, c.visible = {}, 1, {}, true
    c:addOption("Walk to", worldobjects, W.onWalkTo, square, player)
    c:addOption("Close Door", worldobjects, W.onOpenCloseDoor, door, player)
    c:addOption("Lock Door", worldobjects, W.onLockDoor, player, door).notAvailable = true
    c:addOption("Turn On Stove", worldobjects, W.onToggleStove, stove, player)
    local build = c:addSub("Build")
    build:addOption("Wooden Wall", worldobjects, W.onBuildWall, player)
    return c
end

ISVehicleMenu = {
    getVehicleDisplayName = function(v) return v.name end,
    getVehicleToInteractWith = function() return nil end,
    showRadialMenuOutside = function(p)
        local menu = getPlayerRadialMenu(0)
        menu:addSlice("Open Trunk", "trunk.png", function(pl, v) ran[#ran + 1] = "trunk:" .. v.name end, p, ISVehicleMenu.getVehicleToInteractWith(p))
        menu:addToUIManager()
    end,
    showRadialMenu = function(p)
        local menu = getPlayerRadialMenu(0)
        menu:clear()
        if menu:isReallyVisible() then return end
        menu:setX(960 - menu:getWidth() / 2)
        menu:addSlice("Switch Seat", nil, function() ran[#ran + 1] = "seat" end)
        menu:addSlice("Start\nEngine", nil, function() ran[#ran + 1] = "start" end)
    end,
}
local vanillaRadial = { name = "vanilla radial" }
function getPlayerRadialMenu() return vanillaRadial end

local function class(name, base)
    local c = base and setmetatable({}, { __index = base }) or {}
    c.Type = name
    c.__index = c
    function c:derive(n)
        local d = setmetatable({}, self)
        d.Type = n
        d.__index = d
        d.derive = c.derive
        return d
    end
    return c
end
ISUIElement = class("ISUIElement")
function ISUIElement.instantiate(self)
    self.javaObject = { DrawPolygon = function() G.count("poly") end }
end
function ISUIElement:initialise() end
function ISUIElement:addToUIManager() self.inUI = true; self.visibleNow = true end
function ISUIElement:removeFromUIManager() self.inUI = false end
function ISUIElement:setVisible(v) self.visibleNow = v end
function ISUIElement:isVisible() return self.visibleNow end
function ISUIElement:setAlwaysOnTop() end
function ISUIElement:getMouseX() return mouse.x - self.x end
function ISUIElement:getMouseY() return mouse.y - self.y end
function ISUIElement:getAbsoluteX() return self.x end
function ISUIElement:getAbsoluteY() return self.y end
function ISUIElement:drawRect() end
function ISUIElement:drawText() G.count("text") end
function ISUIElement:drawTextCentre() end
function ISUIElement:drawTextureScaledAspect() G.count("icon") end
ISPanelJoypad = class("ISPanelJoypad", ISUIElement)
function ISPanelJoypad.new(self, x, y, w, h)
    local o = setmetatable({ x = x, y = y, width = w, height = h }, self)
    return o
end
function ISPanelJoypad:update() end
ISPanelJoypad.derive = ISUIElement.derive
local _require = require
function require(name)
    if name == "ISUI/ISRadialMenu" then
        if not ISRadialMenu then dofile(REAL and (REAL .. "/ISRadialMenu.lua") or "tools/lua-tests/radial_stand_ins.lua") end
        return
    end
    if name:find("^RVFRadial/") then
        local path = "installer/RVFRadial/42/media/lua/client/" .. name .. ".lua"
        package.loaded[name] = package.loaded[name] or (dofile(path) or true)
        return
    end
    if name == "Viewpoint_InteractOrder" and REAL then
        if not ViewpointInteractOrder then dofile(REAL .. "/Viewpoint_InteractOrder.lua") end
        return
    end
end

if REAL then
    dofile(REAL .. "/Viewpoint_InteractOrder.lua")
    dofile(REAL .. "/Viewpoint_InteractIcons.lua")
    dofile(REAL .. "/Viewpoint_Interact.lua")
    dofile(REAL .. "/Viewpoint_Ground.lua")
else
    dofile("tools/lua-tests/radial_stand_ins.lua")
end

require "RVFRadial/Input"
local R = RVFRadial

G.same(R.options.key, 58, "the radial key is Caps Lock unless changed in Mod Options")

local before = {}
ViewpointInteract.actions = before
ViewpointInteract.target = "theirs"
local page = R.Gather.page(player, { viewpoint = true, object = door, square = square })
local names = {}
for _, e in ipairs(page.items) do names[#names + 1] = e.name end
G.same(table.concat(names, " | "), "Close Door | Lock Door | IGUI_RVFRadial_Everything", "a door shows its own actions first, then everything")
G.check(ViewpointInteract.actions == before and ViewpointInteract.target == "theirs", "Viewpoint's own interaction list is left as it was")
G.same(page.items[2].enabled, false, "an action the game greys out stays greyed")
local whole = page.items[3].children
local wholeNames = {}
for _, e in ipairs(whole) do wholeNames[#wholeNames + 1] = e.name .. (e.children and ">" or "") end
G.same(table.concat(wholeNames, " | "), "Walk to | Close Door | Lock Door | Turn On Stove | Build>", "everything here holds the whole right-click menu with its submenus")
G.check(not ui:getIsVisible(), "the game's own right-click menu is hidden again")

R.Gather.run(page.items[1], page, player)
G.same(ran[#ran], "door:door", "running Close Door calls the game's door action with the right door")
G.check(ViewpointInteract.actions == before, "running through Viewpoint puts its list back")
R.Gather.run(page.items[2], page, player)
G.same(#ran, 1, "a greyed out action does nothing")
R.Gather.run(whole[4], page, player)
G.same(ran[#ran], "stove:stove", "an action from Everything here runs too")

G.calls.debugMenu, G.calls.halo = nil, nil
local iso = R.Gather.page(player, { viewpoint = false, object = nil, square = square })
G.same(G.calls.debugMenu, nil, "the debug menu is not built for the radial")
G.same(G.calls.halo, nil, "no halo text pops up while the menu is built")
G.same(#iso.items, 5, "in isometric view the radial is the whole right-click menu")
G.same(#built[#built], 3, "isometric view builds the menu for every object on the square")

local car = { name = "Van", is = { BaseVehicle = true, IsoMovingObject = true } }
function car:getCurrentSquare() return square end
local carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(carPage.items[1] and carPage.items[1].name, "Open Trunk", "a car shows the game's own outside vehicle menu")
R.Gather.run(carPage.items[1], carPage, player)
G.same(ran[#ran], "trunk:Van", "the vehicle slice acts on the car looked at")
G.check(getPlayerRadialMenu() == vanillaRadial, "the game's radial menu is given back")

local glass = { isInventoryItemUninstalled = function() return false end, getWindow = function() return nil end }
local wiperCar = { name = "Truck", getModData = function() return {} end, getScript = function() return "truck" end,
                   getPartById = function() return glass end }
VPWindshield = { WIPERS = { "VPW_WiperD" }, bodyOf = function() return { glass = {} } end }
function getPlayerRadialMenu() return vanillaRadial end
dofile("installer/RVFriendsWiperMenu/42/media/lua/client/RVFriendsWiperMenu.lua")
player.getVehicle = function() return wiperCar end
local seated = R.Gather.page(player, { seated = true })
local seatedNames = {}
for _, e in ipairs(seated.items) do seatedNames[#seatedNames + 1] = e.name end
G.same(table.concat(seatedNames, " | "), "Switch Seat | Start Engine | Wipers: Auto | Wash windshield", "seated, the radial holds the in-car menu with the wiper slices our wiper mod adds")
player.getVehicle = function() return nil end

R.addProvider({ id = "test", collect = function(target, p, add) add({ name = "Body", run = function() ran[#ran + 1] = "body" end }) end })
local withProvider = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(withProvider.items[1].name, "Body", "other RVF mods can add their own slices first")
R.providers = {}

IsoObjectPicker = { Instance = {} }
VFA_VpView, VFA_VpMouse = true, false
ViewpointUI = { Interaction = { Target = { get = function() return { kind = 2, object = door, square = square } end } } }
keysDown[58] = true
clock = 5000
G.fire("OnKeyStartPressed", 58)
local menu = R.current
G.check(menu ~= nil and menu.inUI, "holding the key opens the radial")
G.check(getmetatable(getmetatable(menu)).Type == "ISRadialMenu", "Viewpoint sees it as a radial menu, so it frees the cursor")
G.same(menu.cx, 960, "in first person it opens at the middle of the screen")
mouse.x, mouse.y = 960, 540 - 200
menu:render()
G.same(menu.hot, 1, "flicking up picks the first slice")
mouse.x, mouse.y = 960 + 200, 540
menu:render()
G.same(menu.hot, 2, "flicking right picks the next slice clockwise")
mouse.x, mouse.y = 965, 545
menu:render()
G.same(menu.hot, nil, "the middle picks nothing")
mouse.x, mouse.y = 960, 540 - 200
menu:render()
keysDown[58] = false
clock = 5400
menu:update()
G.same(ran[#ran], "door:door", "letting go of the key runs the slice under the flick")
G.check(R.current == nil, "and closes the radial")

keysDown[58] = true
clock = 6000
G.fire("OnKeyStartPressed", 58)
menu = R.current
keysDown[58] = false
clock = 6100
menu:update()
G.check(R.current == menu and menu.clickMode, "a quick tap keeps it open for clicking")
mouse.x, mouse.y = 960 - 30, 540 - 200
menu:render()
mouse.x, mouse.y = 960 - 120, 540 + 120
menu:render()
G.same(menu.hot, 3, "down-left is Everything here")
menu:onMouseDown()
G.same(#menu.stack, 2, "clicking Everything here opens its ring")
menu:onRightMouseDown()
G.same(#menu.stack, 1, "right click goes back")
menu:onRightMouseDown()
G.check(R.current == nil, "right click at the first ring closes it")

local many = {}
for i = 1, 20 do many[i] = { name = "A" .. i, enabled = true, fn = function() end, args = {}, n = 0 } end
R.show(player, { title = "Lots", items = many, target = { viewpoint = false } }, 960, 540, nil)
menu = R.current
local ring = menu:ring()
G.same(#ring, 12, "a long menu shows 11 slices and a More slice")
G.same(ring[12].more, true, "the last slice is More")
menu:activate(12)
G.same(menu:ring()[1].name, "A12", "More turns to the next slices")
R.close()

local clicks = 0
ISObjectClickHandler = { doRClick = function() clicks = clicks + 1 end, doRDoubleClick = function() end }
G.fire("OnGameStart")
VFA_VpView, VFA_VpMouse = true, false
clock = 8000
G.fire("OnRightMouseDown", 960, 540)
G.fire("OnRightMouseUp", 960, 540)
ISObjectClickHandler.doRClick(door, 960, 540)
G.check(R.current == nil and clicks == 1, "right click is left as it is unless turned on in Mod Options")
clicks = 0
R.options.rightClickCrosshair, R.options.rightClickFreeCursor = true, true
VFA_VpMouse = true
ViewpointUI = nil
clock = 9000
G.fire("OnRightMouseDown", 500, 400)
G.fire("OnObjectRightMouseButtonDown", door, 500, 400)
clock = 9150
G.fire("OnRightMouseUp", 501, 400)
ISObjectClickHandler.doRClick(door, 501, 400)
G.check(R.current ~= nil, "with Viewpoint's free cursor a right click opens the radial")
G.same(clicks, 0, "and the game's own right-click menu stays shut")
G.same(R.current.cx, 501, "at the mouse")
R.close()
VFA_VpMouse = false
clock = 12000
G.fire("OnRightMouseDown", 960, 540)
G.check(R.current ~= nil, "with the crosshair and no gun in hand, right click opens the radial on what you look at")
G.same(R.current.holdKey, 10001, "holding right click and letting go picks the slice under the flick")
R.current:update()
G.check(R.current ~= nil, "it stays open while right click is held")
R.close()
inHand = { is = { HandWeapon = true }, isRanged = function() return true end }
clock = 15000
G.fire("OnRightMouseDown", 960, 540)
G.fire("OnRightMouseUp", 960, 540)
ISObjectClickHandler.doRClick(door, 960, 540)
G.check(R.current == nil, "with a gun in hand right click is left to aiming")
G.same(clicks, 1, "and the game's own handling")
R.options.gunsAim = false
G.fire("OnRightMouseDown", 960, 540)
G.check(R.current ~= nil, "unless the gun option is off")
R.close()
inHand = { is = { HandWeapon = true }, isRanged = function() return false end }
R.options.gunsAim = true
clock = 20000
G.fire("OnRightMouseDown", 960, 540)
G.check(R.current ~= nil, "a melee weapon in hand still gets the radial")
R.close()

G.finish()
