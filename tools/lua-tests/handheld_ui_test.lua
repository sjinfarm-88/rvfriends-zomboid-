local G = dofile("tools/lua-tests/game.lua")
local ROOTS = { "mods/Interface/RVFUI/42/media/lua/client/", "mods/Careers/RVFHandheld/42/media/lua/shared/", "mods/Careers/RVFHandheld/42/media/lua/client/" }
local SCREEN_W, SCREEN_H = 2560, 1440

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFHandheld/Actions") then return end
    for _, root in ipairs(ROOTS) do
        local file = io.open(root .. name .. ".lua")
        if file then
            file:close()
            dofile(root .. name .. ".lua")
        end
    end
end

-- Every draw call is kept, so a test can read the screen; HANDHELD_PICTURE names a file that gets them for a picture
local calls = {}
local function record(kind, ui, ...)
    local ax, ay = ui:getAbsoluteX(), ui:getAbsoluteY()
    calls[#calls + 1] = { kind = kind, ax = ax, ay = ay, ... }
end

local Base = { Type = "Base" }
Base.__index = Base
function Base:derive(name)
    local class = setmetatable({}, self)
    class.__index = class
    class.Type = name
    return class
end
function Base.new(class, x, y, w, h)
    return setmetatable({ x = x or 0, y = y or 0, width = w or 0, height = h or 0, visible = true, children = {} }, class)
end
function Base:initialise() end
function Base:instantiate() self.javaObject = {} end
function Base:addChild(child) child.parent = self end
for _, field in ipairs({ "X", "Y", "Width", "Height" }) do
    Base["set" .. field] = function(self, value) self[field:lower()] = value end
    Base["get" .. field] = function(self) return self[field:lower()] end
end
function Base:setVisible(value) self.visible = value end
function Base:getIsVisible() return self.visible end
function Base:getAbsoluteX() return self.x end
function Base:getAbsoluteY() return self.y end
function Base:getMouseX() return G.mouseX or -100 end
function Base:getMouseY() return G.mouseY or -100 end
function Base:isMouseOver() return true end
function Base:addToUIManager() end
function Base:removeFromUIManager() end
function Base:setCapture() end
for _, name in ipairs({ "drawRect", "drawRectBorder", "drawLine", "drawPolygon", "setStencilRect", "clearStencilRect", "drawTextureScaled", "drawText",
    "drawTextRight" }) do
    Base[name] = function(self, ...) record(name, self, ...) end
end
ISUIElement = Base
ISPanel = Base:derive("ISPanel")
ISToolTip = Base:derive("ISToolTip")
ISCollapsableWindow = Base:derive("ISCollapsableWindow")
ISTextEntryBox = Base:derive("ISTextEntryBox")
function ISTextEntryBox.new(class, text, x, y, w, h)
    local box = Base.new(class, x, y, w, h)
    box.text = text
    return box
end
function ISTextEntryBox:setClearButton() end
function ISTextEntryBox:setPlaceholderText() end
function ISTextEntryBox:getInternalText() return self.text end

local FONT_HEIGHT = { S = 18, M = 24, L = 32, T = 42 }
UIFont = { Small = "S", Medium = "M", Large = "L", Title = "T" }
function getTextManager()
    return { getFontHeight = function(_, font) return FONT_HEIGHT[font] end,
        MeasureStringX = function(_, font, text) return math.floor(#text * FONT_HEIGHT[font] * 0.42) end }
end
function getCore()
    return { getScreenWidth = function() return SCREEN_W end, getScreenHeight = function() return SCREEN_H end, getKey = function() return 0 end }
end
Keyboard = { KEY_NONE = 0, KEY_TAB = 15 }
KeybindId = {}
function getTexture(path) return { path = path } end
local now = 1000
function getTimestampMs() return now end
local clock = {}
function clock:getWorldAgeHours() return 9 end
function clock:getHour() return 14 end
function clock:getMinutes() return 5 end
function getGameTime() return clock end
function isMultiplayer() return false end
function getActivatedMods() return { contains = function() return false end } end
function instanceof(thing, class) return type(thing) == "table" and thing.classes ~= nil and thing.classes[class] == true end
HaloTextHelper = { addGoodText = function(_, text) G.halo = text end }
local modOptions = {}
PZAPI = { ModOptions = { getOptions = function(_, id) return modOptions[id] end, create = function(_, id)
    local options = { values = {} }
    function options:addKeyBind(name, _, key) self.values[name] = key end
    function options:addTickBox(name, _, on) self.values[name] = on end
    function options:addSlider(name, _, _, _, _, value) self.values[name] = value end
    function options:addComboBox(name) self.values[name] = 1 return { addItem = function() end } end
    function options:getOption(name) return { getValue = function() return self.values[name] end } end
    modOptions[id] = options
    return options
end } }

local texts = {}
for key, value in io.open("mods/Careers/RVFHandheld/42/media/lua/shared/Translate/EN/UI.json"):read("*a"):gmatch('"([%w_]+)": "(.-)",?\n') do texts[key] = value end
local missing = {}
function getText(key, ...)
    local text, args = texts[key], { ... }
    if not text then
        missing[#missing + 1] = key
        return key
    end
    local plain = text:gsub("%%%%", ""):gsub("%%(%d)", function(i)
        if args[tonumber(i)] == nil then G.check(false, key .. " misses value " .. i) end
        return ""
    end)
    if plain:find("%%") then G.check(false, key .. " has a lone percent sign, which the game logs as an error") end
    return (text:gsub("%%%%", "\1"):gsub("%%(%d)", function(i) return tostring(args[tonumber(i)]) end):gsub("\1", "%%"))
end
local sent = {}
function sendClientCommand(_, module, command, args) sent[#sent + 1] = { module = module, command = command, args = args } end

Perks = { None = "None", getMaxIndex = function() return 4 end, fromIndex = function(i) return i end }
local SKILLS = { [0] = "None", "Strength", "Cooking", "Woodwork" }
PerkFactory = { getPerk = function(i)
    local id = SKILLS[i]
    return { getId = function() return id end, getName = function() return id end, getType = function() return id end,
        getParent = function() return id == "None" and "None" or "Survival" end }
end }

for _, file in ipairs({ "Core", "Theme", "Float", "Settings", "HubBridge" }) do require("RVFUI/" .. file) end
RVFHandheld = nil
require("RVFHandheld/Bonuses")
RVFHandheld.Combat = {}
for _, file in ipairs({ "Combat" }) do loaded["RVFHandheld/" .. file] = true end
for _, file in ipairs({ "Card", "Device" }) do require("RVFHandheld/" .. file) end

local H, UI = RVFHandheld, RVFUI
local player = G.player({ username = "Rex", profession = "rvf_semidriver" })
player.classes = { IsoPlayer = true }
player.carry = 8
function player:isDead() return false end
function player:getMaxWeightBase() return self.carry end
function player:setMaxWeightBase(value) self.carry = value end
G.players = { player }

local function picture(name)
    local folder = os.getenv("HANDHELD_PICTURES")
    if not folder then return end
    local out = io.open(folder .. "/" .. name .. ".txt", "w")
    for _, call in ipairs(calls) do
        local row = { call.kind, call.ax, call.ay }
        for i = 1, table.maxn(call) do
            local value = call[i]
            row[#row + 1] = type(value) == "table" and (value.path or "?") or tostring(value)
        end
        out:write(table.concat(row, "\t") .. "\n")
    end
    out:close()
end

local function drawnText()
    local out = {}
    for _, call in ipairs(calls) do
        if call.kind == "drawText" or call.kind == "drawTextRight" then out[#out + 1] = call[1] end
    end
    return "|" .. table.concat(out, "|") .. "|"
end
local function shows(text, what) G.check(drawnText():find(text, 1, true) ~= nil, what) end

local tab = UI.byId.handheld
G.check(tab ~= nil, "the PDA is a tab of RVF UI")
local device = tab.create(player, 90, 90, 2380, 1240)
device.rvf = { addControl = function() end, placeControl = function(box, x, y, w, h) box:setX(x) box:setY(y) box:setWidth(w) box:setHeight(h) end }
local function draw(name)
    calls = {}
    device:prerender()
    device:render()
    if name then picture(name) end
end
local function clickText(text)
    for _, call in ipairs(calls) do
        if (call.kind == "drawText") and call[1] == text then return device:onMouseDown(call[2] + 2, call[3] + 2) end
    end
    G.check(false, "nothing to click says " .. text)
end

tab.onShow(device)
draw()
shows("Connecting to the network...", "before the server answers the screen says so")
G.fire("OnTick")
G.same(sent[1].command, "hello", "and the PDA asks")

local ranks = { ["haul-a1"] = 3, ["haul-b1"] = 0, ["gun-a1"] = 3, ["gun-a0"] = 2, ["gun-c1"] = nil, ["melee-a0"] = 3, ["melee-a1"] = 2, ["melee-k0"] = 1, ["j10"] = 1,
    ["scav-a0"] = 2 }
ranks["haul-b1"] = 1
local function state(changes)
    local args = { user = "Rex", xp = 14210, kills = 1204, ranks = ranks, picks = {}, undo = 0, resetDays = 0, resting = false, lectured = false }
    for key, value in pairs(changes or {}) do args[key] = value end
    G.fire("OnServerCommand", H.MODULE, "state", args)
end
state({ user = "Someone else", xp = 5 })
G.same(H.State.ready, false, "another player's state is not ours")
state()
G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 14242, kills = 1206, gain = 32, reason = "kill", levels = 0 })
G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 14252, kills = 1206, gain = 10, reason = "area", levels = 0 })
draw("home")
shows("Level 20", "Home shows the level")
shows("1,206 zombies stopped", "and the kills")
shows("Center Mass", "and what the perks do")
shows("+10 XP for a new area", "and what gave XP lately")
G.same(H.State.points(), 20 - 1 + 1 - 18, "points: one per level, one for the career, less the spent ones")

clickText("Open the perk tree")
draw("tree")
shows("Marksman", "the tree shows every road")
shows("5 of 26", "with its points")
clickText("Marksman")
draw("road")
shows("Steady Hands", "a road's sign opens its perks")
shows("Junctions with other roads", "and its junctions")
clickText("Steady Hands")
draw()
shows("Now: Reload 16% faster.", "a perk says what it does now")
shows("Next: Reload 25% faster.", "and what the next rank gives")
clickText("Spend 1 point")
G.same(sent[#sent].command, "buy", "the button spends a point")
G.same(sent[#sent].args.ids[1], "gun-a0", "on that perk")

device:showPerk(H.perkById["melee-c2"])
draw()
shows("Points still needed on the Brawler road: 1.", "a locked perk says what it needs")
clickText("Take the whole route")
G.same(#sent[#sent].args.ids, 2, "one click takes the route")
device:showPerk(H.perkById["haul-a0"])
draw()
shows("Not ready yet: it needs a test in the game first.", "a perk of a later stage says so")

device:showRoad(nil)
device:pick(H.perkById["haul-a0"])
H.PerkPage.setSearch("fuel")
draw("search")
G.check(H.PerkPage.matches["haul-a1"], "the search finds words of a perk's text")
G.check(not H.PerkPage.matches["gun-a1"], "and leaves others out")
H.PerkPage.setSearch("")

draw()
clickText("Take all back")
draw()
shows("Sure? Click again", "taking everything back asks once more")
clickText("Sure? Click again")
G.same(sent[#sent].command, "reset", "and then does it")
state({ resetDays = 4 })
draw()
shows("Take back in 4 days", "or says when it can")

state({ resting = true, ranks = { ["prof-c0"] = 1, ["prof-k0"] = 1 } })
device:showPage("home")
draw("resting")
G.check(drawnText():find("The Survivor PDA is on too.", 1, true) ~= nil, "Home says why the bonuses rest")
clickText("Give today's lecture")
G.same(sent[#sent].command, "lecture", "the lecture is given from Home")
clickText("Cooking")
draw()
clickText("Woodwork")
G.same(table.concat(sent[#sent].args.ids, " "), "Cooking Woodwork", "a specialist picks two skills")

for _, road in ipairs(H.ROADS) do
    device:showPage("perks")
    device:showRoad(road)
    for _, perk in ipairs(road.perks) do
        H.PerkPage.selected = perk
        draw()
    end
end
device:showRoad(nil)
for _, perk in ipairs(H.PERKS) do
    H.PerkPage.selected = perk
    draw()
end

G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 15000, kills = 1, gain = 800, reason = "skill", levels = 1 })
G.check(G.halo and G.halo:find("PDA level", 1, true), "a new level is told over the head")
state()
G.fire("OnGameStart")
G.check(H.Card.shown ~= nil, "the card is on from the start")
G.fire("OnTick")
calls = {}
H.Card.shown:prerender()
H.Card.shown:render()
picture("card")
shows("PDA level 20", "the card shows the level")
local strip = { SCREEN_W * 0.3, SCREEN_W * 0.72 }
local STATUS_RINGS_RIGHT = 64
G.check(H.Card.shown.x > STATUS_RINGS_RIGHT and H.Card.shown.x + H.Card.shown.width < strip[1], "and stands between the status rings and the compass strip")
local otherCard = Base:new(28, 28, 330, 100)
local plainRequire = require
function require(name)
    if name == "PRPGE_PlayerCard" then return { card = otherCard } end
    return plainRequire(name)
end
H.modsOn[H.OTHER_PDA] = true
H.Card.shown:place()
G.same(H.Card.shown.y, 136, "it moves under the Survivor PDA's card when that one stands top left")
otherCard:setX(1480)
H.Card.shown:place()
G.same(H.Card.shown.y, 12, "and back up when that one stands somewhere else")
otherCard:setX(28)
otherCard:setVisible(false)
H.Card.shown:place()
G.same(H.Card.shown.y, 12, "or is hidden")
H.modsOn[H.OTHER_PDA], require = nil, plainRequire

local item = { classes = { InventoryItem = true }, getFullType = function() return H.ITEM end }
local options = {}
G.fire("OnFillInventoryObjectContextMenu", 0, { addOption = function(_, text) options[#options + 1] = text end }, { { items = { item } } })
G.same(options[1], "Open RVF PDA", "a right click on the device opens it")

local written, print_ = {}, print
function print(text)
    if text:find("[RVFHandheld]", 1, true) then written[#written + 1] = text end
end
tab.onHide(device)
tab.onHide(device)
tab.onShow(device, { page = "home" })
device:showPage("perks")
device:showPage("perks")
G.fire("OnGameStart")
print = print_
G.check(written[1]:find("PDA closed: ", 1, true) ~= nil, "the log says when the PDA closes")
G.same(written[2], "[RVFHandheld] PDA opened: home", "and when it opens, with its page, after one line for one close")
G.same(written[3], "[RVFHandheld] PDA page: perks", "and a change of page once")
G.check(written[4]:find("settings: BonusStrength=", 1, true) ~= nil and #written == 4, "and the settings at the start")
G.same(#missing, 0, "every text is there " .. table.concat(missing, " "))
G.finish()
