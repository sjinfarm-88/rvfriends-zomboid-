local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Interface/RVFUI/42/media/lua/client/"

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
function Base:setCapture(v) self.captured = v end
function Base:update() end
for _, f in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaledAspect", "drawTextureScaled", "drawTexture", "setStencilRect", "clearStencilRect", "drawTextCentre", "drawLine2", "drawTextureAllPoint", "drawItemIcon" }) do
    Base[f] = function() end
end
function Base:drawText(t) G.drawn = (G.drawn or "") .. "|" .. t end
function Base:drawTextRight(t) G.drawn = (G.drawn or "") .. "|" .. t end
function Base:drawTextZoomed(t) G.drawn = (G.drawn or "") .. "|" .. t end
G.figure = {}
function Base:drawTextureScaledUniform(tex, x, y, scale, a) G.figure[#G.figure + 1] = { tex = tex, x = x, y = y, scale = scale, a = a } end
ISUIElement = Base
ISToolTip = Base:derive("ISToolTip")
ISPanel = Base:derive("ISPanel")
ISTextEntryBox = Base:derive("ISTextEntryBox")
function ISTextEntryBox.new(cls, text, x, y, w, h) local o = Base.new(cls, x, y, w, h); o.text = text; return o end
function ISTextEntryBox:setClearButton() end
function ISTextEntryBox:setPlaceholderText(text) self.placeholder = text end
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
function getTexture(p)
    return { path = p, getOffsetX = function() return 0 end, getOffsetY = function() return 0 end, getWidth = function() return 0 end, getHeight = function() return 0 end }
end
function getTextManager() return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
function getCore() return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end, getKey = function() return 23 end } end
function getTimestampMs() G.now = (G.now or 0) + 1000; return G.now end
function isCtrlKeyDown() return G.ctrl == true end
function isShiftKeyDown() return G.shift == true end
function isAltKeyDown() return false end
function getPlayerHotbar() return nil end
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

