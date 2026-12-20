local G = dofile("tools/lua-tests/game.lua")
local ROOT = "installer/RVFUI/42/media/lua/client/"

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFUI/") then dofile(ROOT .. name .. ".lua") end
end

local Base = { Type = "Base" }
Base.__index = Base
function Base:derive(name)
    local cls = setmetatable({}, self)
    cls.__index = cls
    cls.Type = name
    return cls
end
function Base.new(cls, x, y, w, h)
    local o = setmetatable({}, cls)
    o.x, o.y, o.width, o.height, o.visible, o.children = x or 0, y or 0, w or 0, h or 0, true, {}
    return o
end
function Base:initialise() end
function Base:instantiate()
    self.javaObject = { setConsumeMouseEvents = function() end, DrawPolygon = function() G.polygons = (G.polygons or 0) + 1 end }
end
function Base:addChild(c) c.parent = self; table.insert(self.children, c) end
function Base:removeChild(c) end
function Base:setX(v) self.x = v end
function Base:setY(v) self.y = v end
function Base:setWidth(v) self.width = v end
function Base:setHeight(v) self.height = v end
function Base:getX() return self.x end
function Base:getY() return self.y end
function Base:getWidth() return self.width end
function Base:getHeight() return self.height end
function Base:setVisible(v) self.visible = v end
function Base:getIsVisible() return self.visible end
function Base:getAbsoluteX() return self.x + (self.parent and self.parent:getAbsoluteX() or 0) end
function Base:getAbsoluteY() return self.y + (self.parent and self.parent:getAbsoluteY() or 0) end
function Base:getMouseX() return G.mouseX or 0 end
function Base:getMouseY() return G.mouseY or 0 end
function Base:isMouseOver() return true end
function Base:addToUIManager() G.inManager = (G.inManager or 0) + 1; if self.switchTo then G.window = self end end
function Base:removeFromUIManager() end
function Base:bringToTop() end
function Base:setWantKeyEvents(v) self.wantKeyEvents = v end
function Base:update() end
for _, f in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaledAspect", "drawTextureScaled", "drawTexture", "setStencilRect", "clearStencilRect", "drawTextCentre" }) do
    Base[f] = function() end
end
function Base:drawText(t) G.drawn = (G.drawn or "") .. "|" .. t end
function Base:drawTextRight(t) G.drawn = (G.drawn or "") .. "|" .. t end
G.figure = {}
function Base:drawTextureScaledUniform(tex, x, y, scale, a) G.figure[#G.figure + 1] = { tex = tex, x = x, y = y, scale = scale, a = a } end
ISUIElement = Base
ISToolTip = Base:derive("ISToolTip")
ISPanel = Base:derive("ISPanel")
ISTextEntryBox = Base:derive("ISTextEntryBox")
function ISTextEntryBox.new(cls, text, x, y, w, h) local o = Base.new(cls, x, y, w, h); o.text = text; return o end
function ISTextEntryBox:setClearButton() end
function ISTextEntryBox:getInternalText() return self.text end
ISCollapsableWindow = Base:derive("ISCollapsableWindow")
function ISCollapsableWindow:setTitle(t) self.title = t end
function ISCollapsableWindow:setResizable(r) self.resizable = r end
function ISCollapsableWindow:titleBarHeight() return 16 end
function ISCollapsableWindow:resizeWidgetHeight() return 8 end
function ISCollapsableWindow:render() end
function ISCollapsableWindow:onMouseDown() return true end

UIFont = { Small = "S", Medium = "M" }
Keyboard = { KEY_TAB = 15, KEY_A = 30, KEY_ESCAPE = 1, KEY_R = 19, KEY_T = 20, KEY_Q = 16, KEY_PERIOD = 52, KEY_W = 17, KEY_RETURN = 28 }
function getKeyName(k) return k == 15 and "Tab" or "?" end
KeybindId = { TOGGLE_INVENTORY = "inv" }
function getTexture(p) return { path = p } end
function getTextManager() return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
function getCore() return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end, getKey = function() return 23 end } end
function getTimestampMs() G.now = (G.now or 0) + 1000; return G.now end
function isCtrlKeyDown() return G.ctrl == true end
function isShiftKeyDown() return G.shift == true end
function isAltKeyDown() return false end
function getPlayerHotbar() return nil end
ISUI3DModel = Base:derive("ISUI3DModel")
function ISUI3DModel:setState(v) self.state = v end
function ISUI3DModel:setDirection(v) self.dir = v end
function ISUI3DModel:getDirection() return self.dir end
function ISUI3DModel:setIsometric() end
function ISUI3DModel:setCharacter(c) self.character = c end
IsoDirections = { S = 0 }
IsoDirectionSet = { rotate = function(d, n) return d + n end }
ItemBodyLocation = { HAT = "hat", JACKET = "jacket", BACK = "back", SHOES = "shoes" }
function instanceof(o, cls) return o.classes and o.classes[cls] == true end
Events.OnMainMenuEnter = Events.OnMainMenuEnter
local modOptions = {}
PZAPI = { ModOptions = {
    create = function(_, id)
        local o = { dict = {} }
        function o:addKeyBind(oid, _, key) self.dict[oid] = { getValue = function() return key end } end
        function o:addTickBox(oid, _, v) self.dict[oid] = { value = v, getValue = function(s) return s.value end } end
        function o:addSlider(oid, _, _, _, _, v) self.dict[oid] = { value = v, getValue = function(s) return s.value end } end
        function o:addComboBox(oid)
            local box = { selected = 1, getValue = function(s) return s.selected end }
            function box:addItem(_, on) if on then self.selected = self.selected end end
            self.dict[oid] = box
            return box
        end
        function o:getOption(oid) return self.dict[oid] end
        modOptions[id] = o
        return o
    end,
    getOptions = function(_, id) return modOptions[id] end,
} }

local function makeItem(name, fullType, display, extra)
    local it = { name = name, fullType = fullType, display = display, fav = false, classes = {} }
    for k, v in pairs(extra or {}) do it[k] = v end
    function it:getName() return self.name end
    function it:getDisplayName() return self.name end
    function it:getFullType() return self.fullType end
    function it:getDisplayCategory() return self.display end
    function it:isHidden() return false end
    function it:getUnequippedWeight() return 1 end
    function it:isFavorite() return self.fav end
    function it:setFavorite(v) self.fav = v end
    function it:getTex() return nil end
    function it:getConditionMax() return 0 end
    function it:getCondition() return 0 end
    function it:getMaxAmmo() return self.maxAmmo or 0 end
    function it:getCurrentAmmoCount() return self.ammo or 0 end
    function it:getID() return 1 end
    function it:getContainer() return self.container end
    return it
end

local function makeContainer(kind, items)
    local c = { kind = kind, list = items }
    for _, it in ipairs(items) do it.container = c end
    function c:getItems() return G.list(self.list) end
    function c:getType() return self.kind end
    function c:getCapacityWeight() return #self.list end
    function c:getEffectiveCapacity() return 50 end
    return c
end

local fridge = makeContainer("fridge", {
    makeItem("Canned beans", "Base.CannedBeans", "Food"),
    makeItem("Canned beans", "Base.CannedBeans", "Food"),
    makeItem("Bandage", "Base.Bandage", "Bandage"),
    makeItem("Hammer", "Base.Hammer", "ToolWeapon"),
})
local floor = makeContainer("floor", { makeItem("STANAG mag", "Base.Mag", "Weird", { maxAmmo = 30, ammo = 30 }) })
local gun = makeItem("M16A2", "Base.M16", "Weapon", { classes = { HandWeapon = true } })
gun.fav = true
local pouch = makeContainer("none", { makeItem("Lighter", "Base.Lighter", "FireSource") })
local pouchItem = makeItem("Pouch", "Base.Pouch", "Bag", { classes = { InventoryContainer = true } })
function pouchItem:getInventory() return pouch end
local main = makeContainer("none", { gun, makeItem("Rare thing", "Mod.Thing", "Shiny"), pouchItem })

local player = { num = 0 }
function player:getPlayerNum() return 0 end
function player:getInventory() return main end
function player:isPrimaryHandItem(i) return i == gun end
function player:isSecondaryHandItem() return false end
function player:isEquippedClothing() return false end
function player:isAttachedItem() return false end
function player:isEquipped(i) return i == gun end
function player:getPrimaryHandItem() return gun end
function player:getSecondaryHandItem() return nil end
local cap = makeItem("Cap", "Base.Hat_Cap", "Clothing", { classes = { Clothing = true } })
local jacket = makeItem("Combat jacket", "Base.Jacket", "Clothing", { classes = { Clothing = true } })
function player:getWornItems()
    local worn = { { loc = "hat", item = cap }, { loc = "jacket", item = jacket } }
    for _, w in ipairs(worn) do
        function w:getLocation() return self.loc end
        function w:getItem() return self.item end
    end
    return G.list(worn)
end
function player:getInventoryWeight() return 21 end
function player:getMaxWeight() return 24 end
function player:isDead() return false end
G.players = { player }

local lootPage = { backpacks = { { inventory = fridge, name = "Fridge", onclick = true }, { inventory = floor, name = "Floor", onclick = true } }, inventory = fridge }
local invPage = { backpacks = { { inventory = main, name = "Main", onclick = true } } }
function getPlayerLoot() return lootPage end
function getPlayerInventory() return invPage end
ISInventoryPage = { GetFloorContainer = function() return floor end }
G.cell.drag = nil
function G.cell:getDrag() return self.drag end

