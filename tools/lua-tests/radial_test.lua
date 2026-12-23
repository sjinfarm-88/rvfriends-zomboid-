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

local function namesOf(entries)
    local names = {}
    for _, e in ipairs(entries or {}) do names[#names + 1] = R.Learn.nameOf(e) .. (e.children and ">" or "") end
    return table.concat(names, " | ")
end
local function named(entries, name)
    for _, e in ipairs(entries or {}) do if e.name == name then return e end end
end
-- Every filled category with what it holds, in the order they stand on the ring.
local function sorted(page)
    local out = {}
    for _, category in ipairs(R.Topics.categories) do
        if #page.shown[category.id] > 0 then out[#out + 1] = category.id .. ": " .. namesOf(page.shown[category.id]) end
    end
    return table.concat(out, "; ")
end
local function opens(page) return page.context .. ": " .. namesOf(page.shown[page.context]) end

local before = {}
ViewpointInteract.actions = before
ViewpointInteract.target = "theirs"
local page = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(opens(page), "doors: Close Door | Lock Door | Walk to", "a door opens Doors, move, with its own actions first")
G.same(sorted(page), "cook: Turn On Stove; build: Wooden Wall; doors: Close Door | Lock Door | Walk to; more: IGUI_RVFRadial_Everything>", "the rest of the right-click menu is sorted by what it is about")
G.check(ViewpointInteract.actions == before and ViewpointInteract.target == "theirs", "Viewpoint's own interaction list is left as it was")
G.same(page.shown.doors[2].enabled, false, "an action the game greys out stays greyed")
local whole = named(page.shown.more, "IGUI_RVFRadial_Everything").children
G.same(#whole, 5, "the right-click menu itself is kept whole under More")
G.check(not ui:getIsVisible(), "the game's own right-click menu is hidden again")

R.Gather.run(page.shown.doors[1], page, player)
G.same(ran[#ran], "door:door", "running Close Door calls the game's door action with the right door")
G.check(ViewpointInteract.actions == before, "running through Viewpoint puts its list back")
R.Gather.run(page.shown.doors[2], page, player)
G.same(#ran, 1, "a greyed out action does nothing")
R.Gather.run(whole[4], page, player)
G.same(ran[#ran], "stove:stove", "an action from the whole menu runs too")

G.calls.debugMenu, G.calls.halo = nil, nil
local iso = R.Gather.page(player, { viewpoint = false, object = nil, square = square })
G.same(G.calls.debugMenu, nil, "the debug menu is not built for the radial")
G.same(G.calls.halo, nil, "no halo text pops up while the menu is built")
G.same(sorted(iso), sorted(page):gsub("Close Door | Lock Door | Walk to", "Walk to | Close Door | Lock Door"), "in isometric view the same actions are sorted the same way")
G.same(#built[#built], 3, "isometric view builds the menu for every object on the square")

local car = { name = "Van", is = { BaseVehicle = true, IsoMovingObject = true } }
function car:getCurrentSquare() return square end
local carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(carPage.shown[carPage.context][1].name, "Open Trunk", "a car shows the game's own outside vehicle menu")
R.Gather.run(carPage.shown[carPage.context][1], carPage, player)
G.same(ran[#ran], "trunk:Van", "the vehicle slice acts on the car looked at")
G.check(getPlayerRadialMenu() == vanillaRadial, "the game's radial menu is given back")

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
G.check(named(carPage.shown.build, "Refuel Van"), "a vehicle also gets the right-click menu, sorted")
G.check(named(carPage.whole, "Refuel Van"), "the game's own vehicle options are in it when the mouse is not over the vehicle")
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
G.same(opens(coachPage), "doors: Open Trunk | Step aboard | Open the door | Walk to | Close Door | Lock Door", "what a mod lists under the vehicle's own name is sorted one by one")
G.same(namesOf(coachPage.shown.build), "Remodel: Galley: Oak | Wooden Wall | Refuel Tour coach", "in its category too")
R.Gather.run(named(coachPage.shown.doors, "Open the door"), coachPage, player)
G.same(ran[#ran], "open:Tour coach", "the coach's door opens from the radial")
G.same(#R.Learn.search(coachPage, "open the door"), 1, "search finds the coach's door once")
G.same(#R.Learn.search(coachPage, "open trunk"), 1, "search finds the vehicle radial's own slices")
G.same(#R.Learn.search(coachPage, "galley"), 1, "search looks inside the coach's groups")
carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(carPage.shown.doors[1].name, "Open Trunk", "another vehicle near the coach keeps its own actions first")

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
G.same(opens(doorPage), "doors: Open the door [EC_Locked] | Knock | Step aboard | Walk to | Close Door | Lock Door", "aiming at one thing of a vehicle, its own actions come first and none shows twice")
G.same(doorPage.title, "Entry door", "the page is named after that thing")
G.same(#R.Learn.search(doorPage, "open the door"), 1, "search lists an action both offer once")
local everythingHere = named(doorPage.shown.more, "IGUI_RVFRadial_Everything").children
G.check(named(named(everythingHere, "Tour coach").children, "Open the door"), "the right-click menu under More stays whole")
local bodyPage = aimedAt("Tour coach", { "Get in", "Mechanics", "Step aboard" }, 1)
G.same(opens(bodyPage), "doors: Get in | Step aboard | Open the door | Walk to | Close Door | Lock Door", "aiming at the vehicle itself, its usual action leads")
G.same(namesOf(bodyPage.shown.build), "Mechanics | Remodel: Galley: Oak | Wooden Wall | Refuel Tour coach", "and the others sit in their categories")
G.same(#R.Learn.search(bodyPage, "step aboard"), 1, "search lists that one once too")
local drawerPage = aimedAt("Drawers", {})
G.same(opens(drawerPage), opens(coachPage), "a thing with nothing to do keeps the vehicle's page")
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
G.same(opens(houseDoor), "doors: Open Door | Check Door | Walk to | Close Door | Lock Door", "and its name is not repeated in front of its actions")
G.same(housePage("Fence", { { name = "Check", group = "Fence" } }).title, "Fence", "without an action of the game's, Viewpoint's title stays")
ViewpointInteract.harvest = harvest

function TRVEngine_rideVehicle() return coach end
local floorPage = R.Gather.page(player, { viewpoint = true, square = square, ground = true })
G.same(floorPage.context, "doors", "standing in the coach, looking at the floor opens the category of its nearest action")
G.same(floorPage.title, "Tour coach", "that page is named after the coach")
local ovenPage = R.Gather.page(player, { viewpoint = true, object = stove, square = square })
G.same(opens(ovenPage), "cook: Turn On Stove", "in the coach, a thing looked at opens its own category")
G.check(named(ovenPage.shown.doors, "Open the door"), "with the coach's actions in theirs")
local rawPage = R.Gather.page(player, { viewpoint = false, square = square })
G.same(rawPage.context, "doors", "with the free cursor too")
TRVEngine_rideVehicle = nil

function W.createMenu() return nil end
carPage = R.Gather.page(player, { viewpoint = false, object = car, square = square })
G.same(sorted(carPage), "doors: Open Trunk", "with no menu from the game the vehicle radial still shows")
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
G.same(sorted(seated), "build: Wipers: Auto | Wash windshield; more: Switch Seat | Start Engine", "seated, the radial holds the in-car menu with the wiper slices our wiper mod adds")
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
G.same(sorted(seated), "build: Wipers: Auto | Wash windshield; more: Change Seat | Start Engine | Empty Tank", "seated, slices other mods add and rename after the game's menu are there")
R.Gather.run(named(seated.shown.more, "Empty Tank"), seated, player)
G.same(ran[#ran], "me:nil:tank", "a mod's slice runs with all its arguments, empty ones too")
ISVehicleMenu.showRadialMenu = showSeated
player.getVehicle = function() return nil end

R.addProvider({ id = "test", collect = function(target, p, add) add({ name = "Body", run = function() ran[#ran + 1] = "body" end }) end })
local withProvider = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.check(named(withProvider.shown.doors, "Body"), "other RVF mods can add their own actions to the thing looked at")
G.same(#R.Learn.search(withProvider, "body"), 1, "search finds the slices other RVF mods add")
R.addProvider({ id = "test", collect = function(target, p, add)
    add({ name = "First", run = function() end })
    add({ name = "Second", run = function() end })
end })
local ordered = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(opens(ordered), "doors: Close Door | Lock Door | First | Second | Walk to", "slices from other RVF mods keep the order they were added in")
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
-- The screen is 1080 high, so a design pixel is 1.2 of its pixels at the usual size.
local function at(degrees, radius)
    return 960 + radius * 1.2 * math.sin(math.rad(degrees)), 540 - radius * 1.2 * math.cos(math.rad(degrees))
end
local RING, ARC = 140, 270
local DOORS = 6 * 45
G.same(menu.category, "doors", "a door looked at has its category open from the start")
menu:follow()
G.check(menu.hot == nil and menu:inCentre(), "the middle picks nothing")
frames(menu, 340, at(DOORS, ARC))
G.same(menu.hot and menu.hot.name, "Close Door", "straight out in that direction is its first action")
frames(menu, 40, at(DOORS + 34, ARC))
G.same(menu.hot and menu.hot.name, "Lock Door", "the second lies beside it, clockwise")
frames(menu, 40, at(DOORS - 34, ARC))
G.same(menu.hot and menu.hot.name, "Walk to", "the third on the other side")
frames(menu, 40, at(DOORS, ARC))
keysDown[58] = false
clock = clock + 20
G.fire("OnTick")
G.same(ran[#ran], "door:door", "letting go of the key runs the action pointed at")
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
local closeX, closeY = at(DOORS, ARC)
G.check(pressFor(400, 20, closeX, closeY) and #ran == ranOnes, "a pointer that already rested on an action when the menu opened runs nothing")
G.check(pressFor(360, 150, 960, 540, closeX, closeY) and #ran == ranOnes, "two slow frames do not turn a quick tap into a hold")
G.check(not pressFor(400, 20, 960, 540, closeX, closeY) and #ran == ranOnes + 1, "a hold with a flick still runs the action")
G.check(not pressFor(400, 20, closeX, closeY, closeX + 5, closeY + 40) and #ran == ranOnes + 2, "and so does pointing from where the pointer rested")
do
    clock = clock + 1000
    keysDown[58] = true
    mouse.x, mouse.y = 960, 540
    G.fire("OnKeyStartPressed", 58)
    local radial = R.current
    frames(radial, 60, 960, 540)
    frames(radial, 200, closeX, closeY)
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

do
    local COOK, WATER, BUILD, MORE = 2 * 45, 45, 4 * 45, 7 * 45
    frames(menu, 20, at(COOK, RING))
    G.same(menu.category, "doors", "crossing a category does not open it yet")
    frames(menu, 100, at(COOK, RING))
    G.same(menu.category, "cook", "resting on it does")
    G.same(menu:arc()[1].name, "Turn On Stove", "and its actions fan out")
    frames(menu, 100, at(WATER, RING))
    G.same(menu.category, "cook", "an empty category does not open")
    for radius = 90, 190, 4 do
        mouse.x, mouse.y = at(BUILD, radius)
        clock = clock + 5
        menu:render()
    end
    G.same(menu.category, "cook", "moving straight out over a category keeps the open one")
    frames(menu, 100, at(BUILD, ARC))
    G.same(menu.category, "build", "unless nothing lies there to pick: then the category in that direction opens")
    frames(menu, 100, at(DOORS, RING))
    frames(menu, 60, at(DOORS + 34, ARC))
    G.same(menu.hot and menu.hot.name, "Lock Door", "an action over the next category's direction is picked,")
    frames(menu, 400, at(MORE, ARC))
    G.same(menu.category, "doors", "and moving on past the last action does not swap the arc")
    frames(menu, 100, at(MORE, RING))
    G.same(menu.category, "more", "going back to the ring does")
    frames(menu, 20, at(MORE, ARC))
    menu:onMouseDown()
    G.same(#menu.path, 1, "clicking a folder opens it in the same place")
    G.same(#menu:arc(), 5, "with what it holds")
    menu:onRightMouseDown()
    G.same(#menu.path, 0, "right click goes back")
    menu:onRightMouseDown()
    G.check(R.current == nil, "right click with no folder open closes it")

    clock = clock + 1000
    keysDown[58] = true
    mouse.x, mouse.y = 960, 540
    G.fire("OnKeyStartPressed", 58)
    menu = R.current
    frames(menu, 60, 960, 540)
    frames(menu, 300, at(COOK, RING))
    keysDown[58] = false
    G.fire("OnTick")
    G.check(R.current == menu and menu.category == "cook" and menu.clickMode, "letting go over a category leaves it open for a click")
    R.close()
end

-- A page as Gather makes it, with these entries in one category.
local function madePage(title, entries, category)
    local page = { title = title, kind = title, aimed = entries, context = category or "more", target = { viewpoint = false } }
    R.Sort.page(page)
    return R.Learn.arrange(page)
end
local function numbered(letter, count)
    local out = {}
    for i = 1, count do out[i] = { name = letter .. i, enabled = true, run = function() ran[#ran + 1] = letter .. i end } end
    return out
end

menu = R.show(player, madePage("Lots", numbered("A", 25), "ground"), 960, 540, nil)
local arc = menu:arc()
G.same(#arc, 10, "a long category shows 9 actions and More, ten in all")
G.same(arc[10].more, true, "the last one is More")
for i, entry in ipairs(arc) do
    local angle = menu:arcAngle(i, #arc)
    mouse.x, mouse.y = at(math.deg(angle), ARC)
    menu:render()
    if menu.hot ~= entry then G.same(menu.hot and menu.hot.name, entry.name, "each action is picked where it is drawn") end
end
menu:onMouseDown()
G.same(menu:arc()[1].name, "A10", "More turns to the next actions")
hotbar.radialWasVisible = false
G.fire("OnKeyPressed", Keyboard.KEY_0)
G.same(namesOf(menu:arc()), "A19 | A20 | A21 | A22 | A23 | A24 | A25 | IGUI_RVFRadial_More:18", "the 0 key turns it too, and the last page holds only what is left")
G.same(hotbar.radialWasVisible, true, "and the hotbar ignores that number key")
menu:nextPage(1)
G.same(menu:arc()[1].name, "A1", "More after the last page goes back to the first")
menu:nextPage(-1)
G.same(menu:arc()[1].name, "A19", "wheeling back from the first page goes to the last")
hotbar.radialWasVisible = false
menu:update()
G.same(hotbar.radialWasVisible, true, "while the radial is open the hotbar keys stay off")
clock = clock + 200
G.fire("OnKeyPressed", Keyboard.KEY_1 + 1)
G.check(R.current == nil and ran[#ran] == "A20", "number 2 picks the second action and closes the radial")
menu = R.show(player, madePage("Lots", numbered("A", 25), "ground"), 960, 540, nil)
G.fire("OnKeyPressed", Keyboard.KEY_1 + 8)
G.same(ran[#ran], "A9", "and number 9 the ninth")
R.close()

local learnPage = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(learnPage.kind, learnPage.title, "what is learned is kept per kind of thing, by its name")
local kind = learnPage.kind
local wallFlat = nil
for _, e in ipairs(learnPage.flat) do if e.name == "Wooden Wall" then wallFlat = e end end
G.same(wallFlat and wallFlat.path, "IGUI_RVFRadial_Category_build", "every action in the whole menu is listed with where it sits")
for i = 1, 3 do R.Learn.used(kind, "Wooden Wall") end
local learned = R.Gather.page(player, { viewpoint = true, object = door, square = square })
G.same(sorted(learned), sorted(learnPage), "picking an action often moves nothing that is already in the open")
R.Learn.loaded, R.Learn.counts, R.Learn.marks = false, {}, {}
G.same(R.Learn.count(kind, "Wooden Wall"), 3, "what was learned is saved to a file and read back")
do
    local folder = { name = "Tools", enabled = true, children = numbered("T", 5) }
    for i = 1, 3 do R.Learn.used("Shed", "T4") end
    G.same(namesOf(madePage("Shed", { { name = "Look", enabled = true, run = function() end }, folder }, "build").shown.build), "T4 | Look | Tools>",
        "an action picked three times from a folder comes out of it")
end

local function pointAt(name)
    for i, entry in ipairs(menu:arc()) do
        if entry.name == name then
            local angle = menu:arcAngle(i, #menu:arc())
            mouse.x, mouse.y = at(math.deg(angle), ARC)
        end
    end
    menu:render()
    G.same(menu.hot and menu.hot.name, name, "pointing at " .. name)
end
menu = R.show(player, learned, 960, 540, nil)
pointAt("Lock Door")
shiftDown = true
menu:onMouseDown()
shiftDown = false
G.same(R.current, menu, "shift+click pins instead of acting")
G.same(namesOf(menu:arc()), "Lock Door | Close Door | Walk to", "a pinned action goes first")
G.same(menu.toastText, "IGUI_RVFRadial_Pinned", "and the menu says so")
pointAt("Close Door")
shiftDown = true
menu:onRightMouseDown()
G.same(namesOf(menu:arc()), "Lock Door | Walk to", "shift+right click hides an action")
menu:openCategory("more")
G.same(namesOf(menu:arc()), "IGUI_RVFRadial_Everything> | IGUI_RVFRadial_Hidden:1>", "and a Hidden folder under More keeps it")
menu:activate(menu:arc()[2])
pointAt("Close Door")
menu:onRightMouseDown()
shiftDown = false
G.same(menu.toastText, "IGUI_RVFRadial_Shown", "shift+right click there shows it again")
G.check(#menu.path == 0 and namesOf(menu.root.shown.doors) == "Lock Door | Close Door | Walk to", "in its place")

menu.searchBox:type("wall")
G.same(namesOf(menu:arc()), "Wooden Wall", "typing in the search box shows the matches of every category")
mouse.x, mouse.y = 960, 540 - ARC * 1.2
menu:render()
G.same(menu.hot and menu.hot.name, "Wooden Wall", "straight up")
frames(menu, 300, at(2 * 45, RING))
G.check(menu.found, "crossing a category does not end the search")
menu.searchBox:onCommandEntered()
G.same(ran[#ran], "wall", "Enter runs the first match")
G.check(R.current == nil, "and closes the menu")
R.Learn.loaded, R.Learn.counts, R.Learn.marks = false, {}, {}
files = {}
G.check(R.Gather.iconFor({ fn = W.onLockDoor, args = {}, n = 0 }) ~= nil or not REAL, "an action with no icon gets Viewpoint's icon for it")

R.show(player, R.Gather.page(player, { viewpoint = true, object = door, square = square }), 960, 540, nil)
menu = R.current
menu.searchBox:type("zzz")
menu:render()
G.same(#menu:arc(), 0, "a search with no match shows no actions")
menu.searchBox:type("")
G.same(menu:arc()[1].name, "Close Door", "clearing the search goes back")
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
G.check(last[5] > 338 * steerMenu.scale and last[5] < 540, "and only as far out as our arc and search box reach")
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
G.same(R.current.holdKey, 10001, "holding right click and letting go picks the action pointed at")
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
G.same(ground.title, "IGUI_RVFRadial_Ground", "bare ground is titled Ground, not Gardening")
G.same(sorted(ground), "rest: ContextMenu_SitGround; cook: Turn On Stove; build: Wooden Wall; ground: IGUI_RVFRadial_SearchOn; doors: Walk to | Close Door | Lock Door | ContextMenu_Walk_to; more: IGUI_RVFRadial_Everything>",
    "sitting, searching and walking are always there, each in its category")
G.same(ground.context, "ground", "and the ground opens Ground")
R.Gather.run(named(ground.shown.doors, "ContextMenu_Walk_to"), ground, player)
G.same(walked, far, "Walk to walks there")
R.Gather.run(ground.shown.rest[1], ground, player)
G.check(queued[1] and queued[1].sit == player, "Sit on ground queues the game's own sit action")
R.Gather.run(ground.shown.ground[1], ground, player)
G.check(searching, "Search for items turns on the game's search mode")
ViewpointGround, ISSearchManager = oldGround, oldPick

R.Learn.used("Forget", "Thing")
R.Learn.toggle("Forget", "Thing", "pin")
R.Learn.reset()
R.Learn.loaded, R.Learn.counts, R.Learn.marks = false, {}, {}
G.check(R.Learn.count("Forget", "Thing") == 0 and R.Learn.mark("Forget", "Thing") == nil, "Forget in Mod Options clears picks, pins and hides, also in the saved file")

local tenMenu = R.show(player, madePage("Ten", numbered("T", 10)), 960, 540, nil)
G.same(#tenMenu:arc(), 10, "ten actions fit without More")
for _, file in ipairs({ "Core", "Gather", "Input", "Learn", "Menu", "Sort", "Topics" }) do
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
    local options = { key = R.options.key, size = R.options.size, holdMs = R.options.holdMs }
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
    local gear = { is = { Texture = true } }
    local paint = { is = { Texture = true } }
    local nails = { getTex = function() return "nails" end }
    context:addOption("Drink", nil, W.onBuildWall).iconTexture = gear
    context:addOption("Unknown", nil, W.onBuildWall)
    context:addOption("Pictured", nil, W.onBuildWall).iconTexture = gear
    context:addOption("Nails", nil, W.onBuildWall).itemForTexture = nails
    local dyed = context:addOption("Red paint", nil, W.onBuildWall)
    dyed.iconTexture, dyed.color = paint, { r = 1, g = 0, b = 0 }
    context:addOption("Too far (Walk closer)", nil, W.onBuildWall).notAvailable = true
    menu = R.show(player, madePage("Pictures", R.Gather.snapshot(context, 0), "build"), 960, 540, nil)
    menu.root.shown.build[1].iconTried = true
    mouse.x, mouse.y = 960, 540
    written, painted = {}, {}
    menu:render()
    G.same(menu.root.shown.build[1].name, "Unknown", "an action nothing is known about belongs to the thing looked at")
    G.same(menu.root.shown.water[1].name, "Drink", "a known one to its own category")
    local function actions(name) return "media/ui/RVFUI/actions/rvf_" .. name .. ".png" end
    G.same(painted[1].tex.path, actions("repair"), "without a picture of its own an action has its category's")
    G.same(painted[2].tex, gear, "another mod's option has the picture its mod gave it")
    G.same(painted[2].r, 1, "in its own colours")
    G.same(painted[3].item, nails, "an item its own, drawn as the game draws it")
    G.check(painted[4].tex == paint and painted[4].g == 0, "and a tinted picture its tint")
    G.same(painted[6].tex.path, actions("bed"), "then the eight categories have theirs")
    menu:openCategory("water")
    painted = {}
    menu:render()
    G.same(painted[1].tex.path, actions("drink"), "a known action has the picture of our set")
    menu:openCategory("build")
    pointAt("Too far (Walk closer)")
    written = {}
    menu:render()
    G.same(written[#written - 1], "Walk closer", "the centre says why a greyed out action can't be done")
    R.close()
end

-- The settings page as the game's options screen reads it: an id and a name for each, and four numbers for a slider.
do
    local loaded, ids = RVFRadial, {}
    local function named(kind)
        return function(_, id, name, a, b, step, value)
            G.check(type(id) == "string" and id:match("^%w+$") and type(name) == "string", kind .. " " .. tostring(id) .. " has an id and a name")
            G.check(not ids[id], "of its own")
            ids[id] = true
            if kind == "slider" then
                G.check(type(value) == "number" and a <= value and value <= b and step > 0, "and " .. id .. " a start between its ends")
            end
        end
    end
    local page = { addKeyBind = named("key"), addSlider = named("slider"), addTickBox = named("tick box"), addButton = named("button") }
    RVFRadial, PZAPI = nil, { ModOptions = { create = function() return page end } }
    dofile("mods/Interface/RVFRadial/42/media/lua/client/RVFRadial/Core.lua")
    for name in pairs(RVFRadial.options) do G.check(ids[name], name .. " can be set") end
    RVFRadial, PZAPI = loaded, nil
end

do
    local two = { name = "Television", enabled = true, children = { { name = "Turn on the TV", enabled = true, run = function() end }, { name = "TV channels", enabled = true, run = function() end } } }
    local lounge = { title = "Lounge", kind = "Lounge", aimed = {}, whole = { two }, context = "power", target = { viewpoint = false } }
    R.Sort.page(lounge)
    G.same(namesOf(R.Learn.arrange(lounge).shown.power), "Turn on the TV | TV channels", "a submenu of two actions needs no folder")
    menu = R.show(player, madePage("Lounge", { two }, "power"), 960, 540, nil)
    G.check(menu.searchBox:getY() > menu.cy, "the search box is under the rings")
    R.close()
    local onFoot = player.getVehicle
    player.getVehicle = function() return wiperCar end
    menu = R.show(player, madePage("Lounge", { two }, "power"), 960, 540, nil)
    G.check(menu.searchBox:getY() + menu.searchBox:getHeight() < menu.cy - 300 and menu.searchBox:getY() >= 0, "and over them behind the wheel, clear of the speedometer")
    R.close()
    player.getVehicle = onFoot
end

-- Every picture that is named has its file, and every file is used.
do
    local used = {}
    for _, name in ipairs(R.Topics.pictures()) do
        used[name] = true
        local file = io.open("mods/Interface/RVFRadial/42/media/ui/RVFUI/actions/rvf_" .. name .. ".png")
        G.check(file, name .. ".png is there")
        if file then file:close() end
    end
    for line in io.lines("tools/action-icons/list.txt") do
        local name = line:match("^%S+")
        G.check(used[name], name .. " belongs to a category")
    end
end

G.finish()
