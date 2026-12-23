local G = dofile("tools/lua-tests/game.lua")
local REAL = os.getenv("RVF_REAL_LUA")

local clock = 1000
function getTimestampMs() return clock end
function getText(key, a) return a and (key .. ":" .. tostring(a)) or key end
function getTexture(path) return { path = path, is = { Texture = true } } end
function getItem(name) return { getNormalTexture = function() return getTexture(name) end } end
function instanceof(o, class) return type(o) == "table" and o.is and o.is[class] == true end
Keyboard = { KEY_CAPITAL = 58, KEY_ESCAPE = 1, KEY_1 = 2, KEY_0 = 11 }
local files = {}
local store = {}
function getModStorage() return store end
function store.writer(_, name)
    local parts = {}
    return { write = function(_, t) parts[#parts + 1] = t end, close = function() files[name] = table.concat(parts) end }
end
function store.reader(_, name)
    local text = files[name]
    if not text then return nil end
    local at = 1
    return {
        readLine = function()
            if at > #text then return nil end
            local stop = text:find("\n", at, true) or (#text + 1)
            local line = text:sub(at, stop - 1)
            at = stop + 1
            return line
        end,
        close = function() end,
    }
end
local shiftDown = false
function isShiftKeyDown() return shiftDown end
function isCtrlKeyDown() return false end
local hotbar = {}
function getPlayerHotbar() return hotbar end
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
function getKeyName(k) return "key" .. k end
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
player.px, player.py = 10, 20
function player:getX() return self.px end
function player:getY() return self.py end
local sprinting = false
function player:isSprinting() return sprinting end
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
        menu.sounds.undisplay = "UIVehicleMenuClose"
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
function ISUIElement:setWantKeyEvents(want) self.wantKeys = want end
function ISUIElement:getMouseX() return mouse.x - self.x end
function ISUIElement:getMouseY() return mouse.y - self.y end
function ISUIElement:getAbsoluteX() return self.x end
function ISUIElement:getAbsoluteY() return self.y end
function ISUIElement:drawRect() end
local written, painted = {}, {}
function ISUIElement:drawText(text) G.count("text"); written[#written + 1] = text end
function ISUIElement:drawTextCentre(text) written[#written + 1] = text end
function ISUIElement:drawTextureScaledAspect(tex, x, y, w, h, a, r, g, b)
    G.count("icon")
    painted[#painted + 1] = { tex = tex, r = r, g = g, b = b }
end
ISInventoryItem = { renderItemIcon = function(_, item) painted[#painted + 1] = { item = item } end }
ISPanelJoypad = class("ISPanelJoypad", ISUIElement)
function ISPanelJoypad.new(self, x, y, w, h)
    local o = setmetatable({ x = x, y = y, width = w, height = h }, self)
    return o
end
function ISPanelJoypad:update() end
ISPanelJoypad.derive = ISUIElement.derive
function ISUIElement:addChild(child) self.children = self.children or {}; table.insert(self.children, child) end
function ISUIElement:getX() return self.x end
function ISUIElement:setX(x) self.x = x end
function ISUIElement:setY(y) self.y = y end
function ISUIElement:getY() return self.y end
function ISUIElement:getWidth() return self.width end
function ISUIElement:getHeight() return self.height end
ISTextEntryBox = ISPanelJoypad:derive("ISTextEntryBox")
function ISTextEntryBox:new(title, x, y, w, h)
    local o = ISPanelJoypad.new(self, x, y, w, h)
    o.text, o.focused = title, false
    return o
end
function ISTextEntryBox:instantiate() end
function ISTextEntryBox:setClearButton() end
function ISTextEntryBox:getInternalText() return self.text end
function ISTextEntryBox:setText(t) self.text = t end
function ISTextEntryBox:focus() self.focused = true end
function ISTextEntryBox:unfocus() self.focused = false end
function ISTextEntryBox:isFocused() return self.focused end
function ISTextEntryBox:type(t) self.text = t; self:onTextChange() end
local _require = require
function require(name)
    if name == "ISUI/ISTextEntryBox" then return end
    if name == "ISUI/ISRadialMenu" then
        if not ISRadialMenu then dofile(REAL and (REAL .. "/ISRadialMenu.lua") or "tools/lua-tests/radial_stand_ins.lua") end
        return
    end
    if name:find("^RVFRadial/") then
        local path = "mods/Interface/RVFRadial/42/media/lua/client/" .. name .. ".lua"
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

local function namesOf(entries)
    local names = {}
    for _, e in ipairs(entries or {}) do names[#names + 1] = e.name end
    return table.concat(names, " | ")
end
local function named(entries, name)
    for _, e in ipairs(entries or {}) do if e.name == name then return e end end
end

local filledFor, mouseCar = {}, nil
function ISVehicleMenu.FillMenuOutsideVehicle(num, context, vehicle)
    filledFor[#filledFor + 1] = vehicle.name
    context:addOption("Refuel " .. vehicle.name, player, function() end)
end
local vanillaFill, plainMenu = ISVehicleMenu.FillMenuOutsideVehicle, W.createMenu
local coachNear = false
function W.createMenu(...)
    local c = plainMenu(...)
    if mouseCar then ISVehicleMenu.FillMenuOutsideVehicle(0, c, mouseCar) end
    if coachNear then
        local own = c:addSub("Tour coach")
        own:addOption("Step aboard", player, function() ran[#ran + 1] = "aboard" end)
        own:addOption("Open the door", player, function(p, v) ran[#ran + 1] = "open:" .. v.name end, { name = "Tour coach" })
        own:addSub("Remodel"):addOption("Galley: Oak", player, function() end)
    end
    return c
end

carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(namesOf(carPage.items), "Open Trunk | IGUI_RVFRadial_Everything", "a vehicle also lists everything the right-click menu has")
G.check(named(carPage.items[2].children, "Refuel Van"), "the game's own vehicle options are in it when the mouse is not over the vehicle")
mouseCar = { name = "Other car" }
carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(filledFor[#filledFor], "Van", "the options are for the vehicle looked at, not the one under the mouse")
G.same(#filledFor, 2, "the vehicle options are added once per menu")
G.check(ISVehicleMenu.FillMenuOutsideVehicle == vanillaFill, "the game's vehicle menu function is given back")
mouseCar = nil

coachNear = true
local coach = { name = "Tour coach", is = { BaseVehicle = true, IsoMovingObject = true } }
function coach:getSquare() return square end
local coachPage = R.Gather.page(player, { viewpoint = false, object = coach })
G.same(namesOf(coachPage.items), "Step aboard | Open the door | Remodel | Open Trunk | IGUI_RVFRadial_Everything", "what a mod lists under the vehicle's own name comes first on the radial")
R.Gather.run(named(coachPage.items, "Open the door"), coachPage, player)
G.same(ran[#ran], "open:Tour coach", "the coach's door opens from the radial")
G.same(#R.Learn.search(coachPage, "open the door"), 1, "search finds the coach's door once")
G.same(#R.Learn.search(coachPage, "open trunk"), 1, "search finds the vehicle radial's own slices")
G.same(#R.Learn.search(coachPage, "galley"), 1, "search looks inside the coach's groups")
carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(carPage.items[1].name, "Open Trunk", "another vehicle near the coach keeps its own actions first")

ISInventoryBuildMenu = { onTakeThing = function() end }
local harvestVehicle = ViewpointInteract.harvestVehicle
local function aimedAt(title, names, first)
    function ViewpointInteract.harvestVehicle()
        local actions = {}
        for i, name in ipairs(names) do
            actions[i] = { name = name, fn = function() ran[#ran + 1] = "aimed:" .. name end, args = {}, n = 0, enabled = true, first = i == first }
        end
        ViewpointInteract.actions = actions
        return { title = title }
    end
    return R.Gather.page(player, { viewpoint = true, object = coach, square = square })
end
local doorPage = aimedAt("Entry door", { "Open the door [EC_Locked]", "Knock", "Knock" }, 1)
G.same(namesOf(doorPage.items), "Open the door [EC_Locked] | Knock | Knock | Step aboard | Remodel | IGUI_RVFRadial_Everything", "aiming at one thing of a vehicle, its own actions come first and none shows twice")
G.same(doorPage.title, "Entry door", "the page is named after that thing")
G.same(#R.Learn.search(doorPage, "open the door"), 1, "search lists an action both offer once")
local everythingHere = named(doorPage.items, "IGUI_RVFRadial_Everything").children
G.check(named(named(everythingHere, "Tour coach").children, "Open the door"), "Everything here stays the whole menu")
local bodyPage = aimedAt("Tour coach", { "Get in", "Mechanics", "Step aboard" }, 1)
G.same(namesOf(bodyPage.items), "Get in | Step aboard | Open the door | Remodel | Mechanics | IGUI_RVFRadial_Everything", "aiming at the vehicle itself, its usual action leads, then the mod's own, then the rest")
G.same(#R.Learn.search(bodyPage, "step aboard"), 1, "search lists that one once too")
local drawerPage = aimedAt("Drawers", {})
G.same(namesOf(drawerPage.items), "Step aboard | Open the door | Remodel | Open Trunk | IGUI_RVFRadial_Everything", "a thing with nothing to do keeps the vehicle's page")
ViewpointInteract.harvestVehicle = harvestVehicle

local harvest = ViewpointInteract.harvest
local function housePage(title, actions)
    function ViewpointInteract.harvest()
        for _, a in ipairs(actions) do a.fn, a.args, a.n, a.enabled = function() end, {}, 0, true end
        ViewpointInteract.actions = actions
        return { title = title }
    end
    return R.Gather.page(player, { viewpoint = true, object = stove, square = square })
end
local houseDoor = housePage("Check Status", { { name = "Door: Open Door", group = "Door", first = true }, { name = "Check Door", group = "Check Status" } })
G.same(houseDoor.title, "Door", "a door is titled by the game's own submenu, not by another mod's that comes first")
G.same(houseDoor.items[1].name .. " | " .. houseDoor.items[2].name, "Open Door | Check Door", "and its name is not repeated in front of its actions")
G.same(housePage("Fence", { { name = "Check", group = "Fence" } }).title, "Fence", "without an action of the game's, Viewpoint's title stays")
ViewpointInteract.harvest = harvest

function TRVEngine_rideVehicle() return coach end
local floorPage = R.Gather.page(player, { viewpoint = true, square = square, ground = true })
G.same(floorPage.items[1].name, "Step aboard", "standing in the coach, looking at the floor offers the coach's actions first")
G.same(floorPage.title, "Tour coach", "that page is named after the coach")
G.same(floorPage.items[#floorPage.items].name, "IGUI_RVFRadial_Everything", "and still ends with everything else")
G.check(not floorPage.raw, "the coach's actions can be flicked to")
local ovenPage = R.Gather.page(player, { viewpoint = true, object = stove, square = square })
G.same(ovenPage.items[1].name, "Turn On Stove", "in the coach, a thing looked at keeps its own actions first")
G.check(named(ovenPage.items, "Open the door"), "with the coach's actions after them")
local rawPage = R.Gather.page(player, { viewpoint = false, square = square })
G.same(namesOf(rawPage.items), "Step aboard | Open the door | Remodel | IGUI_RVFRadial_Everything", "the plain right-click menu folds away behind the coach's actions")
TRVEngine_rideVehicle = nil

function W.createMenu() return nil end
carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(namesOf(carPage.items), "Open Trunk", "with no menu from the game the vehicle radial still shows")
G.same(#R.Learn.search(carPage, "trunk"), 1, "and can still be searched")
W.createMenu, coachNear = plainMenu, false

local glass = { isInventoryItemUninstalled = function() return false end, getWindow = function() return nil end }
local wiperCar = { name = "Truck", getModData = function() return {} end, getScript = function() return "truck" end,
                   getPartById = function() return glass end }
VPWindshield = { WIPERS = { "VPW_WiperD" }, bodyOf = function() return { glass = {} } end }
function getPlayerRadialMenu() return vanillaRadial end
dofile("mods/Vehicles/RVFWiperMenu/42/media/lua/client/RVFWiperMenu.lua")
player.getVehicle = function() return wiperCar end
local seated = R.Gather.page(player, { seated = true })
local seatedNames = {}
for _, e in ipairs(seated.items) do seatedNames[#seatedNames + 1] = e.name end
G.same(table.concat(seatedNames, " | "), "Switch Seat | Start Engine | Wipers: Auto | Wash windshield", "seated, the radial holds the in-car menu with the wiper slices our wiper mod adds")
local showSeated = ISVehicleMenu.showRadialMenu
ISVehicleMenu.showRadialMenu = function(p)
    showSeated(p)
    local menu = getPlayerRadialMenu(0)
    G.same(menu.tankData, nil, "data a mod keeps on the menu is nil until the mod sets it")
    menu:setSliceText(1, "Change Seat")
    for _, slice in ipairs(menu.slices) do
        if slice.text == "Start\nEngine" then slice.command[1] = function(who) ran[#ran + 1] = "start:" .. tostring(who) end end
    end
    menu:addSlice("Empty Tank", nil, function(who, amount, part) ran[#ran + 1] = who .. ":" .. tostring(amount) .. ":" .. part end, "me", nil, "tank")
end
seated = R.Gather.page(player, { seated = true })
G.same(namesOf(seated.items), "Change Seat | Start Engine | Wipers: Auto | Wash windshield | Empty Tank", "seated, slices other mods add and rename after the game's menu are there")
R.Gather.run(named(seated.items, "Empty Tank"), seated, player)
G.same(ran[#ran], "me:nil:tank", "a mod's slice runs with all its arguments, empty ones too")
ISVehicleMenu.showRadialMenu = showSeated
player.getVehicle = function() return nil end

R.addProvider({ id = "test", collect = function(target, p, add) add({ name = "Body", run = function() ran[#ran + 1] = "body" end }) end })
local withProvider = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(withProvider.items[1].name, "Body", "other RVF mods can add their own slices first")
G.same(#R.Learn.search(withProvider, "body"), 1, "search finds the slices other RVF mods add")
R.addProvider({ id = "test", collect = function(target, p, add)
    add({ name = "First", run = function() end })
    add({ name = "Second", run = function() end })
end })
local ordered = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(ordered.items[1].name .. " | " .. ordered.items[2].name, "First | Second", "slices from other RVF mods keep the order they were added in")
R.providers = {}

IsoObjectPicker = { Instance = {} }
VFA_VpView, VFA_VpMouse = true, false
ViewpointUI = { Interaction = { Target = { get = function() return { kind = 2, object = door, square = square } end } } }
local function frames(radial, ms, x, y, frame)
    mouse.x, mouse.y = x, y
    for _ = 1, math.floor(ms / (frame or 20)) do
        clock = clock + (frame or 20)
        G.fire("OnTick")
        if R.current ~= radial then return end
        radial:render()
    end
end
keysDown[58] = true
clock = 5000
G.fire("OnKeyStartPressed", 58)
local menu = R.current
mouse.x, mouse.y = 960, 540
frames(menu, 60, 960, 540)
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
frames(menu, 340, 960, 540 - 200)
keysDown[58] = false
clock = 5400
G.fire("OnTick")
G.same(ran[#ran], "door:door", "letting go of the key runs the slice under the flick")
G.check(R.current == nil, "and closes the radial")

local function pressFor(ms, frame, x, y, thenX, thenY)
    clock = clock + 1000
    keysDown[58] = true
    mouse.x, mouse.y = x, y
    G.fire("OnKeyStartPressed", 58)
    local radial = R.current
    frames(radial, 60, x, y, 20)
    frames(radial, ms - 60, thenX or x, thenY or y, frame)
    keysDown[58] = false
    clock = clock + frame
    G.fire("OnTick")
    local open = R.current == radial
    R.close()
    return open
end
local ranOnes = #ran
G.check(pressFor(400, 20, 960, 540), "a long press without pointing at anything leaves the radial open for a click")
G.check(pressFor(400, 20, 960, 540, 975, 550), "so does a long press while the mouse trembles in the centre")
G.check(pressFor(400, 20, 960, 540 - 200) and #ran == ranOnes, "a pointer that already rested on a slice when the ring opened runs nothing")
G.check(pressFor(360, 150, 960, 540, 960, 540 - 200) and #ran == ranOnes, "two slow frames do not turn a quick tap into a hold")
G.check(not pressFor(400, 20, 960, 540, 960, 540 - 200) and #ran == ranOnes + 1, "a hold with a flick still runs the slice")
G.check(not pressFor(400, 20, 960, 540 - 200, 960 - 30, 540 - 190) and #ran == ranOnes + 2, "and so does pointing from where the pointer rested")
do
    clock = clock + 1000
    keysDown[58] = true
    mouse.x, mouse.y = 960, 540
    G.fire("OnKeyStartPressed", 58)
    local radial = R.current
    frames(radial, 60, 960, 540)
    frames(radial, 200, 960, 540 - 200)
    frames(radial, 100, 960, 540)
    keysDown[58] = false
    G.fire("OnTick")
    G.check(R.current == nil and #ran == ranOnes + 2, "flicking out and back to the centre cancels")
end

keysDown[58] = true
clock = 16000
G.fire("OnKeyStartPressed", 58)
menu = R.current
keysDown[58] = false
clock = 16100
G.fire("OnTick")
G.check(R.current == menu and menu.clickMode, "a quick tap keeps it open for clicking")
mouse.x, mouse.y = 960 - 30, 540 - 200
menu:render()
mouse.x, mouse.y = 960, 540 + 120
menu:render()
G.same(menu.hot, 3, "straight down is Everything here, the third slice")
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
G.same(#ring, 8, "a long menu shows 7 slices and a More slice, eight in all")
G.same(ring[8].more, true, "the last slice is More")
mouse.x, mouse.y = 960, 540 - 200
menu:render()
G.same(menu.hot, 1, "the first slice is straight up")
mouse.x, mouse.y = 960 + 200, 540
menu:render()
G.same(menu.hot, 2, "the second is straight right")
mouse.x, mouse.y = 960, 540 + 200
menu:render()
G.same(menu.hot, 3, "the third is straight down")
mouse.x, mouse.y = 960 - 200, 540
menu:render()
G.same(menu.hot, 4, "the fourth is straight left")
mouse.x, mouse.y = 960 + 140, 540 - 140
menu:render()
G.same(menu.hot, 5, "the fifth sits between up and right")
mouse.x, mouse.y = 960 - 140, 540 - 140
menu:render()
G.same(menu.hot, 8, "More sits up-left")
menu:activate(8)
G.same(menu:ring()[1].name, "A8", "More turns to the next slices")
hotbar.radialWasVisible = false
G.fire("OnKeyPressed", Keyboard.KEY_1 + 8)
G.same(menu:ring()[1].name, "A15", "the 9 key turns the ring too")
G.same(hotbar.radialWasVisible, true, "and the hotbar ignores that number key")
menu:update()
G.same(hotbar.radialWasVisible, true, "while the radial is open the hotbar keys stay off")
G.fire("OnKeyPressed", Keyboard.KEY_1 + 1)
G.check(R.current == nil, "number 2 picks the second slice and closes the radial")
R.close()

local learnPage = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(learnPage.kind, learnPage.title, "what is learned is kept per kind of thing, by its name")
local kind = learnPage.kind
local wallFlat = nil
for _, e in ipairs(learnPage.flat) do if e.name == "Wooden Wall" then wallFlat = e end end
G.same(wallFlat and wallFlat.path, "Build", "every action in the whole menu is listed with where it sits")
for i = 1, 3 do R.Learn.used(kind, "Turn On Stove") end
local learned = R.Gather.page(player, { viewpoint = true, object = door, square = square })
local learnedNames = {}
for _, e in ipairs(learned.items) do learnedNames[#learnedNames + 1] = e.name end
G.same(table.concat(learnedNames, " | "), "Close Door | Lock Door | Turn On Stove | IGUI_RVFRadial_Everything",
    "an action picked three times from Everything here fills a free slot, and nothing already there moves")
R.Learn.loaded, R.Learn.counts, R.Learn.marks = false, {}, {}
G.same(R.Learn.count(kind, "Turn On Stove"), 3, "what was learned is saved to a file and read back")

R.show(player, learned, 960, 540, nil)
menu = R.current
mouse.x, mouse.y = 960 + 200, 540
menu:render()
shiftDown = true
menu:onMouseDown()
shiftDown = false
G.same(R.current, menu, "shift+click pins instead of acting")
G.same(menu:ring()[1].name, "Lock Door", "a pinned action goes first")
G.same(menu.toastText, "IGUI_RVFRadial_Pinned", "and the radial says so")
mouse.x, mouse.y = 960 + 200, 540
menu:render()
shiftDown = true
menu:onRightMouseDown()
shiftDown = false
local afterHide = {}
for _, e in ipairs(menu:ring()) do afterHide[#afterHide + 1] = e.name end
G.same(table.concat(afterHide, " | "), "Lock Door | Turn On Stove | IGUI_RVFRadial_Everything | IGUI_RVFRadial_Hidden:1",
    "shift+right click hides an action and a Hidden slice keeps it")
menu:activate(4)
G.same(menu:ring()[1].name, "Close Door", "the Hidden slice lists it")
mouse.x, mouse.y = 960, 540 - 200
menu:render()
shiftDown = true
menu:onRightMouseDown()
shiftDown = false
G.same(menu.toastText, "IGUI_RVFRadial_Shown", "shift+right click there shows it again")
G.same(#menu.stack, 1, "and goes back to the first ring")

menu.searchBox:type("wall")
G.same(#menu.stack, 2, "typing in the search box opens a ring of matches")
G.same(menu:ring()[1] and menu:ring()[1].name, "Wooden Wall", "found in a submenu of Everything here")
menu.searchBox:onCommandEntered()
G.same(ran[#ran], "wall", "Enter runs the first match")
G.check(R.current == nil, "and closes the radial")
R.Learn.loaded, R.Learn.counts, R.Learn.marks = false, {}, {}
files = {}
G.check(R.Gather.iconFor({ fn = W.onLockDoor, args = {}, n = 0 }) ~= nil or not REAL, "an action with no icon gets Viewpoint's icon for it")

R.show(player, R.Gather.page(player, { viewpoint = true, object = door, square = square }), 960, 540, nil)
menu = R.current
menu.searchBox:type("zzz")
G.same(#menu:ring(), 0, "a search with no match shows an empty ring")
menu.searchBox:type("")
G.same(#menu.stack, 1, "clearing the search goes back")
player.px = 13
menu:update()
G.check(R.current == nil, "walking away closes the radial")
player.px = 10
R.show(player, R.Gather.page(player, { viewpoint = true, object = door, square = square }), 960, 540, nil)
sprinting = true
R.current:update()
G.check(R.current == nil, "so does sprinting")
sprinting = false

local window = { getSquare = function() return square end }
IsoObjectPicker = { Instance = {
    PickDoor = function(_, x, y, flag) assert(flag ~= nil, "PickDoor takes a third argument"); return nil end,
    PickWindow = function(_, x, y, extra) assert(extra == nil, "expected 2 arguments, got 3"); return window end,
} }
G.same(R.Input.mouseTarget(player, nil, 500, 400).object, window, "the cursor pick finds a window: every picker gets the arguments it takes")
IsoObjectPicker = { Instance = {} }

local wrapped, steered = 0, {}
local addBefore = ISRadialMenu.addToUIManager
ISRadialMenu.addToUIManager = function(self, ...) wrapped = wrapped + 1; return addBefore(self, ...) end
ViewpointUI = {
    Interaction = { Target = { get = function() return { kind = 2, object = door, square = square } end } },
    Native = { setRadial = function(...) steered[#steered + 1] = { ... } end },
    Settings = { get = function(key) return key == "radialMouse" end },
    Bridge = { ready = function() return true end, call = function(_, fallback) return fallback end },
    Controller = { isActive = function() return true end },
    Hub = { isOpen = function() return false end },
}
local steerMenu = R.show(player, R.Gather.page(player, { viewpoint = true, object = door, square = square }))
steerMenu:update()
G.same(wrapped, 0, "Viewpoint Interface's radial wrapper never sees our menu (it would call a Java slice test we don't have)")
local last = steered[#steered]
G.check(last and last[1] == true and last[2] == steerMenu.cx and last[3] == steerMenu.cy, "we steer Interface's mouse pointer round our own ring centre")
G.check(last[5] > steerMenu.outer and last[5] < 960, "and only as far out as our labels and search box reach")
R.close()
G.check(steered[#steered][1] == false, "closing hands the mouse back")
ISRadialMenu.addToUIManager = addBefore
ViewpointUI = nil


local clicks = 0
ISObjectClickHandler = { doRClick = function() clicks = clicks + 1 end, doRDoubleClick = function() end }
G.fire("OnGameStart")
clock = 7000
ViewpointUI = { Interaction = { Target = { get = function() return { kind = 2, object = door, square = square } end } } }
G.fire("OnKeyStartPressed", 58)
R.close()
clock = 7300
ISObjectClickHandler.doRClick(door, 960, 540)
G.same(clicks, 1, "a radial opened by its key leaves the next right click to the game")
clicks = 0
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


local qcMenu = R.show(player, R.Gather.page(player, { viewpoint = true, object = door, square = square }), 960, 540, 58)
keysDown[58] = true
G.check(qcMenu.wantKeys and qcMenu:isKeyConsumed(Keyboard.KEY_ESCAPE), "the radial claims Esc, so the pause menu does not open behind it")
G.check(not qcMenu:isKeyConsumed(17), "walking keys still reach the game")
qcMenu:onKeyPress(58)
G.same(R.current, qcMenu, "the key press that opened it does not close it")
keysDown[58] = false
G.fire("OnTick")
qcMenu:onKeyRelease(Keyboard.KEY_ESCAPE)
G.check(R.current == nil, "Esc closes it on release")
G.fire("OnKeyStartPressed", 58)
G.check(R.current == nil, "and the same key event does not open it again straight away")

local oldGround, oldPick = ViewpointGround, ISSearchManager
ViewpointGround = { harvest = function() return { why = "nothing on the square" } end }
local searching = false
ISSearchManager = { getManager = function() return { isSearchMode = false, toggleSearchMode = function() searching = not searching end } end }
ISSitOnGround = { new = function(_, p) return { sit = p } end }
local queued = {}
ISTimedActionQueue = { add = function(a) queued[#queued + 1] = a end }
player.isSitOnGround = function() return false end
local walked = nil
luautils = luautils or {}
luautils.walk = function(p, sq) walked = sq end
local far = setmetatable({}, { __index = square })
ui:hideAndChildren()
local ground = R.Gather.page(player, { viewpoint = true, square = far, ground = true })
local groundNames = {}
for _, e in ipairs(ground.items) do groundNames[#groundNames + 1] = e.name end
G.same(ground.title, "IGUI_RVFRadial_Ground", "bare ground is titled Ground, not Gardening")
G.same(table.concat(groundNames, " | "), "ContextMenu_Walk_to | ContextMenu_SitGround | IGUI_RVFRadial_SearchOn | IGUI_RVFRadial_Everything",
    "it holds a few real actions and the rest under Everything here")
for _, e in ipairs(ground.items) do G.check(e.icon, e.name .. " has a picture") end
R.Gather.run(ground.items[1], ground, player)
G.same(walked, far, "Walk to walks there")
R.Gather.run(ground.items[2], ground, player)
G.check(queued[1] and queued[1].sit == player, "Sit on ground queues the game's own sit action")
R.Gather.run(ground.items[3], ground, player)
G.check(searching, "Search for items turns on the game's search mode")
ViewpointGround, ISSearchManager = oldGround, oldPick

local rawPage = { title = "Raw", items = {}, kind = "Raw", raw = true }
for i = 1, 3 do rawPage.items[i] = { name = "R" .. i, enabled = true, run = function() ran[#ran + 1] = "raw" end } end
local ranBefore = #ran
clock = clock + 1000
keysDown[58] = true
local rawMenu = R.show(player, rawPage, 960, 540, 58)
frames(rawMenu, 60, 960, 540)
frames(rawMenu, 400, 960, 540 - 200)
keysDown[58] = false
G.fire("OnTick")
G.check(R.current == rawMenu and #ran == ranBefore, "letting go over a raw game menu picks nothing; it stays open for a click")
R.close()

R.Learn.used("Forget", "Thing")
R.Learn.toggle("Forget", "Thing", "pin")
R.Learn.reset()
R.Learn.loaded, R.Learn.counts, R.Learn.marks = false, {}, {}
G.check(R.Learn.count("Forget", "Thing") == 0 and R.Learn.mark("Forget", "Thing") == nil, "Forget in Mod Options clears picks, pins and hides, also in the saved file")

local tenPage = { title = "Ten", items = {}, kind = "Ten" }
for i = 1, 10 do tenPage.items[i] = { name = "T" .. i, enabled = true, run = function() end } end
local tenMenu = R.show(player, tenPage, 960, 540, nil)
tenMenu:nextPage(1)
local second = {}
for _, e in ipairs(tenMenu:ring()) do second[#second + 1] = e.name end
G.same(table.concat(second, " | "), "T8 | T9 | T10 | IGUI_RVFRadial_More:7", "the second page holds only what is left, nothing repeats")
tenMenu:nextPage(1)
G.same(tenMenu:ring()[1].name, "T1", "and More after the last page goes back to the first")
tenMenu:nextPage(-1)
G.same(tenMenu:ring()[1].name, "T8", "wheeling back from the first page goes to the last")
for _, file in ipairs({ "Core", "Gather", "Input", "Learn", "Menu" }) do
    local f = io.open("mods/Interface/RVFRadial/42/media/lua/client/RVFRadial/" .. file .. ".lua")
    local code = f:read("*a")
    f:close()
    G.check(not code:gsub('"[^"\n]*"', ""):find("[%w%)%]_]%s*%%%s*[%w%(_]"),
        file .. ".lua uses no % operator (the game's Lua keeps the sign of a negative number, standard Lua does not)")
    G.check(not code:find("[\128-\255]") and not code:find("\\1[3-9]%d") and not code:find("\\12[89]") and not code:find("\\2%d%d"),
        file .. ".lua has no non-ASCII text or byte escapes above 127 (the game's Lua strings are characters, not bytes)")
end
mouse.x, mouse.y = 960 + 900, 540
tenMenu:render()
tenMenu:onMouseDown()
G.same(R.current, tenMenu, "a click far outside the ring does nothing")
local box = tenMenu.searchBox
mouse.x, mouse.y = 960 + box:getX() - 960 + box:getWidth() + 4, box:getY() + 2
tenMenu:render()
tenMenu:onMouseDown()
G.same(R.current, tenMenu, "a click just beside the search box does nothing either")
R.close()

ViewpointUI = { Hub = { isOpen = function() return true end } }
clock = clock + 1000
G.fire("OnKeyStartPressed", 58)
G.check(R.current == nil, "the radial does not open over Viewpoint Interface's hub")
ViewpointUI = nil
MainScreen = { instance = { isVisible = function() return true end } }
clock = clock + 1000
G.fire("OnKeyStartPressed", 58)
G.check(R.current == nil, "or over the pause screen in multiplayer")
MainScreen = nil

do
    local ignoring
    RVFRadial_ignoreCapsLock = function(on) ignoring = on end
    local options = { key = R.options.key, size = R.options.size, holdMs = R.options.holdMs, deadZone = R.options.deadZone }
    local chosen = { key = Keyboard.KEY_CAPITAL }
    PZAPI = { ModOptions = { getOptions = function()
        return { getOption = function(_, id) return { getValue = function() return chosen[id] end } end }
    end } }
    R.readOptions()
    G.same(ignoring, true, "typing ignores Caps Lock while it is the radial key")
    local function said(text)
        local count = 0
        for _, line in ipairs(G.printed) do if line:find(text, 1, true) then count = count + 1 end end
        return count
    end
    R.readOptions()
    G.same(said("[RVFRadial] " .. R.version .. " settings: key=key58 "), 1, "the log names the version and settings, once while they stay the same")
    G.check(said("[RVFRadial] opened: ") > 0 and said(" by key") > 0, "and every opening")
    G.check(said(" ms: picked ") > 0 and said(" ms: walked away or sprinting") > 0, "and every closing with its reason")
    chosen.key = 34
    R.readOptions()
    G.same(ignoring, false, "and follows it again with another radial key")
    RVFRadial_ignoreCapsLock = nil
    G.check(pcall(R.readOptions), "without the Java part the options still load")
    PZAPI = nil
    for id, v in pairs(options) do R.options[id] = v end
end

do
    local context = newContext()
    local saw, paint = {}, {}
    local nails = { getTex = function() return "nails" end }
    context:addOption("Plain", nil, W.onBuildWall)
    context:addOption("Pictured", nil, W.onBuildWall).iconTexture = saw
    context:addOption("Nails", nil, W.onBuildWall).itemForTexture = nails
    local dyed = context:addOption("Red paint", nil, W.onBuildWall)
    dyed.iconTexture, dyed.color = paint, { r = 1, g = 0, b = 0 }
    local page = { title = "Pictures", items = R.Gather.snapshot(context, 0), target = {} }
    page.items[1].iconTried = true
    if R.isOpen() then R.close() end
    R.show(player, page, 960, 540, nil)
    mouse.x, mouse.y = 960, 540
    written, painted = {}, {}
    R.current:render()
    local shown = {}
    for _, text in ipairs(written) do shown[text] = (shown[text] or 0) + 1 end
    G.same(shown["Plain"], 1, "a slice without a picture shows its name once")
    G.same(shown["1"], 1, "and its number in the picture's place")
    G.same(shown["2  Pictured"], 1, "a slice with a picture shows its number by its name")
    G.same(shown["2"], nil, "and nothing but the picture inside")
    G.same(#painted, 3, "every option with a picture in the game's menu has one here")
    G.same(painted[1].tex, saw, "the option's own picture")
    G.same(painted[1].r, 1, "in its own colours")
    G.same(painted[2].item, nails, "its item's picture, drawn as the game draws it")
    G.check(painted[3].tex == paint and painted[3].g == 0, "and a tinted picture in its tint")
    R.close()
end

G.finish()