local moved, menus = {}, {}
local hubTabs, hubById, hubOpenId, resets = {}, {}, nil, 0
local interfaceInventory = { id = "inventory", label = "Inventory", create = function() return {} end }
local screen = { content = { x = 100, y = 80, w = 1600, h = 900 }, children = {} }
function screen:addChild(c) c.parent = nil; table.insert(self.children, c) end
function screen:openMenu(x, y, title, actions) menus[#menus + 1] = { title = title, actions = actions } end
ViewpointUI = {
    Legacy = { active = false },
    Inventory = { Actions = {
        move = function(p, items, dest) moved[#moved + 1] = { n = #items, dest = dest } end,
        takeAll = function(p, c) moved[#moved + 1] = { all = c } end,
        storeAll = function(p, dest) moved[#moved + 1] = { store = dest } end,
        itemMenu = function() return { { label = "Inspect", run = function() end } } end,
    } },
    Hub = {
        tabs = hubTabs, byId = hubById,
        register = function(def)
            for i = #hubTabs, 1, -1 do if hubTabs[i].id == def.id then table.remove(hubTabs, i) end end
            hubById[def.id] = def
            table.insert(hubTabs, def)
        end,
        isOpen = function() return hubOpenId ~= nil end,
        open = function(id) hubOpenId = id end,
        close = function() hubOpenId = nil end,
        reset = function() resets = resets + 1 end,
    },
}
hubById.inventory = interfaceInventory
table.insert(hubTabs, interfaceInventory)

dofile(ROOT .. "RVFUI/Core.lua")
dofile(ROOT .. "RVFUI/Theme.lua")
dofile(ROOT .. "RVFUI/Window.lua")
dofile(ROOT .. "RVFUI/HubBridge.lua")
dofile(ROOT .. "RVFUI/Inventory/Panel.lua")

local Model = RVFUI.Inventory.Model
G.same(Model.categoryOf(fridge.list[1]), "food", "Food goes to Food and drink")
G.same(Model.categoryOf(fridge.list[3]), "medical", "Bandage goes to Medical")
G.same(Model.categoryOf(fridge.list[4]), "tools", "a ToolWeapon (hammer) goes to Tools")
G.same(Model.categoryOf(floor.list[1]), "ammo", "an unknown category that holds rounds goes to Ammo and mags")
G.same(Model.categoryOf(gun), "weapons", "Weapon goes to Weapons")
G.same(Model.categoryOf(main.list[2]), "other", "an unknown mod category goes to Other")

local magTags = Model.badges(player, floor.list[1])
G.same(magTags[1] and magTags[1].text, "30/30", "a magazine row shows its rounds")
local bottle = makeItem("Water bottle", "Base.WaterBottle", "Water")
function bottle:getFluidContainer() return { getCapacity = function() return 1 end, getAmount = function() return 0.25 end } end
local _, _, fill = Model.badges(player, bottle)
G.same(fill, 0.25, "a bottle row shows how full it is")
local axe = makeItem("Axe", "Base.Axe", "Weapon", { classes = { HandWeapon = true } })
function axe:getConditionMax() return 10 end
function axe:getCondition() return 2 end
function axe:getMaxDamage() return 2.5 end
function axe:getMaxRange() return 1.2 end
local axeTags, axeCond = Model.badges(player, axe)
G.same(axeCond, 0.2, "a worn tool shows its condition")
G.same(axeTags[1] and axeTags[1].text, "low", "and is marked low")
ISInventoryPane = { isLiteratureRead = function() return false end }
local book = makeItem("Carpentry Vol. 1", "Base.BookCarpentry1", "SkillBook")
function book:IsLiterature() return true end
G.same(Model.badges(player, book)[1].text, "unread", "a book you haven't read is marked unread")
ISInventoryPane = nil
function gun:getMaxDamage() return 2 end
function gun:getMaxRange() return 30 end
G.same(Model.compare(player, axe), "vs M16A2: damage +0.5, range -28.8", "hovering a weapon compares it with the one in your hands")

local groups, counts = Model.collect(player, { { container = fridge } })
G.same(#groups, 3, "two cans stack into one row")
G.same(counts.food, 1, "food count")
local all = Model.filter(groups, "all", "BEA", "name")
G.same(#all, 1, "search is case-blind")

G.same(hubById.inventory.rvfriends, true, "ours answers the I key by default")
G.same(hubById.rvf_inventory, nil, "with no second inventory icon")

modOptions.RVFUI.dict.takeOverInventoryKey.value = true
RVFUI.readOptions()
RVFUI.applyOptions()
G.same(hubById.inventory.rvfriends, true, "with the option on, ours answers the I key")
G.same(hubById.rvf_inventory, nil, "and the extra icon goes away")
modOptions.RVFUI.dict.takeOverInventoryKey.value = false
RVFUI.readOptions()
RVFUI.applyOptions()
G.same(hubById.inventory, interfaceInventory, "turning it off gives Interface its inventory back")
G.same(resets > 0, true, "the hub is rebuilt after a switch")

G.same(RVFUI.options.windowKey, 15, "Tab is the default key")
G.fire("OnKeyPressed", 15)
G.same(RVFUI.windowOpen(), true, "Tab opens our window in isometric view")
G.fire("OnKeyPressed", 15)
G.same(RVFUI.windowOpen(), false, "Tab again closes it")
G.cell.drag = { isMoveableCursor = true }
G.fire("OnKeyPressed", 15)
G.same(RVFUI.windowOpen(), false, "Tab is left to the furniture cursor while it is active")
G.cell.drag = nil
ViewpointUI.Legacy.active = true
G.fire("OnKeyPressed", 15)
G.same(hubOpenId, "rvf_inventory", "in Viewpoint view Tab opens our tab on Interface's hub")
hubOpenId = nil
ViewpointUI.Legacy.active = false

local inst = hubById.rvf_inventory.create(screen)
local panel = inst.panel
G.same(panel.rvf.host, "hub", "the hub panel knows its host")
G.same(panel.rvf.openAmount, nil, "without Interface's amount picker, ours is used")
do
    local amountAt
    screen.openAmount = function(_, x, y, spec) amountAt = spec end
    local other = hubById.rvf_inventory.create(screen).panel
    other.rvf.openAmount(5, 5, { max = 3 })
    G.same(amountAt and amountAt.max, 3, "with it, a hub panel can ask through Interface's screen")
    screen.openAmount = nil
end
inst:layout(100, 80, 1600, 900)
inst:open({ containers = { floor } })
G.same(panel.sides.near.focus, floor, "quick loot's container is picked on open")
G.same(panel.searchBox ~= nil and panel.searchBox.parent == nil, true, "the search box is a child of Interface's screen")
G.drawn = ""
panel:prerender()
G.same(G.drawn:find("Ammo and mags  1", 1, true) ~= nil, true, "category tabs show counts")
G.same(G.drawn:find("21.0 / 24.0", 1, true) ~= nil, true, "your weight is shown")

panel:prerender()
G.same(panel.avatar ~= nil and panel.avatar.character == player, true, "your character stands in the middle")
G.same(panel.avatar.visible, true, "and shows on a wide screen")
G.same(G.drawn:find("|Cap", 1, true) ~= nil and G.drawn:find("|Combat jacket", 1, true) ~= nil, true, "worn clothes fill the gear slots")
G.same(G.drawn:find("|M16A2", 1, true) ~= nil, true, "the held gun fills the right hand slot")
G.same(G.drawn:find("|Left hand", 1, true) ~= nil, true, "the off hand has its own slot")
local headSlot
for _, slot in ipairs(RVFUI.Inventory.Gear.slots) do if slot.id == "head" then headSlot = slot end end
G.same(panel:gearLine(headSlot), "Head and neck: Cap   (drag it to a bag to take it off)", "hovering a slot lists what you wear there")
do
    local Gear = RVFUI.Inventory.Gear
    local watch = makeItem("Wrist watch", "Base.WristWatch_Left_DigitalBlack", "Accessory", { classes = { Clothing = true } })
    local robe = makeItem("Elven battle robe", "RVFBody.ElvenRobe", "Clothing", { classes = { Clothing = true } })
    local face = makeItem("Face", "RVFCreator.Face", "Clothing", { classes = { Clothing = true } })
    function face:isHidden() return true end
    local wound = makeItem("Wound", "Base.ZedDmg", "Clothing", { classes = { Clothing = true } })
    ItemBodyLocation.LEFT_WRIST, ItemBodyLocation.ZED_DMG = "left_wrist", "zed_dmg"
    local getWorn = player.getWornItems
    function player:getWornItems()
        local worn = { { loc = "hat", item = cap }, { loc = "left_wrist", item = watch }, { loc = "rvfbody:robe", item = robe },
            { loc = "rvfcreator:facebase", item = face }, { loc = "zed_dmg", item = wound } }
        for _, w in ipairs(worn) do
            function w:getLocation() return self.loc end
            function w:getItem() return self.item end
        end
        return G.list(worn)
    end
    local gear, layers = Gear.read(player)
    G.same(gear.hands, watch, "a watch shows in the Hands slot")
    G.same(#layers.other .. " " .. tostring(gear.other and gear.other:getDisplayName()), "1 Elven battle robe",
        "anything worn on a place no slot names (a mod's robe) shows under Other, so nothing worn is hidden")
    player.getWornItems = getWorn
    ItemBodyLocation.LEFT_WRIST, ItemBodyLocation.ZED_DMG = nil, nil
end
local heads = {}
for _, h in ipairs(panel.hits) do if h.kind == "head" then heads[#heads + 1] = h.data.entry.title end end
G.same(table.concat(heads, ","), "Fridge,Floor,Main,Pouch", "every container and bag is open at once")
local rowHit
for _, h in ipairs(panel.hits) do if h.kind == "row" and h.data.side == "near" and h.data.group.name == "Canned beans" then rowHit = h end end
G.same(rowHit ~= nil, true, "the beans row is drawn")
G.ctrl = true
panel:onMouseDown(rowHit.x + 60, rowHit.y + 2)
panel:onMouseUp(rowHit.x + 60, rowHit.y + 2)
G.ctrl = false
G.same(#moved, 1, "Ctrl+click moves")
G.same(moved[1].n, 2, "the whole stack")
G.same(moved[1].dest, main, "into your main inventory")

G.same(panel:onRightMouseUp(rowHit.x + 60, rowHit.y + 2), false, "the panel leaves the right-click release to Interface's screen")
G.same(#menus, 0, "so the screen does not wipe a menu the panel opened")
G.same(inst.rightClick(inst, panel:getX() + rowHit.x + 60, panel:getY() + rowHit.y + 2), true, "the screen's rightClick reaches the row")
G.same(#menus, 1, "right-click opens exactly one Interface menu in the hub")
G.same(menus[1].actions[1].label, "Take (2)", "our quick move comes first")
G.same(menus[1].actions[#menus[1].actions].label, "Inspect", "the game's actions follow")

screen.popup = {}
G.same(panel:onMouseDown(1, 1), false, "clicks go to Interface while its menu is open")
screen.popup = nil

for _, h in ipairs(panel.hits) do
    if h.kind == "tab" and h.data == "starred" then panel:onMouseDown(h.x + 1, h.y + 1) end
end
G.same(#panel.sides.you.rows, 1, "Starred shows the starred gun")
G.same(#panel.sides.near.rows, 0, "and nothing nearby")

panel.category = "all"
panel:rebuild(false)
local you = panel.sides.you.entries
G.same(you[#you].container, pouch, "a bag inside your inventory gets its own section")
G.same(you[#you].depth, 1, "marked one level in")

moved = {}
panel:prerender()
for _, h in ipairs(panel.hits) do if h.kind == "row" and h.data.side == "near" and h.data.group.name == "Canned beans" then rowHit = h end end
panel:onMouseDown(rowHit.x + 60, rowHit.y + 2)
local r = panel.sides.you.listRect
G.mouseX, G.mouseY = r.x + 20, r.y + 20
panel:onMouseMove(1, 1)
panel:onMouseUp(r.x + 20, r.y + 20)
G.same(#moved, 1, "dragging a row onto your column moves it")
G.same(moved[1] and moved[1].dest, main, "into your main inventory")

local pouchHead
panel:prerender()
for _, h in ipairs(panel.hits) do if h.kind == "head" and h.data.entry.container == pouch then pouchHead = h end end
panel:onMouseDown(rowHit.x + 60, rowHit.y + 2)
G.mouseX, G.mouseY = pouchHead.x + 2, pouchHead.y + 2
panel:onMouseMove(1, 1)
panel:onMouseUp(pouchHead.x + 2, pouchHead.y + 2)
G.same(moved[2] and moved[2].dest, pouch, "dropping on a bag's title puts it in that bag")

local worn = {}
ISInventoryPaneContextMenu = { wearItem = function(item) worn[#worn + 1] = item end }
local figureHit
for _, h in ipairs(panel.hits) do if h.kind == "figure" then figureHit = h end end
local hatHit
local hat = makeItem("Beanie", "Base.Hat_Beanie", "Clothing", { classes = { Clothing = true } })
hat.container = fridge
table.insert(fridge.list, hat)
panel:rebuild(false)
panel:prerender()
for _, h in ipairs(panel.hits) do if h.kind == "row" and h.data.group.name == "Beanie" then hatHit = h end end
panel:onMouseDown(hatHit.x + 60, hatHit.y + 2)
G.mouseX, G.mouseY = figureHit.x + 5, figureHit.y + 5
panel:onMouseMove(1, 1)
panel:onMouseUp(figureHit.x + 5, figureHit.y + 5)
G.same(worn[1], hat, "dropping clothing on your character wears it")
table.remove(fridge.list)
panel:rebuild(false)

panel:onMouseDown(figureHit.x + 5, figureHit.y + 5)
G.mouseX = figureHit.x + 60
panel:onMouseMove(1, 0)
panel:onMouseUp(figureHit.x + 60, figureHit.y + 5)
G.same(panel.avatar.dir, 1, "dragging across your character turns it")

local fridgeHead
panel:prerender()
for _, h in ipairs(panel.hits) do if h.kind == "head" and h.data.entry.container == fridge then fridgeHead = h end end
panel:onMouseDown(fridgeHead.x + 2, fridgeHead.y + 2)
local fridgeRows = 0
for _, line in ipairs(panel.sides.near.lines) do if line.group and line.entry.container == fridge then fridgeRows = fridgeRows + 1 end end
G.same(fridgeRows, 0, "clicking a title folds that container")
panel:onMouseDown(fridgeHead.x + 2, fridgeHead.y + 2)

moved = {}
panel:rebuild(false)
panel:prerender()
local nearList = panel.sides.near.listRect
local nearRows = #panel.sides.near.rows
G.mouseX, G.mouseY = nearList.x + 30, nearList.y + nearList.h - 2
panel:onMouseDown(G.mouseX, G.mouseY)
G.mouseY = nearList.y + 1
panel:onMouseMove(0, -1)
G.same(panel:selectionCount("near"), nearRows, "dragging from empty space boxes every row it crosses")
panel:onMouseUp(G.mouseX, G.mouseY)
G.drawn = ""
panel:prerender()
local moveHit
for _, h in ipairs(panel.hits) do if h.kind == "selMove" then moveHit = h end end
G.same(moveHit ~= nil and moveHit.data == "near", true, "a picked group gets an action bar")
G.same(G.drawn:find("items  ", 1, true) ~= nil, true, "the bar shows how many items and their weight")
local pickedItems = #panel:selectedItems("near")
panel:onMouseDown(moveHit.x + 2, moveHit.y + 2)
panel:onMouseUp(moveHit.x + 2, moveHit.y + 2)
G.same(moved[1] and moved[1].n, pickedItems, "Take on the bar moves the whole group at once")
G.same(moved[1] and moved[1].dest, main, "into your main inventory")
G.same(panel:selectionCount("near"), 0, "and clears the pick")

panel:prerender()
local rowsNear = {}
for _, h in ipairs(panel.hits) do if h.kind == "row" and h.data.side == "near" then rowsNear[#rowsNear + 1] = h end end
G.shift = true
for i = 1, 2 do
    panel:onMouseDown(rowsNear[i].x + 60, rowsNear[i].y + 2)
    panel:onMouseUp(rowsNear[i].x + 60, rowsNear[i].y + 2)
end
G.shift = false
G.same(panel:selectionCount("near"), 2, "Shift+click adds rows one at a time")
G.mouseX, G.mouseY = rowsNear[1].x + 60, rowsNear[1].y + 2
panel:onMouseDown(G.mouseX, G.mouseY)
G.same(panel.drag.groups, 2, "dragging a picked row carries the whole pick")
G.same(#panel.drag.items, #panel:selectedItems("near"), "with every item in it")
panel:onMouseUp(G.mouseX, G.mouseY)

local youList = panel.sides.you.listRect
G.mouseX, G.mouseY = youList.x + 5, youList.y + 5
G.same(inst.consumes[Keyboard.KEY_A], false, "A alone is left to the game")
G.ctrl = true
G.same(inst.consumes[Keyboard.KEY_A], true, "Ctrl+A is kept from the game on the hub")
inst:keyPressed(Keyboard.KEY_A)
G.ctrl = false
G.same(panel:selectionCount("you"), #panel.sides.you.rows, "Ctrl+A picks every row in the column under the mouse")
G.same(panel:selectionCount("near"), 0, "and drops the pick in the other column")
panel.sides.you.selected = {}

moved = {}
G.same(inst.consumes[Keyboard.KEY_W], false, "movement keys still reach the game")
inst:keyPressed(Keyboard.KEY_R)
G.same(moved[1] and moved[1].all ~= nil, true, "R takes all")
inst:keyPressed(Keyboard.KEY_T)
G.same(moved[2] and moved[2].store ~= nil, true, "T puts loose items away")
panel.searchBox.isFocused = function() return true end
G.same(inst.consumes[Keyboard.KEY_R], false, "keys type into the search box while it has focus")
panel.searchBox.isFocused = nil

panel:prerender()
local pouchRow
for _, h in ipairs(panel.hits) do if h.kind == "head" and h.data.entry.container == pouch then pouchRow = h end end
G.mouseX, G.mouseY = pouchRow.x + 2, pouchRow.y + 2
inst:keyPressed(Keyboard.KEY_PERIOD)
G.same(panel.lootBag, pouch, ". over a bag makes it the loot bag")
G.same(panel:destinationFor("near"), pouch, "what you take goes into it")
G.drawn = ""
panel:prerender()
G.same(G.drawn:find("|loot bag", 1, true) ~= nil, true, "its title says loot bag")
inst:keyPressed(Keyboard.KEY_PERIOD)
G.same(panel:destinationFor("near"), main, ". again goes back to your main inventory")

local loose = makeItem("Canned beans", "Base.CannedBeans", "Food")
function loose:isEquipped() return false end
function loose:isFavorite() return false end
function loose:isHidden() return false end
table.insert(main.list, loose)
moved = {}
local moves = RVFUI.Inventory.Moves
local saveLoose = moves.looseItems
moves.looseItems = function() return { loose } end
inst:keyPressed(Keyboard.KEY_Q)
moves.looseItems = saveLoose
table.remove(main.list)
G.same(moved[1] and moved[1].dest, fridge, "Q stacks loose items into the nearby container that already has that kind")

moved = {}
panel:prerender()
for _, h in ipairs(panel.hits) do if h.kind == "row" and h.data.side == "near" and h.data.group.name == "Canned beans" then rowHit = h end end
if rowHit and #rowHit.data.group.items > 1 then
    G.ctrl = true
    panel:onMouseDown(rowHit.x + 60, rowHit.y + 2)
    G.ctrl = false
    G.mouseX, G.mouseY = pouchRow.x + 2, pouchRow.y + 2
    panel:onMouseMove(1, 1)
    panel:onMouseUp(pouchRow.x + 2, pouchRow.y + 2)
    G.same(panel.amount ~= nil and panel.amount.dest, pouch, "Ctrl+drag asks how many before it moves")
    panel.amount = nil
end
G.drawn = ""
panel:prerender()
G.same(G.drawn:find("|Looking at Floor", 1, true) ~= nil, true, "a line says what you're looking at")

panel.view = "grid"
panel:rebuild(false)
G.drawn = ""
panel:prerender()
local tiles, tileTop = 0, {}
for _, h in ipairs(panel.hits) do
    if h.kind == "row" and h.data.side == "near" and h.data.entry.container == fridge then
        tiles = tiles + 1
        tileTop[h.y] = true
    end
end
local tileRows = 0
for _ in pairs(tileTop) do tileRows = tileRows + 1 end
G.same(tiles, 3, "grid view shows one tile per stack")
G.same(tileRows, 1, "side by side")
G.same(G.drawn:find("|View: grid", 1, true) ~= nil, true, "the view button says which view is on")
local gl = panel.sides.near.listRect
G.mouseX, G.mouseY = gl.x + gl.w - 2, gl.y + gl.h - 2
panel:onMouseDown(G.mouseX, G.mouseY)
G.mouseX, G.mouseY = gl.x + 1, gl.y + 1
panel:onMouseMove(-1, -1)
panel:onMouseUp(G.mouseX, G.mouseY)
G.same(panel:selectionCount("near"), #panel.sides.near.rows, "boxing tiles picks them too")
panel.sides.near.selected = {}
panel.view = "list"

local narrow = RVFUI.Inventory.Panel:new(0, 0, 700, 600, player)
narrow.rvf = panel.rvf
narrow:onShow()
narrow:prerender()
G.same(narrow.avatar.visible, false, "a narrow window leaves the character out")
local attachedTo
local knife = makeItem("Knife", "Base.Knife", "Weapon")
function knife:getAttachmentType() return "Knife" end
local fakeBar = { attachedItems = {}, availableSlot = { [2] = { def = { attachments = { Knife = "Belt Left" } } } } }
function fakeBar:canBeAttached(slot, item) return slot.def.attachments[item:getAttachmentType()] ~= nil end
function fakeBar:attachItem(item, slot, index) attachedTo = { item = item, slot = slot, index = index } end
G.same(RVFUI.Inventory.Gear.attach(fakeBar, 2, { knife }), true, "an item that fits goes on the hotbar slot")
G.same(attachedTo and attachedTo.slot, "Belt Left", "through the game's own attach step")
G.same(RVFUI.Inventory.Gear.attach(fakeBar, 3, { knife }), false, "a slot you don't have takes nothing")

moved = {}
panel:openAmount("near", rowHit.data.group)
G.same(panel.amount.n, 1, "the amount picker starts at half the stack")
panel:onMouseWheel(-1)
panel:prerender()
for _, h in ipairs(panel.hits) do if h.kind == "amountOk" then panel:onMouseDown(h.x + 1, h.y + 1) end end
G.same(moved[1] and moved[1].n, 2, "and moves as many as picked")
G.same(panel.amount, nil, "then closes")
G.same(panel:consumesKey(Keyboard.KEY_ESCAPE), false, "Esc is not the inventory's while no amount is asked")
panel:openAmount("near", rowHit.data.group)
G.same(select(4, panel:amountRect()) >= panel.fontH * 3 + 70, true, "the amount box grows with the text size")
G.same(panel:consumesKey(Keyboard.KEY_ESCAPE) and panel:keyPressed(Keyboard.KEY_ESCAPE), true, "while it is asked, Esc belongs to the amount box")
G.same(panel.amount, nil, "and drops it without moving anything")
moved = {}
panel:openAmount("near", rowHit.data.group)
panel:keyPressed(Keyboard.KEY_RETURN)
G.same(moved[1] and moved[1].n, 1, "Enter moves the amount shown")
moved = {}
do
    local asked
    panel.rvf.openAmount = function(x, y, spec) asked = spec end
    panel:openAmount("near", rowHit.data.group)
    G.same(panel.amount == nil and asked ~= nil and asked.max, 2, "on the hub, Interface's own amount picker asks, so Esc and typed numbers work as in its inventory")
    asked.onConfirm(2)
    G.same(moved[1] and moved[1].n, 2, "and its answer moves that many")
    panel.rvf.openAmount = nil
end
moved = {}

local function makeSymbol(t)
    local sym = t
    function sym:isUserDefined() return self.user ~= false end
    function sym:isText() return self.textValue ~= nil end
    function sym:isTexture() return self.id ~= nil end
    function sym:getUntranslatedText() return self.textValue end
    function sym:getTranslatedText() return self.textValue end
    function sym:getSymbolID() return self.id end
    function sym:getAuthor() return self.author end
    function sym:isAuthorLocalPlayer() return self.author == "me" end
    function sym:isShared() return self.shared == true end
    function sym:getWorldX() return self.x end
    function sym:getWorldY() return self.y end
    function sym:getRed() return 0 end
    function sym:getGreen() return 0 end
    function sym:getBlue() return 0 end
    return sym
end
local symbols = {
    makeSymbol({ textValue = "Water<br>tower", author = "me", x = 1000, y = 900 }),
    makeSymbol({ id = "DollarSign", author = "Jordan", shared = true, x = 1000, y = 3100 }),
    makeSymbol({ textValue = "Muldraugh", user = false, x = 0, y = 0 }),
    makeSymbol({ id = "FaceDead", author = "Hidden", shared = true, x = 0, y = 0 }),
}
local symbolsApi = {
    getSymbolCount = function() return #symbols end,
    getSymbolByIndex = function(_, i) return symbols[i + 1] end,
    isAuthorHidden = function(_, name) return name == "Hidden" end,
}
MapItem = { getSingleton = function() return {} end }
UIWorldMap = { new = function() return { getAPIv3 = function() return {
    setMapItem = function() end,
    getSymbolsAPIv2 = function() return symbolsApi end,
} end } end }
MapSymbolDefinitions = { getInstance = function() return { getSymbolById = function(_, id)
    return { getTexturePath = function() return "media/ui/LootableMaps/map_" .. id:lower() .. ".png" end }
end } end }
local centered
ISWorldMap = {
    IsAllowed = function() return true end,
    ToggleWorldMap = function()
        ISWorldMap_instance = { isVisible = function() return true end, mapAPI = {
            centerOn = function(_, x, y) centered = { x, y } end,
            setZoom = function() end,
            getSymbolsAPIv2 = function() return symbolsApi end,
        } }
    end,
}
function player:getX() return 1000 end
function player:getY() return 1000 end
dofile(ROOT .. "RVFUI/MapNotes.lua")
local Notes = RVFUI.MapNotes
G.same(Notes.gridShown(), false, "without the MGRS mod no grid is drawn anywhere, so none is named")
G.same(Notes.collect(player)[2].grid, nil, "and notes carry no grid reference")
SandboxVars = { MGRS = { style = 1 } }
G.same(Notes.gridShown(), true, "with the MGRS mod on, its grid is on the maps")
local notes = Notes.collect(player)
SandboxVars = nil
G.same(#notes, 2, "map notes skip the map's own place names and hidden authors")
G.same(notes[1].label, "Water tower", "a note's line breaks become spaces")
G.same(notes[2].label, "Dollar Sign", "a symbol is named after its picture")
G.same(notes[1].heading, "N", "a note to the north reads N")
G.same(Notes.distanceText(notes[2].distance), "2.1 km", "distance in km past 1000 m")
G.same(notes[1].color.r > 0.2, true, "a black note is lightened to read on the dark panel")
local mine, c = Notes.filter(notes, "mine", "", "nearest")
G.same(#mine, 1, "Mine shows only your notes")
G.same(c.others, 1, "and counts the shared one")
G.same(#Notes.filter(notes, "all", "jordan", "nearest"), 1, "search matches the author")
G.same(Notes.gridRef(1000, 900), "D4 95", "a grid reference names the map square, then tenths across and down")
G.same(Notes.gridRef(7000, 300, 2) .. "|" .. Notes.gridRef(7000, 300, 3), "28-2 31|AB-B 31", "and follows the MGRS mod's other styles")
SandboxVars = { MGRS = { style = 2 } }
G.same(Notes.gridRef(1000, 900), "4-4 95", "the server's MGRS style is used when that mod is on")
SandboxVars = nil
G.same(notes[2].grid, "D13 91", "every note carries its grid reference")
G.same(#Notes.filter(notes, "all", "d13", "nearest"), 1, "typing a grid square finds the notes in it")
do
    local more = { notes[1], notes[2], { mine = false, author = "Alex", lower = "camp", gridLower = "a1 00", distance = 5 } }
    G.same(table.concat(Notes.authors(more), ","), "Alex,Jordan", "other authors are listed by name")
    G.same(#Notes.filter(more, "others", "", "nearest", "Alex"), 1, "From others can narrow to one author")
    G.same(#Notes.filter(more, "all", "", "nearest", "Alex"), 3, "the author pick only applies to From others")
    G.same(tostring(Notes.nextAuthor({ "Alex", "Jordan" }, nil)) .. tostring(Notes.nextAuthor({ "Alex", "Jordan" }, "Alex")) .. tostring(Notes.nextAuthor({ "Alex", "Jordan" }, "Jordan")), "AlexJordannil", "the author button steps through them and back to anyone")
end
hubOpenId = "rvf_mapnotes"
local mp = Notes.Panel:new(0, 0, 800, 600, player)
mp.rvf = { host = "hub", addControl = function() end, placeControl = function() end }
mp:onShow()
G.drawn = ""
mp:render()
G.same(G.drawn:find("grid", 1, true), nil, "without the MGRS mod the Map notes tab names no grid")
SandboxVars = { MGRS = { style = 1 } }
mp:rebuild()
G.drawn = ""
mp:render()
G.same(G.drawn:find("You are in grid ", 1, true) ~= nil and G.drawn:find("grid D13 91", 1, true) ~= nil, true, "with it, the tab says which grid you are in and each note's grid")
SandboxVars = nil
mp:rebuild()
for _, h in ipairs(mp.hits) do if h.kind == "row" and h.data.label == "Dollar Sign" then mp:onMouseDown(h.x + 1, h.y + 1) end end
G.same(centered and centered[2], 3100, "clicking a note opens the map on it")
do
    local rows = mp.rows
    local many = {}
    for i = 1, 60 do many[i] = rows[1] end
    mp.rows = many
    mp:render()
    local bar = mp.bar
    G.same(bar ~= nil and bar.content > bar.h, true, "a long list of notes gets a scrollbar")
    local ty = RVFUI.Scroll.thumb(bar)
    mp:onMouseDown(bar.x + 2, bar.y + ty + 2)
    G.same(mp.barGrab ~= nil, true, "the thumb can be grabbed")
    local oldMY = mp.getMouseY
    mp.getMouseY = function() return bar.y + ty + 2 + 40 end
    mp:onMouseMove(0, 40)
    G.same(mp.scroll > 0, true, "and dragged to scroll the list")
    mp:onMouseUp(0, 0)
    G.same(mp.barGrab, nil, "and let go")
    mp.getMouseY = oldMY
    mp.rows, mp.scroll = rows, 0
end
G.same(hubOpenId, nil, "after closing the hub")
G.same(ViewpointUI.Hub.byId.rvf_mapnotes ~= nil, true, "the Map notes tab is on the hub")

CharacterStat = { HUNGER = "h", THIRST = "t", FATIGUE = "f", ENDURANCE = "e" }
MoodleType = { BLEEDING = "bleed", HUNGRY = "hungry", FOOD_EATEN = "fed" }
local levels = { bleed = 2, hungry = 1, fed = 1 }
function player:getStats() return { get = function(_, k) return ({ h = 0.42, t = 0.29, f = 0.6, e = 0.9 })[k] end } end
function player:getBodyDamage() return { getHealth = function() return 86.4 end } end
function player:getMoodles() return {
    getMoodleLevel = function(_, t) return levels[t] or 0 end,
    getGoodBadNeutral = function(_, t) return t == "fed" and 1 or 2 end,
    getMoodleDisplayString = function(_, t) return ({ bleed = "Bleeding", hungry = "Hungry", fed = "Well fed" })[t] end,
    getMoodleDescriptionString = function(_, t) return "Line one<br>line two" end,
} end
local elfMoodle = { name = "ElfSight", visible = true }
function elfMoodle:getGoodBadNeutral() return 1 end
function elfMoodle:getLevel() return 3 end
function elfMoodle:getTitle() return "Elf sight" end
function elfMoodle:getDescription() return "See far" end
function elfMoodle:getIsVisible() return self.visible end
function elfMoodle:setVisible(v) self.visible = v end
MF = { MoodlesStorage = { [0] = { ElfSight = elfMoodle } } }
local gameMoodles = { shown = true }
function gameMoodles:isVisible() return self.shown end
function gameMoodles:setVisible(v) self.shown = v end
UIManager = { getMoodleUI = function() return gameMoodles end }
dofile(ROOT .. "RVFUI/HUD.lua")
local HUD = RVFUI.HUD
G.same(HUD.clockText(19.75, false), "7:45 PM", "12 hour clock")
G.same(HUD.clockText(0.25, true), "00:15", "24 hour clock")
local cards = HUD.readMoodles(player, 0)
G.same(#cards, 4, "game moodles and Moodle Framework moodles in one list")
G.same(cards[1].title, "Bleeding", "bad moodles first, highest level first")
G.same(cards[1].text, "Line one", "a card shows the first line of the description")
G.same(cards[#cards].good, true, "good moodles last")
G.same(cards[1].icon, "media/ui/Moodles/48/Status_Bleeding.png", "a game moodle carries the game's own icon")
G.same(#cards[1].lines, 2, "the full description is kept for the hover card")
local hp0 = HUD.Panel:new(0)
hp0.cards = cards
local rx, ry, rw, rh = hp0:rowRect(2)
G.mouseX, G.mouseY = rx + 5, ry + 5
G.same(hp0:hovered(), 2, "pointing at a moodle row picks it")
G.drawn = ""
hp0:render()
G.same(G.drawn:find("Line one|line two", 1, true) ~= nil and G.drawn:find("(level", 1, true) ~= nil, true, "and opens its card with the whole description")
G.mouseX, G.mouseY = 0, 0
HUD.hideGameMoodles(0, true)
G.same(gameMoodles.shown, false, "the game's moodle column is hidden")
G.same(elfMoodle.visible, false, "and the mod moodles that are now on cards")
HUD.giveBackCustomMoodles()
G.same(elfMoodle.visible, true, "switching cards off gives the mod moodles back")

local function enumStat(id, hi) return { id = id, getMinimumValue = function() return 0 end, getMaximumValue = function() return hi end } end
CharacterStat = { HUNGER = enumStat("h", 1), THIRST = enumStat("t", 1), FATIGUE = enumStat("f", 1), ENDURANCE = enumStat("e", 1),
    PAIN = enumStat("pain", 100), PANIC = enumStat("panic", 100), TEMPERATURE = enumStat("temp", 1), STRESS = enumStat("stress", 1) }
local statValues = { h = 0.42, t = 0.29, f = 0.6, e = 0.9, pain = 80, panic = 5, temp = 39.4, stress = 0.1 }
function player:getStats() return {
    get = function(_, k) return statValues[k.id] end,
    getNicotineStress = function() return 0.05 end,
} end
function player:getBodyDamage() return {
    getHealth = function() return 86.4 end,
    getApparentInfectionLevel = function() return 0 end,
    getColdStrength = function() return 0 end,
} end
RVFBody = { BLOOD_FULL = 5000, Client = { get = function() return { blood = { ml = 3000 } } end } }
function RVFBody.bloodPct(rec) return rec.blood.ml / 5000 end
local files = {}
function getModStorage()
    return {
        writer = function(_, name)
            files[name] = {}
            return { writeln = function(_, l) table.insert(files[name], l) end, close = function() end }
        end,
        reader = function(_, name)
            local lines, i = files[name], 0
            if not lines then return nil end
            return { readLine = function() i = i + 1; return lines[i] end, close = function() end }
        end,
    }
end
function getGameTime() return { getTimeOfDay = function() return 13.5 end } end
dofile(ROOT .. "RVFUI/Status.lua")
local Status = RVFUI.Status
local rows = Status.read(player, Status.settings)
local byId = {}
for _, r in ipairs(rows) do byId[r.stat.id] = r end
G.same(byId.health.text, "86", "status reads the body's health")
G.same(math.floor(byId.food.fill * 100 + 0.5), 58, "food is the opposite of hunger")
G.same(byId.load.text, "21.0/24", "load shows carried weight against the limit")
G.same(byId.load.level, "warn", "a load at 88% of the limit is a warning")
G.same(byId.pain.level, "alarm", "pain 80 of 100 is an alarm")
G.same(byId.temperature.text, "39.4C", "body temperature in degrees")
G.same(byId.temperature.level, "alarm", "a 39.4 fever is an alarm")
G.same(byId.blood.text, "3000 ml", "RVF Body blood sits with the other stats")
G.same(byId.panic, nil, "a stat that is fine stays hidden")
G.same(byId.food.level .. " " .. byId.water.level .. " " .. byId.energy.level, "warn warn watch",
    "hunger 0.42, thirst 0.29 and tiredness 0.6 get the levels of the game's own moodles (Hungry, Thirsty, Drowsy)")
G.same(Status.level(0.10, Status.byId.panic.moodle) .. " " .. Status.level(0.05, Status.byId.panic.moodle), "watch fine",
    "panic shows from 6 of 100, where the game's first panic moodle starts")
G.same(Status.level(0.80, Status.byId.pain.moodle), "alarm", "pain is an alarm from 50, the game's Severe Pain")
G.same(byId.stamina ~= nil, true, "the core stats always show")
Status.settings.hideFine = false
byId = {}
for _, r in ipairs(Status.read(player, Status.settings)) do byId[r.stat.id] = r end
G.same(byId.panic ~= nil, true, "fine stats show when hiding is off")
G.same(byId.boredom, nil, "a stat switched off stays off")

local sp = Status.Panel:new(0)
sp:read()
G.same(sp.clock, nil, "the status panel shows no time while the game's clock is hidden (no watch or clock worn)")
local watchOn = true
UIManager.getClock = function() return { isVisible = function() return watchOn end } end
sp:read()
G.same(sp.clock, "1:30 PM", "with one worn it shows the time like the game's clock")
watchOn = false
sp:read()
G.same(sp.clock, nil, "and drops it when the watch comes off")
watchOn = true
sp:prerender()
local bw, bh = sp:size()
Status.settings.layout = "rings"
sp:read()
local rw = sp:size()
Status.settings.layout = "strip"
sp:read()
local tw, th = sp:size()
G.same(th < bh, true, "the strip is shorter than the bars")
G.same(tw > rw, true, "and wider than the rings")
for _, l in ipairs(Status.layouts) do Status.settings.layout = l; sp:render() end
sp:setX(40)
sp:setY(40)
function getMouseX() return 300 end
function getMouseY() return 200 end
G.same(sp:onMouseDown(10, 5), true, "dragging the panel starts a move")
sp:onMouseMove()
sp:onMouseUp()
G.same(Status.settings.x, 290, "the panel follows the mouse")
G.same(files.RVFUI_status_txt == nil and files["RVFUI_status.txt"] ~= nil, true, "the position is saved")
Status.settings = Status.defaults()
Status.load()
G.same(Status.settings.y, 195, "and read back")
G.same(Status.settings.layout, "strip", "with the layout")
G.same(Status.settings.shown.panic, true, "and the chosen stats")

local function fakeMenu()
    local m = { options = {} }
    function m:addOption(name, _, fn) local o = { name = name, fn = fn }; table.insert(self.options, o); return o end
    function m:getNew() return fakeMenu() end
    function m:addSubMenu(o, sub) o.sub = sub end
    return m
end
local menu = fakeMenu()
Status.fillMenu(menu)
G.same(menu.options[1].name, "Layout", "right-click offers the layouts")
menu.options[1].sub.options[1].fn()
G.same(Status.settings.layout, "bars", "picking Bars switches the layout")
for _, o in ipairs(menu.options[2].sub.options) do if o.name:find("Boredom") then o.fn() end end
G.same(Status.settings.shown.boredom, true, "the Stats list switches a stat on")

local function makePerk(id, name, parent)
    local pk = { id = id, name = name, parent = parent }
    function pk:getType() return self.id end
    function pk:getName() return self.name end
    function pk:getParent() return self.parent end
    function pk:getTotalXpForLevel(l) return l * 100 end
    function pk:getXpForLevel(l) return 100 end
    for i = 1, 10 do pk["getXp" .. i] = function() return 100 end end
    return pk
end
local crafting = { getName = function() return "Crafting" end }
Perks = { None = "none" }
local perkList = { makePerk("None", "None", nil), makePerk("Carpentry", "Carpentry", crafting), makePerk("Cooking", "Cooking", crafting) }
function Perks.getMaxIndex() return #perkList end
function Perks.fromIndex(i) return i end
PerkFactory = { getPerk = function(i) return perkList[i + 1] end }
local xpTotals = { Carpentry = 250, Cooking = 40 }
local xpObj = {
    getXP = function(_, pk) return xpTotals[pk.id] end,
    getMultiplier = function(_, t) return t == "Carpentry" and 3 or 0 end,
    getPerkBoost = function(_, t) return t == "Carpentry" and 1 or 0 end,
}
function player:getXp() return xpObj end
function player:getPerkLevel(pk) return math.floor((xpTotals[pk.id] or 0) / 100) end
RVFBody.levelNeed = function() return 500 end
RVFBody.heritages = { elf = { maxLevel = 10 } }
local elfRec = { heritage = "elf", genes = { level = 2, xp = 10 }, blood = { ml = 3000 } }
RVFBody.Client.get = function() return elfRec end
dofile(ROOT .. "RVFUI/XPFeed.lua")
local XPF = RVFUI.XPFeed
G.same(#XPF.skills(), 2, "the XP feed lists real skills, not their categories")
G.same(XPF.colour("PhysicalCategory") ~= XPF.colour("none") and XPF.colour("FarmingCategory") ~= XPF.colour("none"), true,
    "the 42.23 groups PhysicalCategory (Fitness, Strength, Sneak...) and FarmingCategory (Farming, Husbandry, Butchering) get their own colours")
local lvl, cur, need, fill = XPF.progress(player, perkList[2])
G.same(lvl .. " " .. cur .. "/" .. need, "2 50/100", "level bar shows exact XP into the level")
G.same(XPF.boostText(player, perkList[2]), "XP x3   +75% from traits", "XP multiplier and trait boost")
local xf = XPF.Panel:new(0)
xf:tick(1000)
G.same(#xf.drops, 0, "the first read only takes a snapshot")
G.same(xf:getIsVisible(), false, "nothing shows before any XP")
xpTotals.Carpentry = 312.5
elfRec.genes.xp = 14
xf.nextPoll = 0
xf:tick(2000)
G.same(#xf.drops, 3, "carpentry gain, its level-up and the genetics gain")
G.same(XPF.dropText(xf.drops[1]), "+63 Carpentry", "a gain floats up with the amount")
G.same(XPF.dropText(xf.drops[2]), "Carpentry level 3!", "a level-up gets its own line")
G.same(xf.drops[2].born - xf.drops[1].born, 200, "numbers are staggered")
G.same(xf.current, "rvf_genes", "RVF Body genetics sit in the same feed")
G.same(xf:getIsVisible(), true, "the feed shows when XP comes in")
xf.current = "Carpentry"
xf:render()
xf.nextPoll = 0
xf:tick(2000 + 9000)
G.same(xf:getIsVisible(), true, "pinned by default, it stays after XP stops")
G.same(XPF.settings.last, "rvf_genes", "the last skill to gain XP is remembered for the pinned bar")
XPF.settings.autoHide = true
xf.nextPoll = 0
xf:tick(2000 + 9000)
G.same(xf:getIsVisible(), false, "with auto-hide on it hides again when idle")
XPF.settings.autoHide = false
XPF.settings.off.Cooking = true
xpTotals.Cooking = 55
xf.nextPoll = 0
xf:tick(30000)
G.same(#xf.drops, 0, "a skill switched off stays quiet")
local xmenu = fakeMenu()
XPF.fillMenu(xmenu)
local skillsOpt
for _, o in ipairs(xmenu.options) do if o.name == "Skills" then skillsOpt = o end end
G.same(skillsOpt.sub.options[1].name, "Crafting", "skills are grouped by category in the menu")
skillsOpt.sub.options[1].sub.options[2].fn()
G.same(XPF.settings.off.Cooking, nil, "ticking a skill turns it back on")
xmenu.options[1].fn()
G.same(XPF.settings.collapsed, true, "the feed shrinks to a badge")
local saved = XPF.encode(XPF.settings)
G.same(XPF.decode(saved).collapsed, true, "and remembers it")

XPF.settings.locked = true
G.same(XPF.decode(XPF.encode(XPF.settings)).locked, true, "the XP feed remembers being locked")
local before150 = XPF.decode({ "x=2219", "y=736", "autoHide=1", "collapsed=0", "off=" })
G.same(before150.x .. " " .. tostring(before150.autoHide), "2219 false", "a settings file from before 1.5.0 keeps its place, but its hide-when-idle was the old default, not a choice, and is dropped")
G.same(XPF.decode({ "autoHide=1", "opacity=100" }).autoHide, true, "ticked in 1.5.0 or later it was a choice and is kept")
local chosen = XPF.defaults()
chosen.autoHide = true
G.same(XPF.decode(XPF.encode(chosen)).autoHide, true, "and files written from now on say which version wrote them")
XPF.settings.locked = false

HUD.settings = HUD.defaults()
hp0.cards = cards
hp0:place()
G.same(hp0:getX() + hp0:getWidth() < 1920 and hp0:getY() > 0, true, "moodles start at the right edge below the speed buttons")
local fullW = hp0:getWidth()
local mmenu = fakeMenu()
HUD.fillMenu(mmenu)
mmenu.options[1].fn()
hp0:place()
G.same(hp0:getWidth() < fullW, true, "Icons only makes the moodle column narrow")
G.same(HUD.settings.compact, true, "and remembers it")
local lookMenu = mmenu.options[2].sub
G.same(mmenu.options[2].name .. ":" .. lookMenu.options[1].name .. "," .. lookMenu.options[2].name, "Look:Opacity,Size", "the moodle menu has Look with opacity and size")
lookMenu.options[1].sub.options[3].fn()
G.same(HUD.settings.opacity, 70, "picking 70% opacity saves it")
lookMenu.options[2].sub.options[1].fn()
G.same(HUD.settings.size, "small", "and a smaller size")
local Float = RVFUI.Float
local storeFiles = {}
local gameStorage = getModStorage
getModStorage = function()
    return {
        writer = function(_, name)
            local lines = {}
            storeFiles[name] = lines
            return { writeln = function(_, l) lines[#lines + 1] = l end, close = function() end }
        end,
        reader = function(_, name)
            local lines, i = storeFiles[name], 0
            if not lines then return nil end
            return { readLine = function() i = i + 1; return lines[i] end, close = function() end }
        end,
    }
end
Float.writeLines("RVFUI_test.txt", { "a=1", "b=2" })
G.same(storeFiles["RVFUI_test.txt"] and #storeFiles["RVFUI_test.txt"], 2, "settings are written through the game's mod storage")
G.same(Float.pairsOf(Float.readLines("RVFUI_test.txt")).b, "2", "and read back from it")
do
    local legacyReads = 0
    getFileReader = function() legacyReads = legacyReads + 1 end
    G.same(tostring(Float.readLines("RVFUI_missing.txt")) .. legacyReads, "nil0", "a file not written yet reads as nothing, without the old file reader the game logs as deprecated")
    getFileReader = nil
end
getModStorage = gameStorage
G.same(Float.decodeLook(Float.pairsOf(Float.encodeLook(HUD.settings, {})), {}).opacity, 70, "look settings round-trip through the file")
local fp = { isMouseOver = function() return false end }
local look = Float.lookDefaults({}, true)
Float.noteContent(fp, "a", 1000)
for t = 1000, 1100, 10 do Float.updateFade(fp, look, t) end
G.same(fp.fadeAlpha, 1, "a piece is fully shown while its content is new")
for t = 9500, 12000, 20 do Float.updateFade(fp, look, t) end
G.same(math.floor(fp.fadeAlpha * 100 + 0.5), 35, "it fades when nothing changes for a while")
Float.noteContent(fp, "b", 12000)
for t = 12000, 12600, 20 do Float.updateFade(fp, look, t) end
G.same(fp.fadeAlpha, 1, "and comes back when something changes")
fp.isMouseOver = function() return true end
for t = 30000, 30600, 20 do Float.updateFade(fp, look, t) end
G.same(fp.fadeAlpha, 1, "or when the mouse is over it")
local seenAlpha
local Faded = { drawRect = function(self, x, y, w, h, a) seenAlpha = a end }
Float.fadeable(Faded)
Faded.drawRect({ fadeAlpha = 0.5 }, 0, 0, 1, 1, 0.8)
G.same(seenAlpha, 0.4, "drawing on a faded piece multiplies its alpha")
local hpW = hp0:rowWidth()
HUD.settings.size = "large"
G.same(hp0:rowWidth() > hpW, true, "a larger size makes the moodle rows wider")
HUD.settings.size, HUD.settings.opacity = "normal", 100
mmenu.options[3].fn()
G.same(HUD.settings.locked, true, "Lock in place is on the moodle menu")
G.same(hp0:onMouseDown(5, 5), true, "a locked piece swallows the click")
G.same(hp0.moving, nil, "but does not start moving")
HUD.settings.locked = false
hp0:onMouseDown(5, 5)
G.same(hp0.moving ~= nil, true, "unlocked, the moodles drag")
hp0.moving = nil
HUD.settings.x, HUD.settings.y = 400, 300
mmenu.options[4].fn()
G.same(HUD.settings.x .. "," .. HUD.settings.y, "-1,-1", "Reset position puts them back")
HUD.settings.compact = false
local covered = RVFUI.screenCovered
RVFUI.screenCovered = function() return true end
G.drawn = ""
hp0:render()
G.same(G.drawn, "", "moodles are not drawn over the open inventory")
RVFUI.screenCovered = covered

local function makePart(i, flags)
    local bp = { i = i, f = flags or {} }
    for _, m in ipairs({ "bleeding", "bitten", "isInfectedWound", "haveBullet", "haveGlass", "deepWounded", "stitched", "isCut", "scratched", "bandaged" }) do
        bp[m] = function(self) return self.f[m] == true end
    end
    function bp:getFractureTime() return self.f.fracture or 0 end
    function bp:getSplintFactor() return self.f.splint or 0 end
    function bp:getBurnTime() return 0 end
    function bp:getBandageLife() return self.f.life or 1 end
    function bp:getType() return self.i end
    return bp
end
local partsList = {}
for i = 0, 16 do partsList[i + 1] = makePart(i) end
partsList[4] = makePart(3, { bleeding = true, deepWounded = true })
partsList[9] = makePart(8, { scratched = true, bandaged = true })
partsList[12] = makePart(11, { fracture = 30, splint = 2 })
BodyPartType = { getDisplayName = function(t) return ({ [3] = "Right forearm", [8] = "Head", [11] = "Left thigh" })[t] or "?" end }
function player:getBodyDamage() return {
    getHealth = function() return 86.4 end,
    getApparentInfectionLevel = function() return 0 end,
    getColdStrength = function() return 0 end,
    getBodyParts = function() return G.list(partsList) end,
} end
function player:isFemale() return false end
RVFBody.ORGANS = { heart = "pumping", liver = "filtering" }
elfRec.organs = { liver = 40 }
elfRec.slots = {}
function getText(k) return k == "UI_rvfbody_slot_liver" and "Liver" or k end
dofile(ROOT .. "RVFUI/HubBridge.lua")
dofile(ROOT .. "RVFUI/Wounds.lua")
local Wounds = RVFUI.Wounds
local wd = Wounds.read(player)
G.same(wd.care, true, "a bleeding forearm needs care")
G.same(wd.lines[1].name .. ": " .. wd.lines[1].text, "Right forearm: bleeding, deep wound", "the worst open wound comes first")
G.same(wd.parts[3].worst, 1, "the forearm is marked as the worst part")
G.same(wd.parts[8].open, false, "a bandaged scratch counts as treated")
G.same(wd.parts[11].open, false, "a splinted fracture counts as treated")
local liver
for _, l in ipairs(wd.lines) do if l.name == "Liver" then liver = l end end
G.same(liver and liver.text, "bruised 40%", "RVF Body organ bruises are listed with the wounds")
local wp = Wounds.Panel:new(0)
wp:tick(5000)
G.same(wp:getIsVisible(), true, "the outline shows while a wound needs care")
G.figure = {}
wp:render()
local figureScale, sameSpot = G.figure[1] and G.figure[1].scale, true
for _, piece in ipairs(G.figure) do sameSpot = sameSpot and piece.x == G.figure[1].x and piece.y == G.figure[1].y and piece.scale == figureScale end
G.same(#G.figure .. " " .. tostring(sameSpot) .. " " .. tostring(figureScale ~= nil and math.abs(figureScale * 302 - select(2, wp:bodySize())) < 0.001), "19 true true",
    "the body figure is drawn as the game draws it: base, 17 parts and outline at one scale from one corner, each keeping its own place in the picture")
wp.fadeAlpha = 0.5
G.figure = {}
wp:render()
G.same(G.figure[1].a, 0.125, "and it fades with the rest of the panel")
wp.fadeAlpha = nil
partsList[4] = makePart(3, { bleeding = true, deepWounded = true, bandaged = true })
elfRec.organs = {}
wp.nextRead = 0
wp:tick(6000)
G.same(wp:getIsVisible(), false, "and hides once everything is treated")
Wounds.settings.always = true
wp.nextRead = 0
wp:tick(7000)
G.same(wp:getIsVisible(), true, "unless set to keep showing treated wounds")
local withFigure = wp:getWidth()
Wounds.settings.figure = false
wp.nextRead = 0
wp:tick(8000)
G.same(wp:getWidth() < withFigure, true, "without the body figure the wound panel is only the list")
Wounds.settings.figure = true
Wounds.settings.size = "small"
wp.nextRead = 0
wp:tick(9000)
G.same(wp:getWidth() < withFigure, true, "Small size shrinks the wound panel")
Wounds.settings.size = "normal"
do
    local openTab, opened = RVFUI.openTab, nil
    RVFUI.openTab = function(id) opened = id end
    Wounds.settings.locked = true
    wp:onMouseDown(5, 5)
    G.same(opened, "health", "a click on the wound outline opens the Health tab")
    Wounds.settings.locked = nil
    RVFUI.openTab = openTab
end

do
    local function skillOf(perk, level) return { getPerk = function() return perk end, getLevel = function() return level end } end
    local function recipe(name, learn, need, known)
        return { known = known, getTranslationName = function() return name end,
            getAutoLearnAllSkillCount = function() return #learn end, getAutoLearnAllSkill = function(_, i) return learn[i + 1] end,
            getAutoLearnAnySkillCount = function() return 0 end,
            getRequiredSkillCount = function() return #need end, getRequiredSkill = function(_, i) return need[i + 1] end }
    end
    local carpentry = perkList[2]
    local recipes = { recipe("Crate", { skillOf(carpentry, 4) }, {}), recipe("Stool", { skillOf(carpentry, 4) }, {}, true),
        recipe("Bookcase", {}, { skillOf(carpentry, 4) }), recipe("Rain Collector", {}, { skillOf(carpentry, 5) }) }
    local realScripts = getScriptManager
    getScriptManager = function()
        return { getAllCraftRecipes = function() return G.list(recipes) end, getAllBuildableRecipes = function() return G.list({}) end }
    end
    function player:isRecipeKnown(r) return r.known == true end
    dofile(ROOT .. "RVFUI/Skills.lua")
    local Skills = RVFUI.Skills
    G.same(RVFUI.byId.skills ~= nil, true, "Skills has a tab")
    xpTotals.Carpentry, xpTotals.Cooking = 312.5, 0
    local rows = Skills.rows(player, "", Skills.defaults())
    G.same(rows[1].name .. " " .. rows[1].count .. "," .. rows[2].name .. "," .. rows[3].name, "Crafting 2,Carpentry,Cooking", "skills are listed under their category")
    G.same(rows[#rows].genes, true, "RVF Body genetics get a row of their own")
    local trained = Skills.defaults()
    trained.trained = true
    G.same(#Skills.rows(player, "", trained), 4, "Trained only hides skills with no XP")
    G.same(#Skills.rows(player, "cook", Skills.defaults()), 2, "search narrows to matching skills")
    Skills.settings = Skills.defaults()
    Skills.togglePin("Carpentry")
    rows = Skills.rows(player, "", Skills.settings)
    G.same(rows[1].name .. "," .. rows[2].name, "Pinned,Carpentry", "a pinned skill is repeated at the top")
    Skills.settings.folded.Crafting = true
    G.same(#Skills.rows(player, "", Skills.settings), 5, "a folded category shows only its header")
    Skills.settings.folded = {}
    local back = Skills.decode(Skills.encode({ pinned = { Carpentry = true }, goals = { Carpentry = 5 }, trained = true, folded = { Crafting = true } }))
    G.same(tostring(back.pinned.Carpentry) .. back.goals.Carpentry .. tostring(back.trained) .. tostring(back.folded.Crafting), "true5truetrue", "pins, goals and folds are remembered")

    Skills.track = { playMs = 0, lastMs = nil, nextSample = 0, samples = {} }
    local row = rows[2]
    G.same(Skills.pace("Carpentry", row.total), nil, "no pace before any play is measured")
    for t = 0, 120000, 5000 do Skills.sample(player, t, false) end
    G.same(Skills.pace("Carpentry", 312.5), 0, "no gain reads as a pace of zero")
    Skills.sample(player, 125000, true)
    G.same(Skills.track.playMs, 120000, "paused time does not count as play")
    xpTotals.Carpentry = 362.5
    G.same(Skills.pace("Carpentry", 362.5), 1500, "pace is XP gained per hour of play")
    row = Skills.rows(player, "", Skills.settings)[2]
    G.same(Skills.sideText(player, row), "level 4 in 2 min", "a skill shows the time to its next level at this pace")
    Skills.setGoal("Carpentry", 5)
    G.same(Skills.sideText(player, row), "goal 5: 138 XP", "a goal level shows the XP still to earn")
    G.same(Skills.duration(2.5) .. "|" .. Skills.duration(0.001) .. "|" .. Skills.duration(30), "2 h 30 min|under a minute|30 h", "durations read naturally")
    local clock = G.now or 0
    local realStamp = getTimestampMs
    getTimestampMs = function() clock = clock + 1; return clock end
    G.same(tostring(Skills.indexStep(2)) .. tostring(Skills.index), "falsenil", "the unlock list is read a slice at a time")
    G.same(Skills.indexStep(1000), true, "and finishes on a later tick")
    getTimestampMs = realStamp
    G.same(Skills.unlockText(Skills.unlocksAt(player, "Carpentry", 4)), "learn Crate; can make Bookcase", "the next level lists what it teaches and allows, without recipes already known")
    G.same(Skills.unlockText(Skills.unlocksAt(player, "Carpentry", 7)), nil, "a level with nothing new says nothing")
    RVFBody.branchOf = function() return { id = "bladesinger", xp = { Carpentry = 2 } } end
    G.same(Skills.branchBonus(player, "Carpentry"), "x2 XP from your UI_rvfbody_branch_bladesinger path", "an elf path's XP bonus is named")
    G.same(Skills.branchBonus(player, "Cooking"), nil, "only on the skills it covers")
    local text = {}
    for _, line in ipairs(Skills.details(player, row)) do text[#text + 1] = line.text end
    text = table.concat(text, "\n")
    G.same(text:find("Pace: 1,500 XP an hour", 1, true) ~= nil and text:find("Goal level 5: 138 XP left", 1, true) ~= nil and text:find("At level 5: can make Rain Collector", 1, true) ~= nil, true, "the details card has pace, goal and unlocks")
    local actions = Skills.actions(row)
    G.same(actions[1].label .. "|" .. actions[2].label .. "|" .. actions[#actions].label, "Unpin|Set goal: level 4|Clear the goal (level 5)", "right-click offers pin and goal choices")
    actions[#actions].run()
    G.same(Skills.settings.goals.Carpentry, nil, "clearing a goal removes it")
    local sp = Skills.Panel:new(0, 0, 800, 600, player)
    sp.rvf = { addControl = function(el) return el end, placeControl = function() end }
    sp:onShow()
    G.drawn = ""
    sp:render()
    G.same(G.drawn:find("Carpentry", 1, true) ~= nil, true, "the skills tab draws its rows")
    local hit
    for _, h in ipairs(sp.hits) do if h.kind == "skill" and h.data.id == "Cooking" then hit = h end end
    sp:onMouseDown(hit.x + 2, hit.y + 2)
    G.same(sp.selected, "Cooking", "clicking a skill selects it for the details card")
    xpTotals.Cooking = 100
    sp:rebuild()
    G.same(sp.flash.Cooking ~= nil, true, "a level-up while the tab is open flashes the row")
    getScriptManager = realScripts
    RVFBody.branchOf = nil
end

do
    local function medItem(t, extra)
        local it = { t = t, x = extra or {} }
        function it:getType() return self.t end
        function it:getDisplayName() return self.x.name or self.t end
        function it:getBandagePower() return self.x.power or 0 end
        function it:isAlcoholic() return self.x.sterile == true end
        function it:hasTag(tag) return self.x.tag == tag end
        function it:hasComponent() return false end
        function it:IsDrainable() return self.x.alcohol ~= nil end
        function it:getAlcoholPower() return self.x.alcohol or 0 end
        function it:IsInventoryContainer() return self.x.inside ~= nil end
        function it:getInventory() return self.x.inside end
        function it:getCurrentUsesFloat() return 1 end
        return it
    end
    ItemTag = { SEWING_NEEDLE = "sn", THREAD = "th", REMOVE_GLASS = "rg", REMOVE_BULLET = "rb" }
    ComponentType = { FluidContainer = "fc" }
    local pouch = { getItems = function() return G.list({ medItem("Thread"), medItem("Plank") }) end }
    local carried = { medItem("Bandage", { power = 2 }), medItem("RippedSheets", { power = 1, name = "Ripped Sheets" }),
        medItem("Needle"), medItem("Pouch", { inside = pouch }) }
    local bag = { getItems = function() return G.list(carried) end }
    ISInventoryPaneContextMenu.getContainers = function() return G.list({ bag }) end
    BodyPartType.ToIndex = function(t) return t end
    Perks.Doctor = { id = "Doctor" }
    local function part(i, flags)
        local bp = makePart(i, flags)
        function bp:HasInjury() return self.f.injury == true end
        function bp:isDeepWounded() return self.f.deepWounded == true end
        function bp:getAlcoholLevel() return self.f.alcohol or 0 end
        function bp:isNeedBurnWash() return self.f.burnWash == true end
        function bp:isBandageDirty() return (self.f.life or 1) <= 0 end
        function bp:getWoundInfectionLevel() return self.f.infection or 0 end
        return bp
    end
    for i = 0, 16 do partsList[i + 1] = part(i) end
    partsList[4] = part(3, { bleeding = true, deepWounded = true, injury = true })
    partsList[9] = part(8, { scratched = true, bandaged = true, life = 0, injury = true })
    partsList[12] = part(11, { fracture = 30 })
    partsList[2] = part(1, { scratched = true, injury = true, isInfectedWound = true, infection = 0.1, alcohol = 2 })
    local health = 80
    function player:getBodyDamage() return {
        getHealth = function() return health end,
        getNumPartsBleeding = function() return 1 end,
        getBodyParts = function() return G.list(partsList) end,
    } end
    elfRec.organs = {}
    dofile(ROOT .. "RVFUI/Health.lua")
    local Health = RVFUI.Health
    G.same(RVFUI.byId.health ~= nil, true, "Health has a tab")
    local hd = Health.read(player)
    G.same(hd.cards[1].name .. ":" .. hd.cards[1].triage, "Right forearm:red", "the bleeding deep wound is first and red")
    G.same(hd.parts[8] .. "," .. hd.parts[11], "yellow,yellow", "a dirty bandage and an unsplinted fracture are yellow")
    local labels = {}
    for _, n in ipairs(hd.cards[1].needs) do labels[#labels + 1] = (n.have and "+" or "-") .. n.label end
    G.same(table.concat(labels, " "), "-Disinfect +Stitch the deep wound +Bandage it", "each wound lists what it needs and whether you carry it")
    G.same(hd.cards[1].needs[2].what, "Needle, Thread", "items inside carried bags count")
    G.same(hd.cards[1].needs[3].count, 2, "and it counts the bandages you carry")
    local hand
    for _, c in ipairs(hd.cards) do if c.index == 1 then hand = c end end
    G.same(hand.text, "scratch", "an infection your First Aid level cannot see is not shown")
    local function outline(index)
        local shown = Wounds.partWounds(partsList[index + 1], Wounds.doctorLevel(player))
        local texts = {}
        for _, w in ipairs(shown) do texts[#texts + 1] = w.text end
        return table.concat(texts, ", ")
    end
    G.same(outline(1), "scratch", "nor on the wound outline, which follows the same rule")
    partsList[2].f.infection = 0.3
    G.same(outline(1), "infected, scratch", "once it is bad enough for your First Aid level, both show it")
    partsList[2].f.bandaged = true
    G.same(outline(1), "scratch", "and under a bandage it cannot be seen, as in the game's own panel")
    partsList[2].f.bandaged, partsList[2].f.infection = nil, 0.1
    G.same(hand.needs[1].label, "Bandage it", "a wound already disinfected does not ask for it again")
    local thigh
    for _, c in ipairs(hd.cards) do if c.index == 11 then thigh = c end end
    G.same(thigh.needs[1].label .. ":" .. tostring(thigh.needs[1].menu), "Splint the fracture:true", "a plank and ripped sheets can splint, through the game's own menu")
    local dropped
    local view = { dropItemsOnBodyPart = function(_, bp, items) dropped = { bp = bp, items = items } end }
    getPlayerInfoPanel = function() return { healthView = view } end
    G.same(Health.treat(player, hd.cards[1].bp, hd.cards[1].needs[3].items), true, "clicking a ready line treats the part")
    G.same(dropped.bp == partsList[4] and dropped.items[1]:getType(), "Bandage", "through the game's own treatment code")
    G.same(view.doctorLevel, 0, "with your current First Aid level")

    local firstAidKit = carried
    local function needsOf(index)
        local list = Health.needs(partsList[index + 1], Health.carried(player), 0)
        local byLabel = {}
        for _, n in ipairs(list) do byLabel[n.label] = n end
        return byLabel, list
    end
    local function names(list)
        local out = {}
        for _, item in ipairs(list or {}) do out[#out + 1] = item:getDisplayName() end
        return table.concat(out, " > ")
    end
    carried = { medItem("RippedSheetsDirty", { power = 0.5, name = "Rag (Dirty)" }), medItem("RippedSheets", { power = 2, name = "Rag" }),
        medItem("Bandaid", { power = 1.5, name = "Bandage - Adhesive" }), medItem("Bandage", { power = 4 }),
        medItem("AlcoholRippedSheets", { power = 2, sterile = true, name = "Rag (Sterilized)" }), medItem("DenimStrips", { power = 2, name = "Denim Strips" }) }
    local kits = Health.carried(player)
    G.same(names(kits.bandage), "Rag (Sterilized) > Bandage > Rag > Denim Strips > Bandage - Adhesive",
        "bandages are ranked sterilized first, then by strength, and equal ones keep their place in the pack")
    G.same(names(kits.dirty), "Rag (Dirty)", "a dirty one is kept apart, wherever it sits in the pack")
    G.same(names(kits.burnwash), "Rag (Sterilized) > Bandage > Rag > Denim Strips", "an adhesive bandage is too small to clean a burn, as in the game")
    local forearm = needsOf(3)
    G.same(forearm["Bandage it"].what .. " " .. forearm["Bandage it"].count, "Rag (Sterilized) 5", "Bandage it picks the best clean one and counts only clean ones")
    G.same(needsOf(8)["Change the dirty bandage"].what, "Rag (Sterilized)", "a dirty bandage is changed for the best clean one")

    carried = { medItem("RippedSheetsDirty", { power = 0.5, name = "Rag (Dirty)" }), medItem("BandageDirty", { power = 0.5, name = "Bandage (Dirty)" }) }
    local dirtyOnly, dirtyList = needsOf(3)
    local emergency = dirtyOnly["Bandage it with a dirty one"]
    G.same(emergency and emergency.have and emergency.items[1]:getType(), "RippedSheetsDirty", "with only dirty ones carried, the wound can still be bandaged")
    G.same(emergency.caution, "more likely to infect, change it for a clean one soon", "and the line says what that costs")
    G.same(dirtyOnly["Bandage it"], nil, "it is never offered as a plain Bandage it")
    local swap = needsOf(8)["Change the dirty bandage"]
    G.same(tostring(swap.have) .. ":" .. swap.missing, "false:only dirty ones carried, wash or sterilize one first", "a dirty bandage is never swapped for another dirty one")
    local caution = Health.Panel:new(0, 0, 900, 600, player)
    caution:onShow()
    G.drawn = ""
    caution:render()
    G.same(G.drawn:find("! Bandage it with a dirty one: Rag (Dirty) (more likely to infect", 1, true) ~= nil, true, "the Health tab marks that line apart from the green ones")
    local cautionHit
    for _, h in ipairs(caution.hits) do if h.kind == "need" and h.data.need.caution then cautionHit = h end end
    G.same(cautionHit ~= nil, true, "and it can still be clicked")

    partsList[6] = part(5, { burnWash = true, injury = true, alcohol = 2 })
    carried = { medItem("Bandaid", { power = 1.5, name = "Bandage - Adhesive" }) }
    local burn = needsOf(5)
    G.same(burn["Clean the burn"].missing, "needs a bandage or a clean rag, the ones carried are too small or dirty", "a burn says why an adhesive bandage will not clean it")
    G.same(burn["Bandage it"].what, "Bandage - Adhesive", "though it can still cover the burn")
    carried = { medItem("RippedSheets", { power = 2, name = "Rag" }) }
    burn = needsOf(5)
    G.same(burn["Clean the burn"].what .. ":" .. tostring(burn["Clean the burn"].menu), "Rag:nil",
        "a plain clean rag cleans a burn, it need not be sterilized, and a click drops it on the part (the game tries a burn's cleaning before a bandage)")
    carried = {}
    burn = needsOf(5)
    G.same(burn["Clean the burn"].missing .. "|" .. burn["Bandage it"].missing, "needs a bandage or a clean rag|needs a bandage or a rag", "with nothing carried both lines say what to find")
    partsList[6] = part(5, { bandaged = true, haveGlass = true, deepWounded = true, injury = true })
    local covered, coveredList = needsOf(5)
    local off = covered["Take the bandage off first"]
    G.same(#coveredList .. " " .. tostring(off and off.menu) .. " " .. tostring(off and off.what), "1 true glass inside",
        "glass under a bandage gets one step: take the bandage off, through the game's menu, since every treatment needs the part uncovered")
    partsList[6] = part(5, { bandaged = true, haveGlass = true, haveBullet = true, life = 0, injury = true })
    covered, coveredList = needsOf(5)
    G.same(#coveredList .. " " .. covered["Take the bandage off first"].what, "1 glass and a bullet inside",
        "with a bullet too it names both, and does not offer a fresh bandage over them")
    partsList[6] = part(5)
    carried = firstAidKit

    Health.track = { playMs = 0, lastMs = nil, nextSample = 0, samples = {} }
    G.same(Health.perMinute("health"), nil, "no trend before it is measured")
    for t = 0, 20000, 2000 do
        health = 80 - t / 4000
        Health.sample(player, t, false)
    end
    G.same(Health.perMinute("health"), -15, "health trend is measured per minute of play")
    G.same(Health.arrow("health"), " down", "and shown as an arrow")
    G.same(Health.minutesText(Health.timeLeft(75, Health.perMinute("health"))), "about 5 min", "bleeding shows the time left at this rate")
    G.same(Health.timeLeft(75, 0.5), nil, "no countdown while health is steady or rising")
    local hpn = Health.Panel:new(0, 0, 900, 600, player)
    hpn:onShow()
    G.drawn = ""
    G.figure = {}
    hpn:render()
    G.same(#G.figure == 19 and G.figure[5].scale == hpn.figure.scale and G.figure[5].x == hpn.figure.x, true,
        "the Health tab draws its figure the same way, so each part sits where a click finds it")
    G.same(G.drawn:find("Bleeding 1, about 5 min left at this rate", 1, true) ~= nil, true, "the vitals strip carries the countdown")
    G.same(G.drawn:find("Treat now", 1, true) ~= nil, true, "cards carry their triage word")
    local needHit
    for _, h in ipairs(hpn.hits) do if h.kind == "need" and h.data.need.label == "Stitch the deep wound" then needHit = h end end
    dropped = nil
    hpn:onMouseDown(needHit.x + 2, needHit.y + 2)
    G.same(dropped and #dropped.items, 2, "clicking Stitch hands the needle and thread to the game")
    getPlayerInfoPanel = nil
end

local Th = RVFUI.Theme
G.same(Th.font(), UIFont.Small, "1080p keeps the small text")
local core1080 = getCore
getCore = function() return { getScreenWidth = function() return 2560 end, getScreenHeight = function() return 1440 end, getKey = function() return 23 end } end
G.same(Th.font(), UIFont.Medium, "1440p picks the next text size up by itself")
RVFUI.options.textSize = 2
G.same(Th.font(), UIFont.Small, "the Small choice keeps small text on a big screen")
RVFUI.options.textSize = 1
getCore = core1080

ISHotbar = { render = function() G.vanillaBar = true end }
loaded["Hotbar/ISHotbar"] = true
local m4 = makeItem("M4", "Base.M4", "Weapon", { classes = { HandWeapon = true } })
function m4:isAimedFirearm() return true end
function m4:getMaxAmmo() return 30 end
function m4:getCurrentAmmoCount() return 24 end
function m4:isRoundChambered() return true end
function m4:isJammed() return false end
function m4:getFireMode() return "Auto" end
local hotbar = { playerNum = 0, availableSlot = { [2] = {}, [1] = {} }, attachedItems = { [1] = m4 } }
function getPlayerHotbar() return hotbar end
function player:getPrimaryHandItem() return m4 end
dofile(ROOT .. "RVFUI/Hotbar.lua")
local Bar = RVFUI.Hotbar
local info = Bar.weaponInfo(m4)
G.same(info.rounds, "24+1 / 30", "rounds loaded, chambered and capacity")
G.same(info.mode, "Auto", "fire mode")
local slots = Bar.slots(hotbar, player)
G.same(#slots, 2, "one entry per hotbar slot")
G.same(slots[1].name, "M4", "slot 1 holds the attached gun")
G.same(slots[1].inHand, false, "a gun on the belt is not marked in hand")
G.same(Bar.weaponInfo(main.list[2]), nil, "no rounds readout for a non-firearm")
G.same(slots[2].item, nil, "an empty slot stays in its place")

local knife2 = makeItem("Knife", "Base.Knife", "Weapon")
function knife2:getAttachmentType() return "Knife" end
function knife2:getConditionMax() return 10 end
function knife2:getCondition() return 2 end
function m4:getAttachmentType() return "Rifle" end
hotbar.availableSlot = { [1] = { def = { attachments = { Rifle = "Back", Knife = "Back" } } }, [2] = { def = { attachments = { Knife = "Belt" } } } }
hotbar.chr = player
local log = {}
function hotbar:canBeAttached(slot, item) return slot.def.attachments[item:getAttachmentType()] ~= nil end
function hotbar:attachItem(item, slot, index) log[#log + 1] = "attach " .. item:getName() .. " " .. index end
function hotbar:removeItem(item) log[#log + 1] = "remove " .. item:getName() end
function hotbar:isAllowedToActivateSlot() return true end
function hotbar:activateSlot(i) log[#log + 1] = "use " .. i end
function hotbar:doMenu(i) log[#log + 1] = "menu " .. i end
function hotbar:getKeyForIndex(i) return i == 2 and 15 or 0 end
ISMouseDrag = {}
ISTimedActionQueue = { add = function(a) log[#log + 1] = "queue " .. a.item:getName() .. " " .. a.index end }
ISAttachItemHotbar = { new = function(_, chr, item, slot, index) return { item = item, index = index } end }
hotbar.attachedItems = { [1] = m4, [2] = knife2 }
local hp = Bar.Panel:new(0)
hp:prerender()
G.same(hp.list[2].condition, 0.2, "a slot knows how worn its item is")
G.same(hp.list[2].key, "Tab", "a slot shows the key bound to it")
local function slotX(i) return 8 + (i - 1) * 66 + 20 end
hp:onMouseDown(slotX(1), 30)
hp:onMouseUp(slotX(1), 30)
G.same(log[1], "use 1", "clicking a slot uses it")
log = {}
hp:onRightMouseUp(slotX(2), 30)
G.same(log[1], "menu 2", "right-click opens the game's slot menu")
log = {}
hotbar.attachedItems = { [1] = knife2, [2] = nil }
hp:prerender()
G.mouseX, G.mouseY = slotX(1), 30
hp:onMouseDown(slotX(1), 30)
G.mouseX = slotX(2)
hp:onMouseMove(1, 0)
hp:onMouseUp(slotX(2), 30)
G.same(table.concat(log, ","), "remove Knife,attach Knife 2", "dragging a slot onto another moves the item there")
log = {}
hotbar.attachedItems = { [1] = m4, [2] = knife2 }
hp:prerender()
hp:onMouseDown(slotX(2), 30)
G.mouseX = slotX(1)
hp:onMouseMove(-1, 0)
hp:onMouseUp(slotX(1), 30)
G.same(table.concat(log, ","), "remove Knife,attach Knife 1", "swapping: the knife moves, and a gun that can't go on the belt is not put there")
log = {}
local knife3 = makeItem("Blade", "Base.Blade", "Weapon")
function knife3:getAttachmentType() return "Knife" end
hotbar.attachedItems = { [1] = knife3, [2] = knife2 }
hp:prerender()
hp:onMouseDown(slotX(1), 30)
G.mouseX = slotX(2)
hp:onMouseMove(1, 0)
hp:onMouseUp(slotX(2), 30)
G.same(table.concat(log, ","), "remove Blade,attach Blade 2,queue Knife 1", "swapping two items that fit both slots trades their places")
log = {}
ISMouseDrag.dragging = { knife }
ISInventoryPane = { getActualItems = function(d) return d end }
hp:onMouseUp(slotX(2), 30)
G.same(log[1], "attach Knife 2", "dropping an item from an inventory onto a slot attaches it")
ISMouseDrag.dragging = nil
ISInventoryPane = nil
RVFUI.options.hotbarAutoHide = true
hp.shownUntil, hp.signature = 0, ""
G.same(hp:hidden(1000), false, "auto-hide shows the bar when something changes")
hp.weapon = nil
G.same(hp:hidden(1000 + 5000), true, "and hides it after a few quiet seconds")
RVFUI.options.hotbarAutoHide = false
ViewpointUI.HUD = { Hotbar = { render = function() G.interfaceBar = true end } }
Bar.ensure()
G.vanillaBar = false
ISHotbar.render(hotbar)
G.same(G.vanillaBar, false, "the game's hotbar is not drawn while ours is on")
ViewpointUI.HUD.Hotbar.render({})
G.same(G.interfaceBar, nil, "nor is Interface's, so there is one hotbar")
RVFUI.options.hudHotbar = false
Bar.ensure()
ISHotbar.render(hotbar)
G.same(G.vanillaBar, true, "and comes back when ours is switched off")
ViewpointUI.HUD.Hotbar.render({})
G.same(G.interfaceBar, true, "Interface's too")

local function javaList(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local mapCalls = {}
local fakeAPI = setmetatable({}, { __index = function(_, k) return function(_, ...) mapCalls[k] = { ... } end end })
fakeAPI.worldToUIX = function(_, x) return (x - 100) * 2 + 50 end
fakeAPI.worldToUIY = function(_, _, y) return (y - 100) * 2 + 50 end
fakeAPI.uiToWorldX = function(_, x) return (x - 50) / 2 + 100 end
fakeAPI.uiToWorldY = function(_, _, y) return (y - 50) / 2 + 100 end
local mapSwitches = {}
fakeAPI.setBoolean = function(_, name, on) mapSwitches[name] = on end
ISMiniMapInner = Base:derive("ISMiniMapInner")
function ISMiniMapInner.new(cls, x, y, w, h, pn) local o = Base.new(cls, x, y, w, h); o.playerNum = pn; o.mapAPI = fakeAPI; return o end
function isClient() return false end
function ISMiniMapInner:instantiate() self.javaObject = {}; self.mapAPI = fakeAPI end
ISMiniMap = { IsAllowed = function() return true end }
local gameToggle = ISWorldMap and ISWorldMap.ToggleWorldMap
ISWorldMap.ToggleWorldMap = function() G.worldMapOpened = (G.worldMapOpened or 0) + 1 end
MapUtils = { initDefaultStyleV1 = function() G.mapStyled = true end }
function getLotDirectories() return javaList({ "Muldraugh, KY" }) end
function fileExists() return true end
local gameMini = { shown = true, isReallyVisible = function(self) return self.shown end, removeFromUIManager = function(self) self.shown = false end }
function getPlayerMiniMap() return gameMini end
loaded["ISUI/Maps/ISMiniMap"] = true
dofile(ROOT .. "RVFUI/MiniMap.lua")
local Mini = RVFUI.MiniMap
G.same(Mini.nearestLine(player), "Water tower 100 m N    Dollar Sign 2.1 km S", "the minimap lists the two nearest notes")
local function zed(x, y, z, seen)
    return { getX = function() return x end, getY = function() return y end, getZ = function() return z or 0 end, isDead = function() return false end,
        getTargetAlpha = function() return seen and 1 or 0 end }
end
local savedPos = { player.getX, player.getY, player.getZ, player.getPlayerNum }
function player:getDirectionAngleRadians() return 0 end
function player:getDetectionRange() return 3.5 end
function player:getX() return 100 end
function player:getY() return 100 end
function player:getZ() return 0 end
function player:getPlayerNum() return 0 end
local zeds = javaList({ zed(105, 100, 0, true), zed(110, 100, 0, false), zed(100, 400, 0, true), zed(102, 100, 1, true) })
G.same(#Mini.zombiesNear(player, zeds, "visible", 70), 1, "zombie dots: only the ones the game shows you, on your floor, in range")
G.same(#Mini.zombiesNear(player, zeds, "all", 70), 2, "or all nearby on your floor")
G.same(#Mini.zombiesNear(player, zeds, "off", 70), 0, "or none")
do
    local person = zed(103, 100, 0, true)
    person.npc = true
    ProjectALife = { Interop = { isNpc = function(z) return z.npc == true end } }
    local mixed = javaList({ zed(105, 100, 0, true), person })
    G.same(#Mini.zombiesNear(player, mixed, "all", 70) .. #Mini.zombiesNear(player, mixed, "visible", 70), "11", "A-Life people get no zombie dot")
    ProjectALife = nil
end
G.same(Mini.speedZoom(18, 0), 18, "standing still keeps your zoom")
G.same(Mini.speedZoom(18, 120), 16, "driving fast zooms the map out")
local back = Mini.decode(Mini.encode({ x = 10, y = 20, side = 300, zoom = 17.5, zombies = "all", notes = false, locked = true, opacity = 70, size = "large", fade = true }))
G.same(back.side .. back.zombies .. tostring(back.notes) .. tostring(back.locked) .. back.zoom .. back.opacity, "300allfalsetrue17.570", "minimap settings round-trip through the file")
RVFUI.options.hudMinimap = true
Mini.settings = Mini.defaults()
local oldGetCell = getCell
getCell = function() return { getZombieList = function() return zeds end } end
Mini.ensure()
local mp = Mini.panel
if mp and not mp.inner then mp:createChildren() end
G.same(mp ~= nil and mp.inner ~= nil, true, "the RVF minimap holds the game's world map")
G.same(mapCalls.addData ~= nil and mapCalls.setBoundsFromWorld ~= nil and G.mapStyled, true, "with the same map data and style as the game's minimap")
G.same(tostring(mapSwitches.HideUnvisited) .. tostring(mapSwitches.MiniMapSymbols), "truetrue", "and its map switches set")
G.same(mapSwitches.Isometric, false, "as a flat map: the engine starts every map in the isometric view, and our turning assumes the flat one")
Mini.onTick()
G.same(gameMini.shown, false, "the game's own minimap is put away while ours is on")
mp:place()
G.same(mp:getX() + mp:getWidth() <= 1920 and mp:getY() + mp:getHeight() <= 1080, true, "it starts bottom right on screen")
local btn = mp:buttons()
G.same(mp:hit(btn[1].x + 2, btn[1].y + 2), "zoomIn", "the + button is hit")
local z0 = Mini.settings.zoom
mp:onMouseDown(btn[1].x + 2, btn[1].y + 2)
G.same(Mini.settings.zoom, z0 + 0.5, "and zooms in")
files["RVFUI_minimap.txt"] = nil
mp:onMouseWheel(1)
G.same(Mini.settings.zoom, z0, "the wheel zooms out")
G.same(files["RVFUI_minimap.txt"], nil, "without writing the settings file on every notch")
Mini.saveIfDue(getTimestampMs() + 1000)
G.same(files["RVFUI_minimap.txt"] ~= nil, true, "but once the wheel has rested for a second")
local gx, gy = mp.inner:getX() + mp.inner:getWidth() - 3, mp.inner:getY() + mp.inner:getHeight() - 3
G.same(mp:hit(gx, gy), "grip", "the bottom right corner is the resize grip")
mp:onMouseDown(gx, gy)
local oldMouse = getMouseX
getMouseX = function() return mp:getAbsoluteX() + 400 end
local oldMouseY = getMouseY
getMouseY = function() return mp:getAbsoluteY() + 10 end
mp:onMouseMove(0, 0)
mp:onMouseUp(0, 0)
G.same(Mini.settings.side, 397, "dragging the grip resizes the map")
getMouseX, getMouseY = oldMouse, oldMouseY
G.worldMapOpened = 0
mp:onMouseDown(60, 60)
mp:onMouseUp(60, 60)
G.same(G.worldMapOpened, 1, "a click on the map opens the world map")
Mini.settings.locked = true
mp:onMouseDown(60, 60)
G.same(mp.moving, nil, "locked, it does not move")
Mini.settings.locked = false
local mmenu2 = fakeMenu()
Mini.fillMenu(mmenu2)
local function optionNamed(m, name) for _, o in ipairs(m.options) do if o.name == name then return o end end end
G.same(mmenu2.options[1].name .. "," .. tostring(optionNamed(mmenu2, "Zombie dots") ~= nil) .. tostring(optionNamed(mmenu2, "Look") ~= nil), "Route,truetrue", "the minimap menu has routes, zombie dots and Look")
G.same(optionNamed(mmenu2, "Map view").notAvailable, true, "without the Java part, turning is greyed out")
G.same(optionNamed(mmenu2, "Shape").notAvailable, nil, "but the shape can still be picked")
optionNamed(mmenu2, "Zombie dots").sub.options[2].fn()
G.same(Mini.settings.zombies, "all", "picking All nearby saves it")
local centreX = mp.inner:getX() + mp.inner:getWidth() / 2
local centreY = mp.inner:getY() + mp.inner:getHeight() / 2
mp.dots = { { x = (centreX - mp.inner:getX() - 50) / 2 + 100 + 5, y = (centreY - mp.inner:getY() - 50) / 2 + 100 } }
G.quads = 0
mp.javaObject.DrawPolygon = function() G.quads = G.quads + 1 end
local oldForward, oldVehicle = player.getForwardDirection, player.getVehicle
function player:getForwardDirection() return { getX = function() return 0 end, getY = function() return -1 end } end
function player:getVehicle() return nil end
G.drawn = ""
mp:render()
G.same(G.drawn:find("|N", 1, true) ~= nil and G.drawn:find("|E", 1, true) ~= nil, true, "compass letters are drawn")
G.same(G.quads, 3, "one zombie dot, the view cone and your arrow")
G.same(G.drawn:find("|A1 ", 1, true), nil, "no grid label while the mouse is elsewhere")
mp.isMouseOver = function() return true end
G.drawn = ""
mp:render()
G.same(G.drawn:find("|A1 ", 1, true), nil, "hovering names no grid without the MGRS mod")
SandboxVars = { MGRS = { style = 1 } }
G.drawn = ""
mp:render()
G.same(G.drawn:find("|A1 33", 1, true) ~= nil, true, "with it, hovering shows the grid you are in, as MGRS does on the game's minimap")
SandboxVars = nil
mp.isMouseOver = nil
G.stencils = {}
mp.setStencilCircle = function(_, x, y, w, h) table.insert(G.stencils, "circle " .. w) end
mp.clearStencilRect = function() table.insert(G.stencils, "clear") end
mp.inner.javaObject = mp.inner.javaObject or {}
mp.inner.javaObject.setDoStencil = function(_, on) G.innerStencil = on end
mp:prerender()
mp:render()
G.same(table.concat(G.stencils, ","), "circle " .. mp.inner:getWidth() .. ",clear", "round: the map is cut to a circle and the cut ends before the compass")
G.same(G.innerStencil, false, "and the map's own square cut is off")
G.same(mp:inMap(mp.inner:getX() + 2, mp.inner:getY() + 2), false, "a corner is outside the round map")
local rb = mp:buttons()
G.same(mp:hit(rb[3].x + 2, rb[3].y + 2), "map", "round: the M button sits on the rim and is hit")
G.same(rb[1].x > centreX and rb[1].y > centreY and rb[3].x < centreX, true, "with + and - bottom right and M bottom left")
Mini.settings.shape = "square"
G.stencils = {}
mp:prerender()
mp:render()
G.same(#G.stencils .. tostring(G.innerStencil), "0true", "square: no circle, the map keeps its own cut")
Mini.settings.shape = "round"

G.same(math.abs(Mini.ease(3.1, -3.1, 100000) - -3.1) < 0.001, true, "turning eases the short way round, across south")
G.same(math.abs(Mini.wrap(Mini.ease(3.1, -3.1, 100) - math.pi)) < 0.05, true, "and halfway after a moment")
G.same(Mini.tiltFor("driving", true) > 0 and Mini.tiltFor("driving", false) == 0 and Mini.tiltFor("off", true) == 0, true, "tilt: only while driving by default")
local roundTrip = Mini.decode(Mini.encode({ x = 1, y = 2, side = 200, zoom = 18, zombies = "visible", notes = true, locked = false,
    view = "north", drive = "camera", shape = "square", tilt = "always", ahead = false }))
G.same(roundTrip.view .. roundTrip.drive .. roundTrip.shape .. roundTrip.tilt .. tostring(roundTrip.ahead), "northcamerasquarealwaysfalse", "view, vehicle, shape, tilt and ahead round-trip")
G.same(Mini.decode({ "view=sideways" }).view, "camera", "an unknown view falls back to turning with you")

local views = {}
RVFUI_setMapView = function(map, turn, tilt) table.insert(views, { map = map, turn = turn, tilt = tilt }) return true end
RVFUI_clearMapView = function(map) views.cleared = map end
RVFUI_cameraYaw = function() return 0 end
RVFUI_vehicleYaw = function() return math.pi end
mp.yaw, mp.turnedAt = nil, nil
mp:follow(player)
local v1 = views[#views]
G.same(v1 ~= nil and v1.map == mp.inner.javaObject and math.abs(v1.turn + math.pi / 2) < 0.001 and v1.tilt, 0, "on foot facing east the map turns a quarter, flat")
G.same(mp.centreX > 100 and math.abs(mp.centreY - 100) < 0.001, true, "and centres ahead of you, so you sit below the centre")
G.same(math.abs((mp.centreX - 100) * 2 - Mini.side() * 0.22) < 0.01, true, "by a fifth of the map")
local car = { getX = function() return 100 end, getY = function() return 100 end, getCurrentSpeedKmHour = function() return 0 end }
function player:getVehicle() return car end
mp.yaw = nil
mp:follow(player)
local v2 = views[#views]
G.same(math.abs(v2.turn - (-math.pi / 2 - math.pi)) < 0.001 and v2.tilt > 0, true, "driving: the map follows the vehicle and tilts")
Mini.settings.drive = "camera"
mp.yaw = nil
mp:follow(player)
G.same(math.abs(views[#views].turn + math.pi / 2) < 0.001, true, "or follows the camera if picked")
Mini.settings.drive = "vehicle"
function player:getVehicle() return nil end
Mini.settings.view = "north"
mp:follow(player)
G.same(views.cleared == mp.inner.javaObject and mp.yaw == nil and mp.centreX == 100, true, "north up hands the map back unturned, centred on you")
local mmenu3 = fakeMenu()
Mini.fillMenu(mmenu3)
G.same(optionNamed(mmenu3, "Map view").notAvailable, nil, "with the Java part, turning can be picked")
optionNamed(mmenu3, "Map view").sub.options[1].fn()
G.same(Mini.settings.view, "camera", "and picking Turns with you saves it")
RVFUI_setMapView, RVFUI_clearMapView, RVFUI_cameraYaw, RVFUI_vehicleYaw = nil, nil, nil, nil
player.getForwardDirection, player.getVehicle = oldForward, oldVehicle
RVFUI.options.hudMinimap = false
Mini.ensure()
G.same(Mini.panel, nil, "switching it off removes it")
player.getX, player.getY, player.getZ, player.getPlayerNum = savedPos[1], savedPos[2], savedPos[3], savedPos[4]
getCell = oldGetCell
ISWorldMap.ToggleWorldMap = gameToggle

RVFUI.openWindow()
local win
for _, c in ipairs(G.windowsSeen or {}) do win = c end
G.same(RVFUI.windowOpen(), true, "the window opens on its first tab")
local w = G.window
G.drawn = ""
w:prerender()
G.same(G.drawn:find("|Inventory|Tab", 1, true) ~= nil, true, "tabs are named across the top, with the key beside Inventory")
G.same(select(1, w:contentRect()), 8, "the tab content uses the full width")
local mapTab
for _, h in ipairs(w.tabHits) do if h.id == "mapnotes" then mapTab = h end end
G.same(mapTab ~= nil, true, "Map notes has a tab")
w:onMouseDown(mapTab.x + 2, mapTab.y + 2)
G.same(w.activeId, "mapnotes", "clicking a tab opens it")
G.same(w:isKeyConsumed(Keyboard.KEY_ESCAPE), true, "Esc belongs to the window while it is open")
do
    local def, open = w:activePanel()
    local consumes, pressed = def.consumesKey, def.keyPressed
    local asking = true
    def.consumesKey = function(_, key) return asking and key == Keyboard.KEY_ESCAPE end
    def.keyPressed = function(_, key) asking = false; return true end
    w:onKeyRelease(Keyboard.KEY_ESCAPE)
    G.same(tostring(RVFUI.windowOpen()) .. tostring(asking), "truefalse", "a tab that takes Esc (the amount box) gets it first, and the window stays")
    def.consumesKey, def.keyPressed = consumes, pressed
end
w:onKeyRelease(Keyboard.KEY_ESCAPE)
G.same(RVFUI.windowOpen(), false, "and closes it")
RVFUI.closeWindow()

G.finish()
