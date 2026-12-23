-- The game around the PDA's screens, for handheld_ui_test (with RVF UI) and handheld_alone_test (without any other mod of ours)
local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Careers/RVFHandheld/42/media/lua/"
local S = { G = G, roots = { MOD .. "shared/", MOD .. "client/" }, mods = {}, missing = {}, sent = {}, notFound = {}, width = 2560, height = 1440 }

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    for _, root in ipairs(S.roots) do
        local file = io.open(root .. name .. ".lua")
        if file then
            file:close()
            return dofile(root .. name .. ".lua")
        end
    end
    if not name:find("^ISUI/") and not name:find("^TimedActions/") then S.notFound[#S.notFound + 1] = name end
end
S.loaded = loaded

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
function Base:createChildren() end
function Base:addChild(child) child.parent = self end
for _, field in ipairs({ "X", "Y", "Width", "Height" }) do
    Base["set" .. field] = function(self, value) self[field:lower()] = value end
    Base["get" .. field] = function(self) return self[field:lower()] end
end
function Base:setWantKeyEvents(value) self.wantKeyEvents = value end
function Base:bringToTop() end
function Base:setVisible(value) self.visible = value end
function Base:getIsVisible() return self.visible end
function Base:getAbsoluteX() return self.x end
function Base:getAbsoluteY() return self.y end
function Base:getMouseX() return G.mouseX or -100 end
function Base:getMouseY() return G.mouseY or -100 end
function Base:isMouseOver() return true end
function Base:addToUIManager() self.onScreen = true end
function Base:removeFromUIManager() self.onScreen = false end
function Base:setCapture() end
for _, name in ipairs({ "drawRect", "drawRectBorder", "drawLine", "drawPolygon", "setStencilRect", "clearStencilRect", "drawTextureScaled", "drawText",
    "drawSubTexture",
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
function ISTextEntryBox:instantiate() self.javaObject = { setCentreVertically = function() end } end
function ISTextEntryBox:setClearButton() end
function ISTextEntryBox:setPlaceholderText() end
function ISTextEntryBox:setText(text) self.text = text end
function ISTextEntryBox:getInternalText() return self.text end

local FONT_HEIGHT = { S = 18, M = 24, L = 32, T = 42 }
UIFont = { Small = "S", Medium = "M", Large = "L", Title = "T" }
function getTextManager()
    return { getFontHeight = function(_, font) return FONT_HEIGHT[font] end,
        MeasureStringX = function(_, font, text) return math.floor(#text * FONT_HEIGHT[font] * 0.42) end }
end
function getCore()
    return { getScreenWidth = function() return S.width end, getScreenHeight = function() return S.height end, getKey = function() return 0 end,
        getOptionDisplayAsCelsius = function() return false end }
end
-- One tile is the zoom number in pixels around the middle of the map
UIWorldMap = { new = function(ui)
    local api = { zoom = 1, x = 0, y = 0, options = {} }
    local quiet = { newPolygonLayer = function() return { setMinZoom = function() end, setFilter = function() end, addFill = function() end } end, clear = function() end }
    for _, name in ipairs({ "setMapItem", "setMaxZoom", "setBoundsFromWorld", "setBackgroundRGBA", "setUnvisitedRGBA", "setUnvisitedGridRGBA" }) do api[name] = function() end end
    function api:getStyleAPI() return quiet end
    function api:setBoolean(name, value) self.options[name] = value end
    function api:setZoom(zoom) self.zoom = zoom end
    function api:getZoomF() return self.zoom end
    function api:centerOn(x, y) self.x, self.y = x, y end
    function api:getCenterWorldX() return self.x end
    function api:getCenterWorldY() return self.y end
    function api:scale() return 2 ^ self.zoom * ui.height / 40075016.7 end
    function api:zoomAt(_, _, delta) self.zoom = self.zoom - delta / 2 end
    function api:worldToUIX(x) return ui.width / 2 + (x - self.x) * self:scale() end
    function api:worldToUIY(_, y) return ui.height / 2 + (y - self.y) * self:scale() end
    function api:uiToWorldX(x) return self.x + (x - ui.width / 2) / self:scale() end
    function api:uiToWorldY(_, y) return self.y + (y - ui.height / 2) / self:scale() end
    local object = { getAPIv3 = function() return api end }
    for _, name in ipairs({ "setX", "setY", "setWidth", "setHeight" }) do object[name] = function() end end
    return object
end }
MapItem = { getSingleton = function() end }
MapUtils = { initDefaultMapData = function() end }
ISBaseTimedAction = Base:derive("ISBaseTimedAction")
function ISBaseTimedAction.new(class, character) return setmetatable({ character = character }, class) end
function ISBaseTimedAction:perform() end
S.queue = {}
ISTimedActionQueue = { add = function(action) S.queue[#S.queue + 1] = action end, clear = function() S.queue = {} end }
function getScriptManager() return { getVehicle = function() return nil end } end
function getTextOrNull(key) return key == "IGUI_VehicleNamePickUpTruck" and "Dash Bulldriver" or nil end
function getPlayerMiniMap() return S.minimap end
function Base:isReallyVisible() return self.visible end
Keyboard = { KEY_NONE = 0, KEY_ESCAPE = 1, KEY_TAB = 15 }
KeybindId = {}
function getItemNameFromFullType(fullType) return ({ ["Base.Bandage"] = "Bandage", ["Base.AlcoholBandage"] = "Sterilized Bandage" })[fullType] or fullType end
function getTexture(path) return { path = path } end
local now = 1000
function getTimestampMs() return now end
function S.wait(ms) now = now + ms end
local clock = {}
function clock:getWorldAgeHours() return 9 end
function clock:getHour() return 14 end
function clock:getMinutes() return 5 end
function getGameTime() return clock end
function isMultiplayer() return false end
function getActivatedMods() return { contains = function(_, id) return S.mods[id] == true end } end
function instanceof(thing, class) return type(thing) == "table" and thing.classes ~= nil and thing.classes[class] == true end
HaloTextHelper = { addGoodText = function(_, text) G.halo = text end }
local files = {}
S.files = files
function getModStorage()
    return {
        reader = function(_, name)
            local lines, at = files[name], 0
            return lines and { readLine = function() at = at + 1 return lines[at] end, close = function() end }
        end,
        writer = function(_, name)
            files[name] = {}
            return { writeln = function(_, line) table.insert(files[name], line) end, close = function() end }
        end,
    }
end
local modOptions = {}
S.modOptions = modOptions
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
function getText(key, ...)
    local text, args = texts[key], { ... }
    if not text then
        S.missing[#S.missing + 1] = key
        return key
    end
    local plain = text:gsub("%%%%", ""):gsub("%%(%d)", function(i)
        if args[tonumber(i)] == nil then G.check(false, key .. " misses value " .. i) end
        return ""
    end)
    if plain:find("%%") then G.check(false, key .. " has a lone percent sign, which the game logs as an error") end
    return (text:gsub("%%%%", "\1"):gsub("%%(%d)", function(i) return tostring(args[tonumber(i)]) end):gsub("\1", "%%"))
end
function sendClientCommand(_, module, command, args) S.sent[#S.sent + 1] = { module = module, command = command, args = args } end

Perks = { None = "None", getMaxIndex = function() return 4 end, fromIndex = function(i) return i end }
local SKILLS = { [0] = "None", "Strength", "Cooking", "Woodwork" }
PerkFactory = { getPerk = function(i)
    local id = SKILLS[i]
    return { getId = function() return id end, getName = function() return id end, getType = function() return id end,
        getParent = function() return id == "None" and "None" or "Survival" end }
end }

local player = G.player({ username = "Rex", profession = "rvf_semidriver" })
player.classes = { IsoPlayer = true }
function player:isDead() return false end
function player:getVehicle() return self.vehicle end
function player:getX() return self.x end
function player:getY() return self.y end
G.players = { player }
S.player = player

-- The two files that change the game's own actions and hits have their own test
function S.loadPDA()
    require("RVFHandheld/Bonuses")
    RVFHandheld.Combat = {}
    loaded["RVFHandheld/Actions"], loaded["RVFHandheld/Combat"] = true, true
    for _, file in ipairs({ "Window", "Tab", "Card" }) do require("RVFHandheld/" .. file) end
    return RVFHandheld
end

function S.picture(name)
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

function S.drawnText()
    local out = {}
    for _, call in ipairs(calls) do
        if call.kind == "drawText" or call.kind == "drawTextRight" then out[#out + 1] = call[1] end
    end
    return "|" .. table.concat(out, "|") .. "|"
end
function S.shows(text, what) G.check(S.drawnText():find(text, 1, true) ~= nil, what) end

-- Draws a screen the way the game does; what it drew stays readable until the next draw
function S.draw(panel, name)
    calls = {}
    local api = panel.mapAPI
    if api then calls[1] = { kind = "map", ax = panel:getAbsoluteX(), ay = panel:getAbsoluteY(), api.x, api.y, api:scale(), api.zoom, panel.width, panel.height } end
    panel:prerender()
    panel:render()
    if name then S.picture(name) end
end

function S.clickText(panel, text)
    for _, call in ipairs(calls) do
        if call.kind == "drawText" and call[1] == text then return panel:onMouseDown(call[2] + 2, call[3] + 2) end
    end
    G.check(false, "nothing to click says " .. text)
end

function S.sendState(changes)
    local args = { user = "Rex", xp = 14210, kills = 1204, ranks = {}, picks = {}, undo = 0, resetDays = 0, resting = false, lectured = false }
    for key, value in pairs(changes or {}) do args[key] = value end
    G.fire("OnServerCommand", RVFHandheld.MODULE, "state", args)
end

return S