local gameInventory = {}
ISInventoryPage = { onKeyPressed = function(key) gameInventory[#gameInventory + 1] = key end }
ISInventoryPaneContextMenu = {}
G.cell.drag = nil
function G.cell:getDrag() return self.drag end

local menus = {}
local hubTabs, hubById, hubOpenId, hubOpenArgs, resets = {}, {}, nil, nil, 0
local interfaceInventory = { id = "inventory", label = "Inventory", create = function() return {} end }
local screen = { content = { x = 100, y = 80, w = 1600, h = 900 }, children = {} }
function screen:addChild(c) c.parent = nil; table.insert(self.children, c) end
function screen:openMenu(x, y, title, actions) menus[#menus + 1] = { title = title, actions = actions } end
ViewpointUI = {
    Legacy = { active = false, tabForKey = function(key) return key == 23 and "inventory" or nil end },
    Hub = {
        tabs = hubTabs, byId = hubById,
        register = function(def)
            for i = #hubTabs, 1, -1 do if hubTabs[i].id == def.id then table.remove(hubTabs, i) end end
            hubById[def.id] = def
            table.insert(hubTabs, def)
        end,
        isOpen = function() return hubOpenId ~= nil end,
        open = function(id, args) hubOpenId, hubOpenArgs = id, args end,
        close = function() hubOpenId = nil end,
        reset = function() resets = resets + 1 end,
    },
}
hubById.inventory = interfaceInventory
table.insert(hubTabs, interfaceInventory)

Temperature = { getTemperatureString = function(celsius) return string.format("%.1f F", celsius * 1.8 + 32) end }
dofile(ROOT .. "RVFUI/Core.lua")
dofile(ROOT .. "RVFUI/Theme.lua")
dofile(ROOT .. "RVFUI/Window.lua")
dofile(ROOT .. "RVFUI/HubBridge.lua")

G.same(hubById.inventory, interfaceInventory, "Interface keeps its own inventory on the I key")
G.same(hubById.rvf_inventory, nil, "with no inventory of ours beside it")
RVFUI.applyOptions()
G.same(resets > 0, true, "the hub is rebuilt after options change")

G.same(RVFUI.options.windowKey, 15, "Tab is the default key")
G.fire("OnKeyPressed", 15)
G.same(gameInventory[1], 23, "in isometric view Tab toggles the game's inventory, like I")
G.cell.drag = { isMoveableCursor = true }
G.fire("OnKeyPressed", 15)
G.same(#gameInventory, 1, "Tab is left to the furniture cursor while it is active")
G.cell.drag = nil
ViewpointUI.Legacy.active = true
G.fire("OnKeyPressed", 15)
G.same(hubOpenId, "inventory", "in Viewpoint view Tab opens Interface's inventory")
hubOpenId = nil
ViewpointUI.Legacy.active = false

local probeRightClick
RVFUI.registerTab({ id = "probe", title = "Probe", order = 99, create = function(_, x, y, w, h)
    local o = ISPanel:new(x, y, w, h)
    function o:onRightMouseUp(rx, ry) probeRightClick = { rx, ry }; return true end
    function o:onMouseDown() return true end
    return o
end })
local inst = hubById.rvf_probe.create(screen)
local panel = inst.panel
G.same(panel.rvf.host, "hub", "a tab on the hub knows its host")
local probeBox = ISTextEntryBox:new("", 0, 0, 10, 10)
panel.rvf.addControl(probeBox)
G.same(probeBox.parent == nil and screen.children[#screen.children] == probeBox, true, "its text box is a child of Interface's screen")
G.same(panel:onRightMouseUp(5, 6), false, "the panel leaves the right-click release to Interface's screen")
G.same(inst.rightClick(inst, panel:getX() + 5, panel:getY() + 6) and probeRightClick[2], 6, "the screen's rightClick reaches the tab at the same spot")
screen.popup = {}
G.same(panel:onMouseDown(1, 1), false, "clicks go to Interface while its menu is open")
screen.popup = nil
G.same(panel:onMouseDown(1, 1), true, "and back to the tab once it closes")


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
local gameMoodles = { shown = true, y = 64 }
function gameMoodles:isVisible() return self.shown end
function gameMoodles:setVisible(v) self.shown = v end
function gameMoodles:getY() return self.y end
function gameMoodles:setY(v) self.y = v end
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
G.same(gameMoodles.y < -1000, true, "and moved off screen, since 42.23 turns it back on every frame")
G.same(elfMoodle.visible, false, "and the mod moodles that are now on cards")
gameMoodles.shown = true
HUD.hideGameMoodles(0, true)
G.same(gameMoodles.y < -1000 and HUD.gameColumnY[0], 64, "hiding it again keeps where it was")
HUD.giveBackCustomMoodles()
G.same(elfMoodle.visible, true, "switching cards off gives the mod moodles back")
HUD.giveBackGameMoodles()
G.same(gameMoodles.y .. tostring(gameMoodles.shown), "64true", "and puts the game's column back where it was")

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
local function fakeMenu()
    local m = { options = {} }
    function m:addOption(name, _, fn) local o = { name = name, fn = fn }; table.insert(self.options, o); return o end
    function m:getNew() return fakeMenu() end
    function m:addSubMenu(o, sub) o.sub = sub end
    return m
end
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
local Settings = RVFUI.Settings
local function rowNamed(page, label)
    for _, section in ipairs(Settings.sectionsOf(page)) do
        for _, row in ipairs(section.rows) do if row.label == label then return row end end
    end
end
XPF.panel = xf
xf.current = "Carpentry"
local xmenu = fakeMenu()
XPF.fillMenu(xmenu)
local xnames = {}
for _, o in ipairs(xmenu.options) do xnames[#xnames + 1] = o.name end
G.same(table.concat(xnames, ","), "Settings...,Shrink to a badge,[  ] Hide when no XP comes in,Hide Carpentry from the feed,[  ] Lock in place,Reset position",
    "the XP feed's menu: Settings first, the badge, hiding when idle, the skill on show, lock and position")
xmenu.options[4].fn()
G.same(tostring(XPF.settings.off.Carpentry) .. " " .. tostring(xf.current), "true nil", "hiding the skill on show takes it off the feed at once")
G.same(Settings.page("xp") == XPF.PAGE, true, "the XP feed has its own page in the settings window")
local xsections = Settings.sectionsOf(XPF.PAGE)
local crafting = xsections[3].rows[1]
G.same(xsections[3].title .. ": " .. crafting.label .. " " .. #crafting.choices .. " " .. tostring(crafting.isOn("Cooking")) .. tostring(crafting.isOn("Carpentry")),
    "Skills in the feed: Crafting 2 falsefalse", "its skills are chips grouped by category, unlit while switched off")
crafting.toggle("Cooking")
crafting.toggle("Carpentry")
G.same(tostring(XPF.settings.off.Cooking) .. tostring(XPF.settings.off.Carpentry), "nilnil", "clicking a chip turns its skill back on")
G.same(Settings.sectionsOf(XPF.PAGE) == xsections and xsections[3].rows[1] == crafting, true, "the page is built once, not every frame")
xf.current = "Carpentry"
XPF.settings.autoHide = true
xf.nextPoll = 0
xf:tick(60000)
G.same(xf:getIsVisible(), false, "idle with hide-when-idle on, the feed is hidden")
Settings.open("xp")
xf:tick(60001)
G.same(xf:getIsVisible(), true, "but it shows while its settings page is open")
Settings.close()
XPF.settings.autoHide = false
xf:tick(60002)
xf:prerender()
local xg = xf:gear()
G.same(xf.gearShown and xg.cx > xf.width / 2 and xg.cy < 40, true, "pointing at the feed shows a gear at the top right")
xf:onMouseDown(xg.cx, xg.cy)
G.same(Settings.showing("xp") and xf.moving == nil, true, "the gear opens the XP feed's settings page instead of dragging")
Settings.close()
xf.gearShown = false
XPF.panel = nil
rowNamed(XPF.PAGE, "Show").set("badge")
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
G.same(tostring(HUD.settings.compact) .. tostring(HUD.settings.fade) .. HUD.settings.mild, "truetruedim", "moodles start as icons only, fading when nothing changes, level 1 dimmed")
hp0.cards = cards
hp0:place()
G.same(hp0:getX() + hp0:getWidth() < 1920 and hp0:getY() > 0, true, "moodles start at the right edge below the speed buttons")
local iconW = hp0:getWidth()
local mmenu = fakeMenu()
HUD.fillMenu(mmenu)
local hnames = {}
for _, o in ipairs(mmenu.options) do hnames[#hnames + 1] = o.name end
G.same(table.concat(hnames, ","), "Settings...,Show names,[  ] Lock in place,Reset position", "the moodle menu: Settings first, then names, lock and position")
mmenu.options[2].fn()
hp0:place()
G.same(hp0:getWidth() > iconW, true, "Show names makes the moodle column wider")
G.same(HUD.settings.compact, false, "and remembers it")
G.same(Settings.page("moodles") == HUD.PAGE and rowNamed(HUD.PAGE, "Show").get(), "names", "the moodles have their own settings page, showing the same choice")
files["RVFUI_moodles.txt"] = nil
rowNamed(HUD.PAGE, "Opacity").set(70)
G.same(HUD.settings.opacity .. " " .. tostring(files["RVFUI_moodles.txt"]), "70 nil", "the page's opacity slider changes the moodles at once, without writing the file on every step")
RVFUI.Float.saveDue(getTimestampMs() + 5000)
G.same(table.concat(files["RVFUI_moodles.txt"] or {}, ","):find("opacity=70", 1, true) ~= nil, true, "the file is written a moment later")
rowNamed(HUD.PAGE, "Size").set("small")
G.same(HUD.settings.size, "small", "and a smaller size")
rowNamed(HUD.PAGE, "Level 1 moodles").set("hide")
G.same(HUD.settings.mild, "hide", "level 1 moodles are set on the page")
HUD.settings.mild = "dim"
do
    local realRead = HUD.readMoodles
    HUD.readMoodles = function() return {} end
    local hp1 = HUD.Panel:new(0)
    hp1:read()
    G.same(#hp1.cards, 0, "with no moodles the column is empty")
    Settings.open("moodles")
    hp1:read()
    G.same(#hp1.cards .. " " .. hp1.cards[1].title .. " " .. hp1.cards[1].icon, "3 Tired media/ui/Moodles/48/Mood_Sleepy.png",
        "while the moodles' settings page is open a sample shows, with the game's icons")
    HUD.settings.mild = "hide"
    hp1:read()
    G.same(#hp1.cards, 2, "hiding level 1 drops the sample's Hungry, Bleeding stays")
    HUD.settings.mild = "dim"
    Settings.close()
    hp1:read()
    G.same(#hp1.cards, 0, "closing the window takes the sample away")
    HUD.readMoodles = realRead
end
hp0.cards = cards
hp0.nextRead = math.huge
hp0.gearShown = false
hp0:place()
local tallBefore = hp0:getHeight()
hp0:prerender()
local hg = hp0:gear()
G.same(hp0.gearShown and hp0:getHeight() > tallBefore and hg.cy > hp0:rowRect(#cards) and hg.cy < hp0:getHeight(), true,
    "pointing at the moodles adds a gear under the last one")
hp0:onMouseDown(hg.cx, hg.cy)
G.same(Settings.showing("moodles") and hp0.moving == nil, true, "the gear opens the moodles' settings page")
Settings.close()
hp0.gearShown = false
hp0:place()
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
do
    local wasMild = HUD.settings.mild
    HUD.settings.mild = "dim"
    local row = { baseAlpha = 0.8, fadeAlpha = 0.8, rowAlpha = HUD.Panel.rowAlpha }
    local function shown(card) return math.floor(row:rowAlpha(card) * row.fadeAlpha * 100 + 0.5) end
    local mild, middle, bad, good = { level = 1 }, { level = 2 }, { level = 3 }, { level = 4, good = true }
    G.same(shown(mild) .. " " .. shown(middle) .. " " .. shown(bad), "40 80 80", "while moodles are new, only level 1 is dimmed")
    row.fadeAlpha = 0.28
    G.same(shown(mild) .. " " .. shown(middle) .. " " .. shown(good), "28 28 28", "faded moodles are all faded the same, level 1 is not dimmed twice")
    G.same(shown(bad) .. " " .. shown({ level = 1, urgent = true }), "80 80", "level 3 and 4, bleeding and infection never fade")
    HUD.settings.mild = wasMild
end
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
G.same(G.drawn, "", "moodles are not drawn over an open screen")
RVFUI.screenCovered = covered
do
    local mildRow = rowNamed(HUD.PAGE, "Level 1 moodles")
    G.same(#mildRow.choices, 3, "the moodles' page picks how level 1 moodles show")
    local getSP = getSpecificPlayer
    getSpecificPlayer = function() return player end
    levels.bleed = 1
    mildRow.set("hide")
    hp0:read()
    local titles = {}
    for _, c in ipairs(hp0.cards) do titles[#titles + 1] = c.title end
    G.same(table.concat(titles, ","), "Bleeding,Elf sight", "hidden level 1 moodles leave out Hungry and Well fed, never a first bleed")
    mildRow.set("dim")
    hp0:read()
    G.same(#hp0.cards, 4, "dimmed, they are all listed again")
    local alphas = {}
    hp0.drawRect = function(_, x, y, w, h, a) alphas[#alphas + 1] = a end
    hp0:drawRow(1, { level = 1, good = false, title = "Hungry", lines = {} })
    local mild = alphas[1]
    alphas = {}
    hp0:drawRow(1, { level = 1, good = false, urgent = true, title = "Bleeding", lines = {} })
    G.same(mild < alphas[1], true, "a level 1 moodle is drawn fainter than a first bleed")
    hp0.drawRect = nil
    getSpecificPlayer = getSP
    levels.bleed = 2
    local readLines = Float.readLines
    Float.readLines = function() return { "x=2318", "y=491", "compact=0", "locked=0", "opacity=100", "size=normal", "fade=0" } end
    HUD.load()
    G.same(table.concat({ HUD.settings.x, HUD.settings.y, tostring(HUD.settings.compact), tostring(HUD.settings.fade) }, ","), "2318,491,true,true", "a moodle file from before keeps its place but takes the quieter look")
    Float.readLines = function() return { "v=2", "x=10", "y=20", "compact=0", "mild=hide", "fade=0" } end
    HUD.load()
    G.same(tostring(HUD.settings.compact) .. "," .. tostring(HUD.settings.fade) .. "," .. HUD.settings.mild, "false,false,hide", "a file written from now on keeps every choice")
    Float.readLines = readLines
    HUD.settings = HUD.defaults()
end

local function makePart(i, flags)
    local bp = { i = i, f = flags or {} }
    for _, m in ipairs({ "bleeding", "bitten", "isInfectedWound", "haveBullet", "haveGlass", "deepWounded", "stitched", "isCut", "scratched", "bandaged" }) do
        bp[m] = function(self) return self.f[m] == true end
    end
    function bp:getFractureTime() return self.f.fracture or 0 end
    function bp:getSplintFactor() return self.f.splint or 0 end
    for _, m in ipairs({ "getStitchTime", "getBurnTime", "getScratchTime", "getCutTime", "getDeepWoundTime", "getBiteTime" }) do bp[m] = function() return 0 end end
    function bp:getBandageLife() return self.f.life or 1 end
    function bp:getType() return self.i end
    return bp
end
local partsList = {}
for i = 0, 16 do partsList[i + 1] = makePart(i) end
partsList[4] = makePart(3, { bleeding = true, deepWounded = true })
partsList[9] = makePart(8, { scratched = true, bandaged = true })
partsList[12] = makePart(11, { fracture = 30, splint = 2 })
BodyPartType = { FromIndex = function(i) return i end, getDisplayName = function(t) return ({ [3] = "Right forearm", [8] = "Head", [11] = "Left thigh" })[t] or "?" end }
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
do
    local doctor = Wounds.doctorLevel(player)
    local function seen(i)
        local texts, care = {}, false
        for _, w in ipairs(Wounds.partWounds(partsList[i + 1], doctor)) do
            texts[#texts + 1] = w.text
            care = care or w.care
        end
        return table.concat(texts, ", "), care
    end
    local text, care = seen(3)
    G.same(text .. " " .. tostring(care), "bleeding, deep wound true", "a bleeding, deeply cut forearm needs care")
    G.same(select(2, seen(8)), false, "a bandaged scratch counts as treated")
    G.same(select(2, seen(11)), false, "a splinted fracture counts as treated")
end
G.same(Wounds.Panel, nil, "the on-screen wound outline is retired; the Health tab reads wounds through Wounds")
partsList[4] = makePart(3, { bleeding = true, deepWounded = true, bandaged = true })
elfRec.organs = {}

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
    local back = Skills.decode(Skills.encode({ pinned = { Carpentry = true }, goals = { Carpentry = 5 }, trained = true, folded = { Crafting = true }, look = "plain", show = "begun" }))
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
        function it:getFullType() return "Base." .. self.t end
        function it:getDisplayCategory() return self.x.category or "FirstAid" end
        function it:getDisplayName() return self.x.name or self.t end
        function it:getBandagePower() return self.x.power or 0 end
        function it:isAlcoholic() return self.x.sterile == true end
        function it:hasTag(tag) return self.x.tag == tag end
        function it:hasComponent() return false end
        function it:getFluidContainer() return nil end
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
    local pageCalls = {}
    local function fakePage(id, title, order, extra)
        local def = { id = id, title = title, order = order, create = function(_, x, y, w, h)
            local o = ISPanel:new(x, y, w, h)
            function o:onMouseUp() return true end
            return o
        end }
        def.onShow = function() pageCalls[#pageCalls + 1] = "show " .. id end
        def.onHide = function() pageCalls[#pageCalls + 1] = "hide " .. id end
        def.layout = function(panel, w, h) panel:setWidth(w) panel:setHeight(h) end
        for k, v in pairs(extra or {}) do def[k] = v end
        RVFUI.registerTab(def)
        return def
    end
    fakePage("implants", "Implants and genetics", 25, { badge = function() return "low" end })
    G.same(hubById.rvf_implants ~= nil, true, "a page that registers before Health gets a tile of its own for the moment")
    dofile(ROOT .. "RVFUI/Health.lua")
    local Health = RVFUI.Health
    G.same(RVFUI.byId.health ~= nil, true, "Health has a tab")
    G.same(hubById.rvf_implants, nil, "and the Implants tile goes once Health is there to host it")
    local bodyDef = fakePage("body", "Body", 20)
    G.same(hubById.rvf_body, nil, "RVF Body's Body tab gets no tile: it is a page inside Health")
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
    G.same(outline(1), "scratch, bandaged", "and under a bandage it cannot be seen, as in the game's own panel")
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
    G.same(G.drawn:find("|Temp %-?[%d%.]+ F") ~= nil, true, "the vitals line gives the temperature in the player's own unit")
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
    local fit, long, brief = RVFUI.Theme.fit, "click a level to set one", "click a level"
    G.same(fit({ long, brief }, RVFUI.Theme.textWidth(long)) .. "|" .. fit({ long, brief }, RVFUI.Theme.textWidth(long) - 1), long .. "|" .. brief, "a text with a shorter wording takes that before it is cut")
    G.same(#G.figure == 19 and G.figure[5].scale == hpn.figure.scale and G.figure[5].x == hpn.figure.x, true,
        "the Health tab draws its figure the same way, so each part sits where a click finds it")
    G.same(G.drawn:find("Bleeding 1, about 5 min left at this rate", 1, true) ~= nil, true, "the vitals strip carries the countdown")
    G.same(G.drawn:find("Treat now", 1, true) ~= nil, true, "cards carry their triage word")
    local needHit
    for _, h in ipairs(hpn.hits) do if h.kind == "need" and h.data.need.label == "Stitch the deep wound" then needHit = h end end
    dropped = nil
    hpn:onMouseDown(needHit.x + 2, needHit.y + 2)
    G.same(dropped and #dropped.items, 2, "clicking Stitch hands the needle and thread to the game")

    local rowOf = function(list, label) for _, n in ipairs(list) do if n.label == label then return n end end end
    G.same(Health.look, "new", "the new Wounds layout is what you get")
    G.same(tostring(hpn:board()), "false", "and a panel too small for it keeps the plain one")
    local big = Health.Panel:new(0, 0, 2430, 1330, player)
    big:onShow()
    G.drawn = ""
    big:render()
    G.same(tostring(RVFUI.stopped[RVFUI.HealthBoard.WHAT]), "nil", "the new layout draws without an error")
    G.same(big:board() and G.drawn:find("Treat now", 1, true) ~= nil and G.drawn:find("Your medical things", 1, true) ~= nil, true, "with the wounds and what you carry")
    local seen = { vitals = {}, doctor = 0, cards = { { name = "Left Forearm", text = "bleeding, infected" }, { name = "Right Shin", text = "scratch" } } }
    G.same(RVFUI.HealthBoard.vitals(seen)[5][2], "Left Forearm", "one infected wound is named in the top line")
    seen.cards[2].text = "infected"
    G.same(RVFUI.HealthBoard.vitals(seen)[5][2], "2 places", "two are counted")
    local function boardHit(kind, label)
        for _, h in ipairs(big.hits) do
            if h.kind == kind and (not label or (h.data.need and h.data.need.label or h.data.name) == label) then return h end
        end
    end
    big:onMouseDown(boardHit("card").x + 40, boardHit("card").y + 4)
    big:render()
    dropped = nil
    local step = boardHit("step", "Stitch the deep wound")
    big:onMouseDown(step.x + 2, step.y + 2)
    G.same(dropped and #dropped.items, 2, "Start on a step hands the same things to the game as the plain line")
    local stamp, halted = getTimestampMs, getTimestampMs()
    getTimestampMs = function() return halted end
    big:onMouseDown(step.x + 2, step.y + 2)
    dropped, halted = nil, halted + 200
    big:onMouseDown(step.x + 3, step.y + 2)
    G.same(dropped, nil, "a double click on Start treats once")
    halted = halted + 600
    big:onMouseDown(step.x + 3, step.y + 2)
    G.same(dropped ~= nil, true, "a later click counts again")
    getTimestampMs = stamp
    dropped = nil
    big:render()
    local thing, chosen = boardHit("thing", "Bandage"), boardHit("card")
    big:onMouseDown(thing.x + 2, thing.y + 2)
    big:onMouseUp(chosen.x + 40, chosen.y + 4)
    G.same(dropped and dropped.items[1]:getType() .. " " .. tostring(dropped.bp == partsList[chosen.data.index + 1]), "Bandage true", "a thing dragged onto a wound's card is used there")

    partsList[6] = part(5, { haveGlass = true, deepWounded = true, injury = true })
    local glass = Health.needs(partsList[6], Health.carried(player), 0)
    G.same(rowOf(glass, "Stitch the deep wound").missing .. " " .. tostring(rowOf(glass, "Stitch the deep wound").have), "once the glass is out false", "a deep wound with glass inside says that the stitches come after it")
    partsList[6] = part(5, { isInfectedWound = true, infection = 5, scratched = true, injury = true })
    G.same(rowOf(Health.needs(partsList[6], Health.carried(player)), "Disinfect") ~= nil, true, "an infected wound asks for alcohol")
    partsList[6].f.alcohol = 2
    G.same(rowOf(Health.needs(partsList[6], Health.carried(player)), "Disinfect"), nil, "once there is alcohol on it, it no longer does, though the infection takes time to go")
    partsList[6] = part(5, { fracture = 20, injury = true })
    local broken = Health.needs(partsList[6], Health.carried(player))
    G.same(#broken .. " " .. broken[1].label, "1 Splint the fracture", "a broken bone without an open wound only needs a splint")
    local sewn = part(5, { stitched = true })
    function sewn:getStitchTime() return self.f.sewn or 5 end
    partsList[6] = sewn
    local function told(level)
        local out = {}
        for _, w in ipairs(Wounds.partWounds(sewn, level)) do out[#out + 1] = w.text .. " " .. tostring(w.care) end
        for _, n in ipairs(Health.needs(sewn, Health.carried(player), level)) do out[#out + 1] = (n.have and "+" or "-") .. n.label end
        return table.concat(out, ", ")
    end
    G.same(told(3), "stitched true, -Disinfect, +Bandage it", "stitches end the deep wound in the game, and the page still asks for the bandage over them")
    sewn.f.bandaged = true
    G.same(told(3), "stitched false, bandaged false", "under a bandage they are looked after")
    sewn.f.stitched = nil
    G.same(told(3), "stitched false, bandaged false", "though the game clears their mark until the bandage comes off")
    sewn.f.sewn = 45
    G.same(told(8), "stitches can come out false, bandaged false, +Take the bandage off", "closed stitches ask for the bandage to come off first")
    sewn.f.sewn, sewn.f.stitched = nil, true
    sewn.f.sewn, sewn.f.bandaged = 45, nil
    G.same(told(3), "stitched false", "a closed wound asks for nothing more")
    G.same(told(8), "stitches can come out false, +Take out the stitches", "and First Aid 7 sees that the stitches can come out")

    sewn = part(5, { bandaged = true })
    function sewn:getScratchTime() return self.f.left or 0 end
    sewn.f.left = 6
    G.same(told(3), "scratch false, bandaged false", "a bandaged scratch stays on the page while it heals")
    sewn.f.left = 0
    G.same(told(3), "healed under its bandage false, +Take the bandage off", "and once it has healed the bandage can come off")

    local filled = {}
    big.drawRect = function(_, _, _, w, h) if w >= big.width and h >= big.height then filled[#filled + 1] = big.phase end end
    big.phase = "before the pages"
    big:prerender()
    big.phase = "over the pages"
    big:render()
    big.drawRect = nil
    G.same(table.concat(filled, ","), "before the pages", "the dark behind a page is drawn before the page, never over it")

    partsList[6] = part(5, { deepWounded = true, injury = true, alcohol = 2 })
    sewn = partsList[6]
    function sewn:getStitchTime() return 5 end
    local queue, ran = {}, {}
    ISTimedActionQueue = { getTimedActionQueue = function() return { queue = queue } end }
    local startStep = Health.start
    Health.start = function(_, card, need)
        ran[#ran + 1] = need.label
        if need.label == "Bandage it" then card.bp.f.bandaged = true
        else card.bp.f.stitched, card.bp.f.deepWounded, card.bp.f.injury = true, false, false end
        return true
    end
    Health.treatAll(5)
    for _ = 1, 4 do Health.continueAll(player) end
    G.same(table.concat(ran, ","), "Stitch the deep wound,Bandage it", "doing all in order goes on from the stitches to the bandage")
    Health.start, Health.all, partsList[6] = startStep, nil, part(5)

    queue, ran = {}, {}
    ISTimedActionQueue = { getTimedActionQueue = function() return { queue = queue } end }
    local card = { index = 3, bp = partsList[4], needs = {} }
    local realRead, realStart = Health.read, Health.start
    Health.read = function() return { cards = { card } } end
    Health.start = function(_, _, need) ran[#ran + 1] = need.label queue[1] = {} return true end
    card.needs = { { label = "Disinfect", have = true }, { label = "Stitch", have = false }, { label = "Bandage it", have = true } }
    Health.treatAll(3)
    Health.continueAll(player)
    Health.continueAll(player)
    G.same(table.concat(ran, ","), "Disinfect", "treating in order waits while a step runs")
    queue[1] = nil
    Health.continueAll(player)
    table.remove(card.needs, 1)
    Health.continueAll(player)
    G.same(table.concat(ran, ","), "Disinfect,Bandage it", "goes on to the next one you can do, also when the wound is updated a moment late")
    queue[1] = nil
    for _ = 1, 4 do Health.continueAll(player) end
    G.same(#ran .. " " .. tostring(Health.all), "2 nil", "and stops when a step was broken off")
    Health.read, Health.start = realRead, realStart
    ISTimedActionQueue = nil

    local hours = 10
    local realTime = getGameTime
    getGameTime = function() return { getWorldAgeHours = function() return hours end } end
    Health.healing = {}
    local scratch = part(5, { injury = true })
    partsList[6] = scratch
    local left = 8
    scratch.getScratchTime = function() return left end
    Health.sampleHealing(player)
    G.same(Health.hoursLeft(5), nil, "no healing time before it is measured")
    left, hours = 7, 12
    Health.sampleHealing(player)
    G.same(Health.hoursLeft(5), 14, "then it follows from how fast the wound heals: one step in two hours, seven to go")
    left = 9
    Health.sampleHealing(player)
    G.same(Health.hoursLeft(5), nil, "and starts over when the wound gets worse")
    partsList[6], getGameTime, Health.healing = part(5), realTime, {}
    hpn:setLook("plain")
    getPlayerInfoPanel = nil

    local pageIds = {}
    for _, def in ipairs(RVFUI.pagesOf("health")) do pageIds[#pageIds + 1] = def.id end
    G.same(table.concat(pageIds, ","), "body,implants", "Health hosts Body and Implants and genetics, in their own order")
    local listed = {}
    for _, def in ipairs(RVFUI.visibleTabs(player)) do listed[def.id] = true end
    G.same(tostring(listed.body) .. " " .. tostring(listed.implants) .. " " .. tostring(listed.health), "nil nil true", "the tab list leaves them out and keeps Health")
    ViewpointUI.Legacy.active = true
    RVFUI.openTab("body")
    G.same(hubOpenId .. " " .. tostring(hubOpenArgs and hubOpenArgs.page), "rvf_health body", "opening the Body tab opens Health on its Body page")
    hubOpenId, hubOpenArgs = nil, nil
    ViewpointUI.Legacy.active = false

    local hinst = hubById.rvf_health.create(screen)
    local hp = hinst.panel
    pageCalls = {}
    hinst.open(hinst, { page = "body" })
    local bodyPage = hp.pagePanels.body
    G.same(hp.pageId .. " " .. tostring(bodyPage and bodyPage.parent == hp) .. " " .. tostring(bodyPage and bodyPage:getIsVisible()), "body true true",
        "Health opens on the page asked for, even while bleeding, and the page is a child of the Health panel")
    G.same(bodyPage.rvf.host .. " " .. table.concat(pageCalls, ","), "page show body", "the page knows it is hosted and is told it is shown")
    local _, top = hp:pageRect()
    G.same(top .. " " .. bodyPage.y .. " " .. bodyPage.width .. " " .. bodyPage.height, "58 58 1600 842", "it fills Health below the vitals line and the page strip")
    G.drawn = ""
    hp:render()
    G.same(G.drawn:find("|Wounds|Body|Implants and genetics", 1, true) ~= nil, true, "the strip names Wounds, then Health's pages")
    G.same(G.drawn:find("Body tab", 1, true) == nil and G.drawn:find("Treat now", 1, true) == nil, true, "with no Body tab button, and no wound cards under another page")
    G.same(G.drawn:find("Bleeding 1", 1, true) ~= nil, true, "the vitals line stays above every page")
    G.same(tostring(hp.badges.wounds) .. " " .. tostring(hp.badges.implants) .. " " .. tostring(hp.badges.body), "bad low nil",
        "a red dot on Wounds while a card says Treat now, and a page's own dot when it asks for one")
    local implantsHit
    for _, h in ipairs(hp.hits) do if h.kind == "page" and h.data == "implants" then implantsHit = h end end
    pageCalls = {}
    hp:onMouseDown(implantsHit.x + 2, implantsHit.y + 2)
    local implantsPage = hp.pagePanels.implants
    G.same(hp.pageId .. " " .. tostring(bodyPage:getIsVisible()) .. " " .. tostring(implantsPage and implantsPage:getIsVisible()), "implants false true", "a click on the strip switches pages")
    G.same(table.concat(pageCalls, ","), "hide body,show implants", "the page left is told it is hidden, the new one that it is shown")
    local scrolled = hp.scroll
    G.same(tostring(hp:onMouseWheel(1)) .. " " .. tostring(hp.scroll == scrolled), "false true", "the wheel leaves the wound list alone on another page")
    G.same(hp:onRightMouseUp(5, 5), false, "and so does a right-click")
    screen.popup = {}
    G.same(implantsPage:onMouseUp(1, 1), false, "a hosted page leaves clicks to Interface while its menu is open")
    screen.popup = nil
    G.same(implantsPage:onMouseUp(1, 1), true, "and gets them back once it closes")
    bodyDef.badge = function() error("broken badge") end
    hp:rebuild()
    G.same(tostring(hp.badges.body) .. " " .. tostring(RVFUI.stopped["badge body"]), "nil true", "a badge that fails shows no dot and is not asked again until the next start")
    bodyDef.badge = nil

    pageCalls = {}
    hinst.close(hinst)
    G.same(table.concat(pageCalls, ","), "hide implants", "closing the screen tells the open page")
    hinst.open(hinst, {})
    G.same(hp.pageId, "wounds", "while bleeding the Health key opens Wounds")
    local bleedingBody = player.getBodyDamage
    function player:getBodyDamage()
        local bd = bleedingBody(self)
        bd.getNumPartsBleeding = function() return 0 end
        return bd
    end
    hp:setPage("implants")
    hinst.close(hinst)
    hinst.open(hinst, {})
    G.same(hp.pageId, "implants", "with no bleeding it opens the page used last")
    hp:rebuild()
    G.same(hp.badges.wounds, "bad", "the Wounds dot stays while a card still says Treat now")
    player.getBodyDamage = bleedingBody
    local noBody = RVFUI.byId.body
    RVFUI.byId.body.isVisible = function() return false end
    hp:setPage("body")
    G.same(hp.pageId, "wounds", "a page that is hidden right now cannot be opened, Wounds shows instead")
    noBody.isVisible = nil
end

local Th = RVFUI.Theme
G.same(Th.fit("Carpentry", 63) .. "|" .. Th.fit("Carpentry and more", 98) .. "|" .. Th.fit("Carpentry", 20), "Carpentry|Carpentry a...|", "a long name is shortened to what fits, a short one stays whole")
for _, name in ipairs({ "window", "title", "inner" }) do
    local f = io.open("mods/Interface/RVFUI/42/" .. Th.tex[name], "rb")
    G.same(f ~= nil, true, "the " .. name .. " picture is our own")
    if f then f:close() end
end
G.same(Th.font(), UIFont.Small, "1080p keeps the small text")
local core1080 = getCore
getCore = function() return { getScreenWidth = function() return 2560 end, getScreenHeight = function() return 1440 end, getKey = function() return 23 end } end
G.same(Th.font(), UIFont.Medium, "1440p picks the next text size up by itself")
RVFUI.options.textSize = 2
G.same(Th.font(), UIFont.Small, "the Small choice keeps small text on a big screen")
RVFUI.options.textSize = 1
getCore = core1080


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
RVFUI.HubClear = { find = function() return G.pieces or {} end }
G.same(Mini.nearestLine(player), "Water tower 100 m N    Dollar Sign 2.1 km S", "the minimap lists the two nearest notes")
local function zed(x, y, z, seen)
    return { getX = function() return x end, getY = function() return y end, getZ = function() return z or 0 end, isDead = function() return false end,
        getTargetAlpha = function() return seen and 1 or 0 end }
end
local savedPos = { player.getX, player.getY, player.getZ, player.getPlayerNum, player.getVehicle }
function player:getVehicle() return nil end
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
    RVFUI_zombiesAround = function(list) return list end
    RVFUI_zombiesSensed = function(list) return list end
    G.same(#Mini.zombiesNear(player, mixed, "all", 70) .. #Mini.zombiesNear(player, mixed, "visible", 70), "11", "nor when our Java part does the search")
    G.same(Mini.zombiesNear(player, mixed, "visible", 70)[1].dist, 5, "which also knows how far each one is, for the warning arcs")
    RVFUI_zombiesAround, RVFUI_zombiesSensed = nil, nil
    ProjectALife = nil
end
do
    local crowd = {}
    for i = 1, 200 do crowd[i] = zed(i % 2 == 0 and 105 or 400, 100, 0, true) end
    local list = javaList(crowd)
    local scan, steps = Mini.newScan(player, list, 70), 1
    while not Mini.stepScan(scan) do steps = steps + 1 end
    G.same(steps .. " " .. #scan.out .. " " .. #Mini.zombiesNear(player, list, "all", 70), "4 100 100", "all nearby: 200 zombies are read 64 at a time over 4 updates, with the same dots as one pass")
    local shrinking = Mini.newScan(player, list, 70)
    Mini.stepScan(shrinking)
    for i = 200, 21, -1 do crowd[i] = nil end
    G.same(Mini.stepScan(shrinking), true, "a zombie list that shrinks during the read ends it without an error")
end
G.same(Mini.speedZoom(18, 0), 18, "standing still keeps your zoom")
G.same(Mini.speedZoom(18, 120), 16, "driving fast zooms the map out")
local back = Mini.decode(Mini.encode({ x = 10, y = 20, side = 300, zoom = 17.5, zombies = "all", line2 = "off", locked = true, opacity = 70, size = "large", fade = true }))
G.same(back.side .. back.zombies .. back.line2 .. tostring(back.locked) .. back.zoom .. back.opacity, "300allofftrue17.570", "minimap settings round-trip through the file")
G.same(Mini.decode({ "notes=0" }).line2 .. " " .. Mini.decode({ "notes=1" }).line2, "off turn", "an older settings file with the notes line off keeps the second line off")
local fresh = Mini.defaults()
G.same(fresh.frame .. " " .. fresh.buttons .. " " .. fresh.line1 .. " " .. fresh.line2, "bezel hover place turn",
    "it starts with the compass bezel, buttons while pointing, the street and town, then the next turn")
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
G.same(mp.line1, nil, "no street and town line before the roads and the town names are known")
G.same(mp.line2 ~= nil and mp.line2 == Mini.nearestLine(player, 1), true, "with no route, the second line under the map is the nearest note")
G.same(RVFUI.stopped["the lines under the minimap"], nil, "and reading them raised no error")
mp:place()
G.same(mp:getX() + mp:getWidth() <= 1920 and mp:getY() + mp:getHeight() <= 1080, true, "it starts bottom right on screen")
local function buttonNamed(id)
    for _, b in ipairs(mp:buttons()) do if b.id == id then return b end end
end
local function centre(b) return b.cx or b.x + b.w / 2, b.cy or b.y + b.h / 2 end
local plus = buttonNamed("zoomIn")
G.same(mp:hit(centre(plus)), "zoomIn", "the + stud on the ring is hit")
local z0 = Mini.settings.zoom
mp:onMouseDown(centre(plus))
G.same(Mini.settings.zoom, z0 + 0.5, "and zooms in")
files["RVFUI_minimap.txt"] = nil
mp:onMouseWheel(1)
G.same(Mini.settings.zoom, z0, "the wheel zooms out")
G.same(files["RVFUI_minimap.txt"], nil, "without writing the settings file on every notch")
Mini.saveIfDue(getTimestampMs() + 1000)
G.same(files["RVFUI_minimap.txt"] ~= nil, true, "but once the wheel has rested for a second")
local f = mp.f
G.same(f.kind == "bezel" and f.edge > 0 and mp:getWidth() == f.box and mp.inner:getX() == f.edge, true, "the bezel is a ring round the map, inside the minimap's own box")
local gx, gy = f.box - 3, f.box - 3
G.same(mp:hit(gx, gy), "grip", "the bottom right corner of the frame is the resize grip")
mp:onMouseDown(gx, gy)
local oldMouse = getMouseX
getMouseX = function() return mp:getAbsoluteX() + 400 end
local oldMouseY = getMouseY
getMouseY = function() return mp:getAbsoluteY() + 10 end
mp:onMouseMove(0, 0)
mp:onMouseUp(0, 0)
G.same(Mini.settings.side, 400 - 2 * mp.f.edge, "dragging the grip resizes the map, with the frame's corner under the mouse")
getMouseX, getMouseY = oldMouse, oldMouseY
f = mp.f
local gearStud, mapStud, lockStud = buttonNamed("settings"), buttonNamed("map"), buttonNamed("lock")
G.same(gearStud.cx > f.cx and gearStud.cy < f.cy and buttonNamed("zoomIn").cx > f.cx and mapStud.cx < f.cx and mapStud.cy > f.cy and lockStud.cx < f.cx and lockStud.cy < f.cy, true,
    "studs on the ring: settings top right, zoom on the right, world map bottom left, lock top left")
mp:onMouseDown(centre(lockStud))
G.same(tostring(Mini.settings.locked) .. " " .. tostring(mp:hit(f.box - 3, f.box - 3)), "true nil", "the lock stud locks it in place, and the grip goes")
mp:onMouseDown(centre(buttonNamed("lock")))
G.same(Mini.settings.locked, false, "and unlocks it again")
Mini.settings.buttons = "never"
G.same(mp:hit(centre(buttonNamed("zoomIn"))), nil, "with buttons set to Never there are no studs to hit")
Mini.settings.buttons = "hover"
mp.isMouseOver = function() return false end
G.same(mp:buttonsShown(), false, "and by default they show only while pointing at the map")
mp.isMouseOver = nil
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
local function optionEnding(m, tail) for _, o in ipairs(m.options) do if o.name:sub(-#tail) == tail then return o end end end
G.same(mmenu2.options[1].name .. "," .. tostring(optionNamed(mmenu2, "Route") ~= nil) .. tostring(optionNamed(mmenu2, "Zombie dots") ~= nil) .. tostring(optionNamed(mmenu2, "Look") ~= nil),
    "Settings...,truetruefalse", "the right-click menu starts with Settings, keeps routes and zombie dots, and the look moved to the settings window")
do
    local arcs = optionNamed(mmenu2, "Zombie warning arcs...")
    arcs.fn()
    G.same(arcs.sub == nil and RVFUI.Settings.showing("arcs"), true, "Zombie warning arcs... opens the warning arcs' page of the settings window")
    RVFUI.Settings.close()
end
G.same(optionEnding(mmenu2, "North up").notAvailable, true, "without the Java part, North up is greyed out")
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
mp.isMouseOver = function() return false end
G.drawn = ""
mp:render()
G.same(G.drawn:find("|N", 1, true) ~= nil and G.drawn:find("|E", 1, true) ~= nil, true, "compass letters are drawn on the ring")
G.same(G.drawn:find("|" .. mp.line2, 1, true) ~= nil, true, "and the line under the map")
do
    local function piece(x, y, w, h, away)
        return { getAbsoluteX = function() return mp:getX() + x end, getAbsoluteY = function() return mp:getY() + y end,
            getWidth = function() return w end, getHeight = function() return h end, isVisible = function() return not away end }
    end
    local f, plate = mp.f, {}
    local realPanel, line = Th.panel, mp.line1
    Th.panel = function(ui, tex, x, y, w) if ui == mp then plate = { x = x, right = x + w } end end
    local function drawnWith(...)
        G.pieces = { ... }
        mp:readSpan()
        mp:drawPlate(f)
        return plate
    end
    mp.line1 = "Dixie Highway (Route 31W), Muldraugh"
    local alone = drawnWith()
    local alongside = drawnWith(piece(alone.x - 10, f.box - 8, 32, 72))
    G.same(alongside.x >= alone.x + 22 and alongside.right <= f.box - f.pad, true, "a handle of another mod over the street name: the name moves beside it and stays under the map")
    G.same(drawnWith(piece(alone.x - 10, f.box - 8, 32, 72, true)).x, alone.x, "a hidden one moves nothing")
    G.same(drawnWith(piece(alone.x - 10, 10, 32, 72)).x, alone.x, "nor one beside the map, above the name")
    G.same(drawnWith(piece(alone.right - 10, f.box - 8, 32, 72)).right <= alone.right - 10, true, "one at the right end moves it to the left")
    G.same(drawnWith(piece(-50, f.box - 8, f.box + 100, 72)).x, alone.x, "one across the whole width leaves it where it was")
    mp.line1, Th.panel, G.pieces = line, realPanel, nil
    mp:readSpan()
end
G.quads = 0
mp:drawDots(mp:readLook())
mp:drawPlayer(player, mp:readLook())
G.same(G.quads, 3, "one zombie dot, the view cone and your arrow")
do
    local asked = {}
    RVFUI_mapDots = function(_, dots, look, half) asked.dots = #dots .. " " .. look.ex .. " " .. look.sy .. " " .. half end
    RVFUI_mapTicks = function(_, centre, radius) asked.ticks = centre == mp.f.cx and radius == mp.f.r end
    G.quads = 0
    mp:drawDots(mp:readLook())
    mp:drawBezel(mp.f, mp:readLook())
    G.same(asked.dots .. " " .. tostring(asked.ticks) .. " " .. G.quads, "1 2 2 3 true 1", "with our Java part the dots and the ring's marks are drawn there, only the heading notch here")
    RVFUI_mapDots, RVFUI_mapTicks = nil, nil
end
G.quads = 0
mp:drawBezel(mp.f, mp:readLook())
G.same(G.quads, 21, "the ring has a mark every 15 degrees between the letters, and the heading notch")
do
    local apex
    mp.quad = function(_, x1, y1) apex = { x = x1, y = y1 } end
    mp.yaw, mp.facing = 1.2, 1.2
    mp:drawBezel(mp.f, mp:readLook())
    G.same(math.abs(apex.x - mp.f.cx) < 0.01 and apex.y < mp.f.cy, true, "while the map turns with you the heading notch stays at the top")
    mp.yaw, mp.facing = nil, 0
    mp:drawBezel(mp.f, mp:readLook())
    G.same(apex.x > mp.f.cx and math.abs(apex.y - mp.f.cy) < 0.01, true, "north up, it moves round the ring to where you face")
    mp.quad = nil
end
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
G.same(table.concat(G.stencils, ","), "circle " .. mp.inner:getWidth() .. ",clear", "round: the map is cut to a circle and the cut ends before the ring is drawn")
G.same(G.innerStencil, false, "and the map's own square cut is off")
G.same(mp:inMap(mp.inner:getX() + 2, mp.inner:getY() + 2), false, "a corner is outside the round map")
Mini.settings.frame = "thin"
mp:place()
local thinMap = buttonNamed("map")
G.same(mp:hit(thinMap.x + 2, thinMap.y + 2) .. " " .. tostring(thinMap.x < mp.f.cx and thinMap.y > mp.f.cy), "map true",
    "with the thin frame the square buttons come back, M on the rim bottom left")
G.same(mp.f.edge .. " " .. tostring(buttonNamed("settings") ~= nil), "3 true", "a 3 pixel rim, with a settings button too")
G.drawn = ""
mp:render()
G.same(G.drawn:find("|N", 1, true) ~= nil, true, "and the letters inside the map")
Mini.settings.frame = "bezel"
Mini.settings.shape = "square"
G.stencils = {}
mp:prerender()
mp:render()
G.same(#G.stencils .. tostring(G.innerStencil), "0true", "square: no circle, the map keeps its own cut")
G.quads = 0
mp:drawBezel(mp.f, mp:readLook())
G.same(G.quads, 21, "and its bezel gets the same marks along the edge")
Mini.settings.shape = "round"

G.same(math.abs(Mini.ease(3.1, -3.1, 100000) - -3.1) < 0.001, true, "turning eases the short way round, across south")
G.same(math.abs(Mini.wrap(Mini.ease(3.1, -3.1, 100) - math.pi)) < 0.05, true, "and halfway after a moment")
G.same(Mini.tiltFor("driving", true) > 0 and Mini.tiltFor("driving", false) == 0 and Mini.tiltFor("off", true) == 0, true, "tilt: only while driving by default")
local roundTrip = Mini.decode(Mini.encode({ x = 1, y = 2, side = 200, zoom = 18, zombies = "visible", locked = false,
    view = "north", drive = "camera", shape = "square", tilt = "always", ahead = false }))
G.same(roundTrip.view .. roundTrip.drive .. roundTrip.shape .. roundTrip.tilt .. tostring(roundTrip.ahead), "northcamerasquarealwaysfalse", "view, vehicle, shape, tilt and ahead round-trip")
local looks = Mini.decode(Mini.encode({ x = 1, y = 2, side = 200, zoom = 18, frame = "none", buttons = "always", line1 = "off", line2 = "grid",
    speedZoom = false, alife = false, symbols = false }))
G.same(looks.frame .. looks.buttons .. looks.line1 .. looks.line2 .. tostring(looks.speedZoom) .. tostring(looks.alife) .. tostring(looks.symbols),
    "nonealwaysoffgridfalsefalsefalse", "frame, buttons, both lines and the map ticks round-trip")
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
local northUp = optionEnding(mmenu3, "North up")
G.same(tostring(northUp.notAvailable) .. " " .. northUp.name, "nil [x] North up", "with the Java part, North up can be picked, ticked while it is on")
northUp.fn()
G.same(Mini.settings.view, "camera", "and picking it again turns the map with you")
RVFUI_setMapView, RVFUI_clearMapView, RVFUI_cameraYaw, RVFUI_vehicleYaw = nil, nil, nil, nil
player.getForwardDirection, player.getVehicle = oldForward, oldVehicle

G.same(Mini.secondLine(player, "off", 100, 100), nil, "line 2 can be off")
G.same(Mini.secondLine(player, "note", 100, 100), Mini.nearestLine(player, 1), "or the nearest map note")
G.same(Mini.secondLine(player, "grid", 100, 100), nil, "a grid reference needs the MGRS mod")
SandboxVars = { MGRS = { style = 1 } }
G.same(Mini.secondLine(player, "grid", 100, 100) ~= nil, true, "and shows with it")
SandboxVars = nil
do
    local Route = RVFUI.Route
    local oldGuidance, oldLines = Route.guidance, Route.lines
    Route.guidance = function() return {} end
    Route.lines = function() return "40 m  Left onto Main St", "then right onto Elm St" end
    G.same(Mini.secondLine(player, "turn", 100, 100), "40 m  Left onto Main St", "on a route line 2 is the next turn")
    Route.guidance, Route.lines = oldGuidance, oldLines
end

do
    local Settings = RVFUI.Settings
    G.same(Settings.page("minimap") == Mini.PAGE and Settings.pages[1] == Mini.PAGE, true, "the minimap has the first page of the RVF HUD settings window")
    local pageCount = #Settings.pages
    Settings.addPage(Mini.PAGE)
    G.same(#Settings.pages, pageCount, "a page added again is kept once")
    mp:place()
    mp:onMouseDown(centre(buttonNamed("settings")))
    local sw = Settings.window
    G.same(Settings.isOpen() and sw.pageId, "minimap", "the gear stud opens it on the minimap page")
    G.same(sw.wantKeyEvents, true, "and it listens for Esc")
    local function show()
        sw:prerender()
        G.drawn = ""
        sw:render()
    end
    local function hitFor(kind, label, id)
        for _, h in ipairs(sw.hits) do
            if h.kind == kind and (label == nil or (h.row and h.row.label == label)) and (id == nil or h.id == id) then return h end
        end
    end
    show()
    G.same(G.drawn:find("|RVF HUD settings", 1, true) ~= nil and G.drawn:find("|Frame", 1, true) ~= nil and G.drawn:find("|Shape", 1, true) ~= nil, true,
        "it draws its title, the page's sections and their lines")
    local lefts, columns = {}, 0
    for _, item in ipairs(sw.items) do
        if item.kind == "head" and not lefts[item.x] then lefts[item.x], columns = true, columns + 1 end
    end
    G.same(columns, 2, "at 1080p the sections sit in two columns")
    local thin = hitFor("choice", "Frame", "thin")
    Mini.saveAt = nil
    sw:onMouseDown(thin.x + 2, thin.y + 2)
    G.same(Mini.settings.frame .. " " .. tostring(Mini.saveAt ~= nil), "thin true", "picking Thin line changes the frame at once and saves it a moment later")
    G.same(hitFor("choice", "View"), nil, "without the Java part the View choices cannot be clicked")
    G.same(G.drawn:find("|Turning the map needs", 1, true) ~= nil, true, "and the line says why")
    G.same(hitFor("tick", "A-Life people") == nil and G.drawn:find("|Needs the A-Life NPCs on Map mod.", 1, true) ~= nil, true,
        "A-Life people is greyed out without A-Life NPCs on Map, and says so")
    local fadeRow = hitFor("tick", "Fade when nothing changes")
    local wasFade = Mini.settings.fade
    sw:onMouseDown(fadeRow.x + 2, fadeRow.y + 2)
    G.same(Mini.settings.fade, not wasFade, "a click anywhere on a tick line flips it")
    local size = hitFor("slider", "Map size")
    sw:onMouseDown(size.x0 + size.tw, size.y + 2)
    G.same(Mini.settings.side .. " " .. tostring(sw.captured), "700 true", "the Map size slider at its end gives the largest map, and holds the mouse while dragged")
    G.mouseX = size.x0 + size.tw / 2
    sw:onMouseMove()
    sw:onMouseUp()
    G.mouseX = nil
    G.same(Mini.settings.side .. " " .. tostring(sw.captured), "410 false", "dragged to the middle it stops on a step, and lets go")
    G.same(Settings.snap({ min = 120, max = 700, step = 2 }, 333.3) .. " " .. Settings.snap({ min = 20, max = 100, step = 5 }, 3), "334 20",
        "slider values snap to their steps and stay in range")
    sw:onMouseWheel(100)
    show()
    G.same(sw.scroll, math.max(0, sw.contentH - sw.bodyH), "the wheel scrolls the page, never past its end")
    G.same(hitFor("choice", "Line 2", "grid") == nil and hitFor("choice", "Line 2", "note") ~= nil, true,
        "Grid reference waits for the MGRS mod, the other lines can be picked")
    G.same(tostring(sw:isKeyConsumed(Keyboard.KEY_ESCAPE)) .. tostring(sw:isKeyConsumed(Keyboard.KEY_TAB)), "truefalse",
        "while it is open it keeps Esc from the pause menu, other keys go to the game")
    sw:onKeyRelease(Keyboard.KEY_ESCAPE)
    G.same(Settings.isOpen(), false, "Esc closes it")
    mmenu2.options[1].fn()
    G.same(Settings.isOpen(), true, "Settings... in the right-click menu opens it too")
    show()
    local reset = hitFor("reset")
    sw:onMouseDown(reset.x + 2, reset.y + 2)
    G.same(Mini.settings.frame .. " " .. Mini.settings.side, "bezel -1", "Reset the minimap puts every minimap setting back")
    show()
    local close = hitFor("close")
    sw:onMouseDown(close.x + 2, close.y + 2)
    G.same(Settings.isOpen(), false, "the X closes it")
    Settings.open("minimap")
    show()
    local oldMX, oldMY = getMouseX, getMouseY
    sw:onMouseDown(20, 5)
    getMouseX = function() return 320 end
    getMouseY = function() return 55 end
    sw:onMouseMove()
    sw:onMouseUp()
    getMouseX, getMouseY = oldMX, oldMY
    local ex, ey = RVFUI.Float.clampToScreen(sw, 300, 50)
    show()
    G.same(sw:getX() .. "," .. sw:getY() .. " " .. tostring(Settings.x) .. "," .. tostring(Settings.y), ex .. "," .. ey .. " " .. ex .. "," .. ey,
        "dragging the title moves it, and it stays there")
    show()
    local moodles
    for _, h in ipairs(sw.hits) do if h.kind == "page" and h.id == "moodles" then moodles = h end end
    sw:onMouseDown(moodles.x + 2, moodles.y + 2)
    show()
    G.same(sw.pageId .. " " .. tostring(hitFor("reset") ~= nil) .. " " .. tostring(hitFor("choice", "Show") ~= nil) .. " "
        .. tostring(G.drawn:find("|The RVF moodles are off in Mod Options.", 1, true) ~= nil), "moodles false false true",
        "the rail switches to another piece's page; with that piece off in Mod Options it is greyed and says so")
    local XPF = RVFUI.XPFeed
    XPF.panel = { nextPoll = 0, dropHidden = function() end }
    Settings.open("xp")
    show()
    local chip = hitFor("chip", "Crafting", "Cooking")
    sw:onMouseDown(chip.x + 2, chip.y + 2)
    G.same(XPF.settings.off.Cooking, true, "on the XP feed's page a click on a lit skill switches it off")
    show()
    chip = hitFor("chip", "Crafting", "Cooking")
    sw:onMouseDown(chip.x + 2, chip.y + 2)
    G.same(tostring(XPF.settings.off.Cooking) .. " " .. tostring(hitFor("reset") ~= nil), "nil true", "and another click on it switches it back on")
    XPF.panel = nil
    Settings.addPage({ id = "first", title = "First", order = 5, sections = {} })
    local ids = {}
    for _, page in ipairs(Settings.pages) do ids[#ids + 1] = page.id end
    G.same(table.concat(ids, " "), "first minimap moodles xp arcs", "pages are listed in their order")
    table.remove(Settings.pages, 1)
    G.fire("OnPlayerDeath", player)
    G.same(Settings.window, nil, "dying closes the window for good")
    Settings.x, Settings.y = nil, nil
end
RVFUI.options.hudMinimap = false
Mini.ensure()
G.same(Mini.panel, nil, "switching it off removes it")
player.getX, player.getY, player.getZ, player.getPlayerNum, player.getVehicle = savedPos[1], savedPos[2], savedPos[3], savedPos[4], savedPos[5]
getCell = oldGetCell
ISWorldMap.ToggleWorldMap = gameToggle

do
    local Place = RVFUI.Place
    local oldGetText = getText
    getText = nil
    G.same(Place.townName("MapLabel_WestPoint") .. ", " .. Place.townName("MapLabel_Muldraugh"), "West Point, Muldraugh", "a town label without a translation still reads as a name")
    getText = function(key) return key == "MapLabel_EchoCreek" and "ECHO<br>CREEK" or key end
    G.same(Place.townName("MapLabel_EchoCreek"), "Echo Creek", "the game's capital letters and line breaks are tidied")
    getText = oldGetText
    local function annotations(mapUI)
        local api = mapUI.javaObject:getAPIv3()
        local symbols = api:getSymbolsAPIv2()
        local m = symbols:addUntranslatedText("MapLabel_Muldraugh", "text-town", 10754, 9926)
        m:setRGBA(0, 0, 0, 1)
        m:setAnchor(0.5, 0.5)
        m:setScale(4.5)
        symbols:addUntranslatedText("MapLabel_Louisville", "text-town", 13077, 2238):setScale(10.0)
        symbols:addUntranslatedText("MapLabel_EchoCreek", "text-town", 3589, 10952):setScale(4.0)
        symbols:addUntranslatedText("Ohio River", "text-water", 12000, 1500):setScale(6)
        api:setBoolean("Anything", true)
    end
    local oldReload = reloadLuaFile
    local read = {}
    reloadLuaFile = function(file) read[#read + 1] = file; return annotations end
    local towns = Place.readTowns()
    G.same(#towns .. " " .. tostring(read[1]), "3 media/maps/Muldraugh, KY/worldmap-annotations.lua",
        "town names come from each map's annotations, read as the world map reads them; rivers and other labels are left out")
    local byName = {}
    for _, t in ipairs(towns) do byName[t.name] = t end
    G.same(byName.Muldraugh.reach .. " " .. math.floor(byName.Louisville.reach) .. " " .. tostring(byName["Echo Creek"] ~= nil), "1200 2666 true",
        "a city's bigger label reaches further")
    reloadLuaFile = function() error("broken annotations") end
    G.same(#Place.readTowns() .. " " .. tostring(RVFUI.stopped["town names from Muldraugh, KY"]), "0 true", "a map whose annotations fail is skipped")
    RVFUI.stopped["town names from Muldraugh, KY"] = nil
    reloadLuaFile = oldReload

    local oldWorld = getWorld
    local function building(x, y, basement)
        return { getX = function() return x - 6 end, getX2 = function() return x + 6 end, getY = function() return y - 5 end, getY2 = function() return y + 5 end,
            isBasement = function() return basement == true end }
    end
    local houses = {}
    for i = 0, 5 do houses[#houses + 1] = building(11640 + i * 4, 9926) end
    for i = 0, 5 do houses[#houses + 1] = building(10754 + i * 4, 10926, i > 0) end
    for i = 1, 600 do houses[#houses + 1] = building(3000 + i * 200, 3000) end
    getWorld = function() return { getMetaGrid = function() return { getBuildings = function() return javaList(houses) end } end } end
    local plainReload, keptLog, logged = reloadLuaFile, RVFUI.log, nil
    reloadLuaFile, RVFUI.log = function() end, function(text) logged = text end
    Place.towns, Place.kept, Place.built = nil, nil, nil
    Place.town(10754, 9926, 0)
    G.same(logged, "town names: 0 read from the map", "a map that gives no town names says so in the log")
    reloadLuaFile, RVFUI.log = plainReload, keptLog
    Place.towns, Place.kept, Place.built = towns, nil, nil
    G.same(tostring(Place.countBuildings()) .. " " .. tostring(Place.countBuildings()), "false true", "the map's buildings are counted a few hundred at a time")
    G.same(Place.isBuiltUp(11650, 9920), true, "six buildings around you are a town")
    G.same(Place.isBuiltUp(10760, 10926), false, "one house and its basements are not")
    G.same(Place.town(10754 + 900, 9926, 0), "Muldraugh", "among a town's buildings the nearest town label in reach names the town")
    G.same(Place.town(10754 + 990, 9926, 5000), "Muldraugh", "just outside them the name stays a moment")
    G.same(Place.town(10754 + 1100, 9926, 30000), nil, "but not for long out in the country")
    G.same(Place.town(10754 + 100, 9926 + 50, 30000), "Muldraugh", "right by a town's label its name shows even with few buildings round it")

    local Roads = RVFUI.Roads
    local oldState, oldStreetAt = Roads.state, Roads.streetAt
    local asked
    Roads.state = "ready"
    Roads.streetAt = function(_, _, reach, noRail) asked = reach .. " " .. tostring(noRail); return "Main St" end
    G.same(Place.line(10800, 9926, false, 40000), "Main St, Muldraugh", "the line under the map: the street you are on, then the town")
    G.same(asked, "10 false", "on foot it looks 10 tiles round you, railroads included")
    Place.line(10800, 9926, true, 40000)
    G.same(asked, "18 true", "driving it looks 18 tiles round and leaves the railroad out")
    Roads.streetAt = function() return "" end
    G.same(Place.line(10800, 9926, false, 40000), "Muldraugh", "without a named street it is just the town")
    Roads.state = "building"
    G.same(Place.line(20000, 20000, false, 99000), nil, "and nothing out in the wild before the roads are read")
    Roads.state, Roads.streetAt = oldState, oldStreetAt
    getWorld = oldWorld
    Place.towns, Place.kept, Place.built = nil, nil, nil
end

RVFUI.openWindow()
local win
for _, c in ipairs(G.windowsSeen or {}) do win = c end
G.same(RVFUI.windowOpen(), true, "the window opens on its first tab")
local w = G.window
G.drawn = ""
w:prerender()
G.same(G.drawn:find("|Map notes", 1, true) ~= nil and G.drawn:find("|Inventory", 1, true) == nil, true, "tabs are named across the top, with no inventory of ours among them")
G.same(G.drawn:find("closes", 1, true), nil, "and no Tab hint, since Tab is the inventory key now")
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

RVFUI.openWindow("implants")
local healthPanel = w.panels.health
G.same(w.activeId .. " " .. tostring(healthPanel and healthPanel.pageId), "health implants", "in the RVF window too, a hosted tab opens Health on its page")
G.drawn = ""
w:prerender()
G.same(G.drawn:find("|Implants", 1, true) == nil and G.drawn:find("|Health", 1, true) ~= nil, true, "and the window's tab row has Health but no tab for its pages")
RVFUI.closeWindow()

do
    local realLog, said = RVFUI.log, {}
    RVFUI.log = function(text) said[#said + 1] = text end
    RVFUI.openWindow("implants")
    RVFUI.closeWindow()
    RVFUI.closeWindow()
    G.same(table.concat(said, ", "), "health opened, implants opened, health closed, implants closed", "the log names each screen once as it opens and closes")
    said = {}
    Settings.open("moodles")
    Settings.open("xp")
    Settings.close()
    Settings.close()
    G.same(table.concat(said, ", "), "HUD settings opened, HUD settings closed", "and the HUD settings window")
    local line = RVFUI.settingsLine()
    G.same(tostring(line:find("settings: ", 1, true)) .. " " .. tostring(line:find("hudMinimap=", 1, true) ~= nil), "1 true", "one line names every setting in use")
    RVFUI.log = realLog
end

do
    require "RVFUI/Inventory"
    local Inv = RVFUI.Inventory
    Inv.install()
    G.same(tostring(Inv.installed) .. " " .. tostring(Inv.active()), "nil false", "without Interface the inventory leaves everything alone")
    local function wornItem(name, hidden) return { name = name, isHidden = function() return hidden end } end
    local seen = Inv.withoutHidden({ legs = { wornItem("jeans", false) }, other = { wornItem("limb", true), wornItem("limb", true) }, tee = { wornItem("limb", true), wornItem("shirt", false) } })
    G.same(tostring(seen.other) .. " " .. #seen.legs .. " " .. #seen.tee .. seen.tee[1].name, "nil 1 1shirt", "worn pieces a mod hides from the player get no slot in the inventory")
    local kept = Inv.decode(Inv.encode({ layout = "plain", view = "rows", proximity = true }))
    G.same(kept.layout .. " " .. kept.view .. " " .. tostring(kept.proximity), "plain rows true", "the inventory settings survive saving")
    local odd = Inv.decode({ "layout=other", "view=9" })
    G.same(odd.layout .. " " .. odd.view .. " " .. tostring(odd.proximity), "new tiles false", "and a broken file gives the standard ones")

    local rows = { { kind = "header" } }
    for i = 1, 7 do rows[#rows + 1] = { kind = "item" } end
    rows[#rows + 1] = { kind = "header" }
    rows[#rows + 1] = { kind = "item" }
    local function placed(view)
        Inv.settings.view = view
        local list = { w = 700, rows = rows }
        Inv.rects(list)
        local clash
        for i, a in ipairs(list.rects) do
            if a.x < 0 or a.x + a.w > list.w or a.y + a.h > list.content then clash = "outside " .. i end
            for j = i + 1, #list.rects do
                local b = list.rects[j]
                if a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h then clash = i .. " over " .. j end
            end
        end
        return tostring(clash) .. " " .. #list.rects .. " " .. tostring(list.rects[2].y == list.rects[3].y)
    end
    G.same(placed("tiles"), "nil 10 true", "tiles stand side by side, none over another or outside the list")
    G.same(placed("rows"), "nil 10 false", "the compact list has one item per line")
    Inv.settings.view = "tiles"

    local cells = {}
    for _, id in ipairs({ "head", "face", "outer", "back", "belt", "feet", "tail", "wings" }) do cells[#cells + 1] = { kind = "wear", slot = id } end
    cells[#cells + 1] = { kind = "hand", hand = "primary" }
    cells[#cells + 1] = { kind = "hand", hand = "secondary" }
    for i = 1, 9 do cells[#cells + 1] = { kind = "attach" } end
    local panel = { x = 20, y = 60, w = 560, h = 900, cells = cells }
    Inv.placeSlots(panel)
    local bad
    for i, a in ipairs(cells) do
        if not a.x or a.x < panel.x or a.x + a.w > panel.x + panel.w or a.y + a.h > panel.y + panel.h then bad = "cell " .. i .. " outside" end
        for j = i + 1, #cells do
            local b = cells[j]
            if a.x and b.x and a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h then bad = i .. " over " .. j end
        end
    end
    G.same(tostring(bad), "nil", "every slot has its own place inside the panel, also slots other mods add")

    local lines = { x = 1300, y = 1240 }
    G.same(Inv.belowLines(2100, 1150, 200, lines, 1440) .. " " .. Inv.belowLines(1160, 1196, 170, lines, 1440), "1150 1246", "a wide item text goes below the card's numbers, a narrow one stays beside them")
    G.same(Inv.belowLines(1160, 1100, 260, lines, 1440), 1180, "and it never runs off the screen")
end

do
    local saved = { getSpecificPlayer, UIManager, CharacterStat, getCore, getTimestampMs }
    local function stat(id, top) return { id = id, getMinimumValue = function() return 0 end, getMaximumValue = function() return top end } end
    CharacterStat = { THIRST = stat("thirst", 1), ENDURANCE = stat("endurance", 1), PAIN = stat("pain", 100) }
    getCore = function() return { getScreenWidth = function() return 2560 end, getScreenHeight = function() return 1440 end } end
    local clock = 5000000
    getTimestampMs = function() return clock end
    local stats, wounds, health = { thirst = 0.4, endurance = 0.75, pain = 30 }, {}, 70
    for i = 0, 16 do
        wounds[i + 1] = makePart(i)
        wounds[i + 1].getWoundInfectionLevel = function() return 0 end
        wounds[i + 1].isDeepWounded = function() return false end
    end
    wounds[4].f.bleeding = true
    local man = { isDead = function() return false end, isFemale = function() return true end, getPerkLevel = function() return 3 end,
        getStats = function() return { get = function(_, id) return stats[id.id] end } end,
        getBodyDamage = function() return { getHealth = function() return health end, getBodyParts = function() return G.list(wounds) end } end }
    getSpecificPlayer = function() return man end
    local cards = {}
    local realMoodles, realHide, realCustom, realGame = RVFUI.HUD.readMoodles, RVFUI.HUD.hideGameMoodles, RVFUI.HUD.giveBackCustomMoodles, RVFUI.HUD.giveBackGameMoodles
    local moodles = "shown"
    RVFUI.HUD.readMoodles = function(_, _, every) return every and cards or {} end
    RVFUI.HUD.hideGameMoodles = function() moodles = "hidden" end
    RVFUI.HUD.giveBackCustomMoodles = function() end
    RVFUI.HUD.giveBackGameMoodles = function() moodles = "shown" end

    local before = G.events.OnGameStart and #G.events.OnGameStart or 0
    dofile(ROOT .. "RVFUI/Vitals.lua")
    local Vitals = RVFUI.Vitals
    local ring, hiddenRing, other = Base:new(0, 0, 64, 64), Base:new(0, 0, 64, 64), Base:new(0, 0, 9, 9)
    ring.Type, hiddenRing.Type, other.Type = "MS_ThirstIndicator", "MS_HungerIndicator", "Other"
    mhpHandle = Base:new(0, 0, 100, 240)
    local all = { ring, hiddenRing, other, mhpHandle }
    for _, el in ipairs(all) do
        el.shown = el ~= hiddenRing
        el.getTable = function(self) return self end
        el.isVisible = function(self) return self.shown end
        el.setVisible = function(self, v) self.shown = v end
    end
    UIManager = { getUI = function() return G.list(all) end }
    local function shown() return tostring(ring.shown) .. " " .. tostring(hiddenRing.shown) .. " " .. tostring(other.shown) .. " " .. tostring(mhpHandle.shown) .. " " .. moodles end
    local draw = G.events.OnPreUIDraw[#G.events.OnPreUIDraw]
    G.events.OnGameStart[#G.events.OnGameStart]()
    G.check(#G.events.OnGameStart > before, "the status block starts with the game")
    draw()
    G.same(tostring(Vitals.active()) .. " " .. shown(), "true false false true false hidden", "while it is on, Mini Health, the other rings and the moodles step aside")
    G.same(RVFUI.HUD.readMoodles(man, 0)[1], nil, "our moodle column has nothing to draw")

    cards = { { name = "THIRST", level = 2, title = "Thirsty", lines = { "Thirsty", "Drink" }, good = false },
        { name = "ENDURANCE", level = 1, title = "High Exertion", lines = {}, good = false },
        { name = "INJURED", level = 3, title = "Injured", lines = {}, good = false },
        { name = "FOOD_EATEN", level = 1, title = "Fed", lines = {}, good = true },
        { name = "BLEEDING", level = 1, title = "Bleeding", lines = {}, good = false, urgent = true } }
    local function rows()
        local out = {}
        for _, row in ipairs(Vitals.rows(man, clock)) do out[#out + 1] = row.title .. (row.trend and " " .. row.trend or "") end
        return table.concat(out, ", ")
    end
    G.same(rows(), "Bleeding, Thirsty, High Exertion, Fed", "the worst stands next to the body, bleeding before all, and wounds are on the body instead")
    G.same(Vitals.share(man, cards[1]) .. " " .. Vitals.share(man, cards[2]) .. " " .. Vitals.share(man, cards[5]), "0.4 0.25 0.25", "rings show how bad it is, from the game's own numbers where it has them")
    clock, stats.thirst, stats.endurance = clock + 30000, 0.43, 0.85
    G.same(rows(), "Bleeding, Thirsty up, High Exertion down, Fed", "an arrow says which way each one goes")
    clock = clock + 61000
    rows()
    clock = clock + 61000
    G.same(rows(), "Bleeding, Thirsty, High Exertion, Fed", "and goes away when nothing changed for a minute")
    Vitals.settings.mild = "hide"
    G.same(rows(), "Bleeding, Thirsty", "mild ones can be hidden, bleeding never")
    Vitals.settings.mild = "show"

    local panel = Vitals.panel
    clock = clock + 2000
    panel:prerender()
    G.same(panel.looks[3] and panel.looks[3].text, "bleeding", "the wound colours its part of the body")
    G.same(panel.y + panel.height, 1440 - math.floor(28), "it stands at the bottom left")
    G.drawn = ""
    G.mouseX, G.mouseY = panel:ringAt(1)
    panel:render()
    G.mouseX, G.mouseY = nil, nil
    G.same(tostring(RVFUI.stopped["status block"]) .. " " .. tostring(G.drawn:find("Bleeding", 1, true) ~= nil), "nil true", "it draws without an error, and pointing at a ring names it")
    local many = {}
    for i = 1, 8 do many[i] = {} end
    panel.rows = many
    panel:place()
    local x1, y1 = panel:ringAt(1)
    local x7, y7 = panel:ringAt(7)
    G.same(tostring(x1 == x7 and y7 < y1) .. " " .. panel.height, "true 256", "more than six stand in a second row, and the block gets no taller")
    panel.nextRead = 0
    panel:prerender()
    local wide = panel.width
    cards = {}
    clock = clock + 2000
    panel:prerender()
    G.check(panel.width < wide / 2, "with no problem only the body and the health bar are left")

    local opened, realOpen = nil, RVFUI.openTab
    RVFUI.openTab = function(id, how) opened = id .. " " .. how.page end
    panel:onMouseDown(60, 150)
    panel:onMouseUp(60, 150)
    G.same(opened, "health wounds", "a click opens Health on Wounds")
    RVFUI.openTab = realOpen
    local kept = Vitals.decode(Vitals.encode(Vitals.settings))
    G.same(tostring(kept.on) .. " " .. kept.mild .. " " .. kept.x .. " " .. kept.y, "true show -1 -1", "its settings are saved")
    local column = RVFUI.options.hudMoodles
    RVFUI.options.hudMoodles = false
    Vitals.settings.on = false
    draw()
    RVFUI.options.hudMoodles = column
    G.same(shown(), "true false true true shown", "switched off, all of them come back, except what was already hidden")

    mhpHandle = nil
    RVFUI.HUD.readMoodles, RVFUI.HUD.hideGameMoodles, RVFUI.HUD.giveBackCustomMoodles, RVFUI.HUD.giveBackGameMoodles = realMoodles, realHide, realCustom, realGame
    getSpecificPlayer, UIManager, CharacterStat, getCore, getTimestampMs = saved[1], saved[2], saved[3], saved[4], saved[5]
end

G.finish()
