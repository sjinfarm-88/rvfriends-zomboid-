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

local calls = {}
S.texts, S.cuts = {}, {}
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
function Base:instantiate()
    self.javaObject = { DrawTexture = function(_, picture, ...) calls[#calls + 1] = { kind = "quad", ax = 0, ay = 0, picture, ... } end }
end
function Base:createChildren() end
function Base:addChild(child) child.parent, self.children[#self.children + 1] = self, child end
for _, field in ipairs({ "X", "Y", "Width", "Height" }) do
    Base["set" .. field] = function(self, value) self[field:lower()] = value end
    Base["get" .. field] = function(self) return self[field:lower()] end
end
function Base:setWantKeyEvents(value) self.wantKeyEvents = value end
function Base:bringToTop() end
function Base:setVisible(value) self.visible = value end
function Base:getIsVisible() return self.visible end
function Base:getAbsoluteX() return self.x + (self.parent and self.parent:getAbsoluteX() or 0) end
function Base:getAbsoluteY() return self.y + (self.parent and self.parent:getAbsoluteY() or 0) end
function Base:prerender() end
function Base:render() end
function Base:getMouseX() return (G.mouseX or -100) - self:getAbsoluteX() end
function Base:getMouseY() return (G.mouseY or -100) - self:getAbsoluteY() end
function Base:isMouseOver() return true end
function Base:addToUIManager() self.onScreen = true end
function Base:removeFromUIManager() self.onScreen = false end
function Base:setCapture() end
for _, name in ipairs({ "drawRect", "drawRectBorder", "drawLine", "drawPolygon", "setStencilRect", "clearStencilRect", "drawTextureScaled", "drawItemIcon", "drawText",
    "drawSubTexture",
    "drawTextRight" }) do
    Base[name] = function(self, ...) record(name, self, ...) end
end
function Base:setStencilRect(x, y, w, h)
    record("setStencilRect", self, x, y, w, h)
    S.clipped = { self:getAbsoluteX() + x, self:getAbsoluteY() + y, self:getAbsoluteX() + x + w, self:getAbsoluteY() + y + h }
end
function Base:clearStencilRect()
    record("clearStencilRect", self)
    S.clipped = nil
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
function ISTextEntryBox:instantiate() self.javaObject = { isFocused = function() return self.isTyping == true end, getCursorPos = function() return #self.text end } end
function ISTextEntryBox:focus() self.isTyping = true end
function ISTextEntryBox:unfocus() self.isTyping = false end
function ISTextEntryBox:setMaxTextLength(most) self.most = most end
function ISTextEntryBox:setText(text) self.text = text end
function ISTextEntryBox:render() end
ISUI3DModel = Base:derive("ISUI3DModel")
for _, name in ipairs({ "setState", "setDirection", "setIsometric", "setZoom", "setYOffset", "setCharacter" }) do ISUI3DModel[name] = function() end end
function ISUI3DModel:render() record("portrait", self, self.width, self.height) end
IsoDirections = { S = "S" }
function ISTextEntryBox:getInternalText() return self.text end

local FONT_HEIGHT = { S = 18, M = 24, L = 32, T = 42 }
UIFont = { Small = "S", Medium = "M", Large = "L", Title = "T" }
function getTextManager()
    return { getFontHeight = function(_, font) return FONT_HEIGHT[font] end,
        MeasureStringX = function(_, font, text) return math.floor(#text * FONT_HEIGHT[font] * 0.42) end }
end
function getCore()
    return { getScreenWidth = function() return S.width end, getScreenHeight = function() return S.height end, getKey = function() return 0 end,
        getOptionDisplayAsCelsius = function() return false end, getOptionClock24Hour = function() return S.clock24 == true end }
end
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
S.sounds = {}
function getSoundManager() return { playUISound = function(_, name) S.sounds[#S.sounds + 1] = name end } end
function getModInfoByID() return { getModVersion = function() return "0.3.0" end } end

local function list(items)
    return { size = function() return #items end, get = function(_, i) return items[i + 1] end }
end
local zombies, others = {}, {}
S.zombies, S.others = zombies, others
function G.cell:getZombieList() return list(zombies) end
function getOnlinePlayers() return list(others) end
local isOnline = false
function S.goOnline(value) isOnline = value end
function isClient() return isOnline end
function S.addZombie(x, y) zombies[#zombies + 1] = { getX = function() return S.player.x + x end, getY = function() return S.player.y + y end, isDead = function() return false end } end
function S.addPlayer(name, x, y, isAsleep)
    others[#others + 1] = { getX = function() return S.player.x + x end, getY = function() return S.player.y + y end, isDead = function() return false end, isAsleep = function() return isAsleep == true end,
        getDisplayName = function() return name end }
end

CharacterStat = {}
for name, most in pairs({ HUNGER = 1, THIRST = 1, FATIGUE = 1, ENDURANCE = 1, STRESS = 1, UNHAPPINESS = 100, PANIC = 100 }) do CharacterStat[name] = { getMaximumValue = function() return most end, name = name } end
S.stats = { HUNGER = 0.22, THIRST = 0.61, FATIGUE = 0.35, ENDURANCE = 0.9, STRESS = 0.1, UNHAPPINESS = 30, PANIC = 5 }

local PART_NAMES = { { "Hand_L", "Left Hand" }, { "Hand_R", "Right Hand" }, { "ForeArm_L", "Left Forearm" }, { "ForeArm_R", "Right Forearm" }, { "UpperArm_L", "Left Upper Arm" }, { "UpperArm_R", "Right Upper Arm" },
    { "Torso_Upper", "Upper Torso" }, { "Torso_Lower", "Lower Torso" }, { "Head", "Head" }, { "Neck", "Neck" }, { "Groin", "Groin" }, { "UpperLeg_L", "Left Thigh" }, { "UpperLeg_R", "Right Thigh" },
    { "LowerLeg_L", "Left Shin" }, { "LowerLeg_R", "Right Shin" }, { "Foot_L", "Left Foot" }, { "Foot_R", "Right Foot" } }
BodyPartType = { ToString = function(kind) return kind[1] end, getDisplayName = function(kind) return kind[2] end, FromIndex = function(i) return S.partKinds[i + 1] end,
    FromString = function(id)
        for _, kind in ipairs(S.partKinds) do if kind[1] == id then return kind end end
        error("no body part " .. tostring(id))
    end }
S.wounds, S.partKinds = {}, PART_NAMES
local bodyParts = {}
for i, kind in ipairs(PART_NAMES) do
    local part = { getType = function() return kind end, getPain = function() return 10 end }
    local flag = function(call, name) part[call] = function() return S.wounds[kind[1]] ~= nil and S.wounds[kind[1]][name] == true end end
    for call, name in pairs({ bleeding = "bleeding", bandaged = "bandaged", isSplint = "splint", isBandageDirty = "dirty", haveBullet = "bullet", haveGlass = "glass", deepWounded = "deep", bitten = "bite", isInfectedWound = "infected",
        isCut = "cut", scratched = "scratch" }) do flag(call, name) end
    local time = function(call, name) part[call] = function() return S.wounds[kind[1]] and S.wounds[kind[1]][name] or 0 end end
    time("getFractureTime", "fracture")
    time("getBurnTime", "burn")
    time("getStiffness", "sore")
    bodyParts[i] = part
end
S.worn, S.carried = {}, {}
function S.wear(name, share, isHidden, on, place)
    local covered = {}
    for i, kind in ipairs(S.partKinds) do
        if on and (kind[1] == on or kind[1]:gsub("_[LR]$", "") == on) then covered[#covered + 1] = { index = function() return i - 1 end } end
    end
    S.worn[#S.worn + 1] = { getItem = function() return { classes = { Clothing = true }, isHidden = function() return isHidden == true end, getCondition = function() return share * 10 end, getConditionMax = function() return 10 end,
        getDisplayName = function() return name end, getBodyLocation = function() return place or "base:jacket" end, getCoveredParts = function() return list(covered) end } end }
end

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
for key, value in io.open("mods/Careers/RVFHandheld/42/media/lua/shared/Translate/EN/UI.json"):read("*a"):gmatch('"([%w_]+)": "(.-)",?\n') do texts[key] = value:gsub("\194([\128-\191])", "%1") end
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
S.light = 1
local person = player:getDescriptor()
function person:getForename() return "Rex" end
function person:getSurname() return S.surname or "Holloway" end
function player:getStats() return { get = function(_, stat) return S.stats[stat.name] end } end
function player:getBodyDamage() return { getBodyParts = function() return list(bodyParts) end } end
function player:getWornItems() return list(S.worn) end
function player:isFemale() return S.isFemale == true end
function player:getHoursSurvived() return 1000 end
function player:getCurrentSquare() return { getLightLevel = function() return S.light end } end
function player.inventory:getItemCountRecurse(fullType) return S.carried[fullType] or 0 end

function S.loadPDA()
    require("RVFHandheld/Bonuses")
    RVFHandheld.Combat = {}
    loaded["RVFHandheld/Actions"], loaded["RVFHandheld/Combat"] = true, true
    for _, file in ipairs({ "Window", "Tab", "Card" }) do require("RVFHandheld/" .. file) end
    local Letters, print = RVFHandheld.Letters, RVFHandheld.Letters.draw
    Letters.draw = function(ui, face, size, text, x, y, ...)
        local from = #calls
        local width = print(ui, face, size, text, x, y, ...)
        local box
        for i = from + 1, #calls do
            local c = calls[i]
            local left, top = c.ax + c[6], c.ay + c[7]
            box = box or { left, top, left, top }
            box[1], box[2], box[3], box[4] = math.min(box[1], left), math.min(box[2], top), math.max(box[3], left + c[8]), math.max(box[4], top + c[9])
        end
        local clip = S.clipped
        if box and clip then box = { math.max(box[1], clip[1]), math.max(box[2], clip[2]), math.min(box[3], clip[3]), math.min(box[4], clip[4]) } end
        if box and box[1] < box[3] and box[2] < box[4] then S.texts[#S.texts + 1] = { text = tostring(text), x = x, y = y, left = box[1], top = box[2], right = box[3], bottom = box[4], ui = ui, high = size } end
        return width
    end
    local fit = Letters.fit
    Letters.fit = function(face, size, text, width)
        local short = fit(face, size, text, width)
        if short ~= tostring(text) then S.cuts[#S.cuts + 1] = tostring(text) end
        return short
    end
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
    for _, shown in ipairs(S.texts) do out[#out + 1] = shown.text end
    return "|" .. table.concat(out, "|") .. "|"
end
function S.shows(text, what) G.check(S.drawnText():find(text, 1, true) ~= nil, what) end

function S.tells(text, what)
    local out = {}
    for i, shown in ipairs(S.texts) do out[i] = shown.text end
    G.check(table.concat(out, " "):find(text, 1, true) ~= nil, what)
end

local function drawOne(panel)
    local api = panel.mapAPI
    if api then calls[#calls + 1] = { kind = "map", ax = panel:getAbsoluteX(), ay = panel:getAbsoluteY(), api.x, api.y, api:scale(), api.zoom, panel.width, panel.height } end
    panel:prerender()
    for _, child in ipairs(panel.children) do
        if child:getIsVisible() then drawOne(child) end
    end
    panel:render()
end

function S.draw(panel, name)
    calls, S.texts, S.cuts = {}, {}, {}
    drawOne(panel)
    if name then S.picture(name) end
end

function S.clickAt(panel, x, y)
    panel:onMouseDown(x, y)
    panel:onMouseUp(x, y)
end

function S.clickText(panel, text)
    for _, shown in ipairs(S.texts) do
        if shown.text == text and shown.ui == panel then return S.clickAt(panel, shown.x + 2, shown.y + shown.high / 2) end
    end
    for _, call in ipairs(calls) do
        if call.kind == "drawText" and call[1] == text then return S.clickAt(panel, call[2] + 2, call[3] + 2) end
    end
    G.check(false, "nothing to click says " .. text)
end

function S.pushKey(panel, name)
    local x, y, w, h = RVFHandheld.Rack.box(panel, RVFHandheld.RACK.hits[name])
    S.clickAt(panel, x + w / 2, y + h / 2)
end

function S.sendState(changes)
    local args = { user = "Rex", xp = 14210, kills = 1204, ranks = {}, picks = {}, undo = 0, resetDays = 0, resting = false, lectured = false }
    for key, value in pairs(changes or {}) do args[key] = value end
    G.fire("OnServerCommand", RVFHandheld.MODULE, "state", args)
end

return S
