require "RVFUI/Core"
require "RVFUI/Float"
require "RVFUI/Settings"
require "RVFUI/HUD"
require "RVFUI/XPFeed"
require "RVFUI/MiniMap"

local UI = RVFUI
local Float = UI.Float
if UI.ScreenLayout then return end

local Layout = { on = false, was = {} }
UI.ScreenLayout = Layout

local FILE = "RVFUI_layout.txt"
local CARD_MOD = "ProjectRPGExpanded"
local MARGIN = 28
local WEAPON_H = 92
local XP_Y = 128
local TAB_X, TAB_Y = 278, 10
local RING_COLUMNS = 6
local RING_GAP = 20
local MATRIX = "matrix1"
local MATRIX_KEYS = { "x", "y", "columns", "horizontalDirection", "verticalDirection", "sortDirection", "compactHiddenIndicators", "hidden" }
local RING_KEYS = { "hidden", "autoHide", "autoHideThreshold" }
local FOOD_RINGS = { MS_CalorieIndicator = true, MS_CarbohydratesIndicator = true, MS_LipidsIndicator = true, MS_ProteinsIndicator = true, MS_WeightIndicator = true }
local ALWAYS_RINGS = { MS_BleedingIndicator = true }

-- Which ring says the same as which of the game's moodles; the rest stay as moodles
local RING_OF = {
    BLEEDING = "MS_BleedingIndicator", INJURED = "MS_HealthIndicator", PAIN = "MS_PainIndicator", THIRST = "MS_ThirstIndicator", HUNGRY = "MS_HungerIndicator",
    ENDURANCE = "MS_EnduranceIndicator", TIRED = "MS_FatigueIndicator", HYPOTHERMIA = "MS_TemperatureIndicator", HYPERTHERMIA = "MS_TemperatureIndicator",
    SICK = "MS_SicknessIndicator", PANIC = "MS_PanicIndicator", HEAVY_LOAD = "MS_CarryWeightIndicator", DRUNK = "MS_DrunkennessIndicator",
    STRESS = "MS_StressIndicator", UNHAPPY = "MS_UnhappynessIndicator", BORED = "MS_BoredomIndicator", WET = "MS_WetnessIndicator",
    HAS_A_COLD = "MS_CatchAColdIndicator", WINDCHILL = "MS_WindchillIndicator", UNCOMFORTABLE = "MS_DiscomfortIndicator",
    NOXIOUS_SMELL = "MS_NoxiousExposureIndicator", ANGRY = "MS_AngerIndicator", FOOD_EATEN = "MS_FoodHealingIndicator",
}

local function screenSize() return getCore():getScreenWidth(), getCore():getScreenHeight() end

function Layout.encode(on, was)
    local keys, lines = {}, { "on=" .. (on and "1" or "0") }
    for key in pairs(was) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do lines[#lines + 1] = "was " .. key .. " " .. type(was[key]) .. " " .. tostring(was[key]) end
    return lines
end

function Layout.decode(lines)
    local on, was = false, {}
    for _, line in ipairs(lines or {}) do
        line = tostring(line)
        if line == "on=1" then on = true end
        local key, kind, value = line:match("^was (%S+) (%a+) (.*)$")
        if kind == "number" then was[key] = tonumber(value) elseif kind == "boolean" then was[key] = value == "true" elseif kind then was[key] = value end
    end
    return on, was
end

local function save() Float.writeLines(FILE, Layout.encode(Layout.on, Layout.was)) end

local function put(el, x, y)
    el:setX(math.floor(x))
    el:setY(math.floor(y))
end

local function eachPiece(kind, fn)
    local list = UIManager.getUI()
    for i = 0, list:size() - 1 do
        local t = list:get(i):getTable()
        if t and t.Type == kind then fn(t) end
    end
end

local function pdaHud()
    local mods = getActivatedMods()
    if not mods or not mods:contains(CARD_MOD) then return nil end
    local hud = require "PRPGE_PlayerCard"
    return type(hud) == "table" and hud.card and hud or nil
end

function Layout.body() return mhpHandle or TwisTonFire_MHP and TwisTonFire_MHP.handle or nil end

local function moveBody(body, x, y)
    put(body, x, y)
    if body.writeConfig then body:writeConfig() end
end

local function moveCard(hud, x, y)
    put(hud.card, x, y)
    local prefs = hud.Prefs and hud.Prefs()
    if not prefs or not hud.Save then return end
    prefs.x, prefs.y = hud.card:getX(), hud.card:getY()
    hud.Save()
end

local function moveTab(x, y)
    eachPiece("EBAActionBar", function(bar)
        bar.anchorY = y
        put(bar, x, y)
        if EnteBA and EnteBA.setOpt then
            EnteBA.setOpt("barX", x)
            EnteBA.setOpt("barY", y)
        end
    end)
end

local function moveOwn(owner, x, y)
    owner.settings.x, owner.settings.y = math.floor(x), math.floor(y)
    if owner.panel then owner.panel:place() end
    owner.save()
end

local function showVersion(on) eachPiece("WaterMarkUI", function(line) line:setVisible(on) end) end

local function rings() return MSConfig and MS_MatrixManager and StatusWidget and StatusWidget.indicatorsByType and StatusWidget.indicatorsByType[0] or nil end

local function ringNames()
    local names = {}
    for name in pairs(rings() or {}) do names[#names + 1] = name end
    table.sort(names)
    return names
end

local function changeRings(fn)
    MSConfig.beginBulkUpdate(0)
    local ok, err = pcall(fn)
    MSConfig.endBulkUpdate(0, ok)
    if not ok then error(err) end
end

local function showRings()
    for _, name in ipairs(ringNames()) do rings()[name]:loadConfig() end
    MS_MatrixManager.refreshPlayer(0)
end

local function linkRings(matrixOf)
    for _, name in ipairs(ringNames()) do
        local ring = rings()[name]
        local wanted = matrixOf(name)
        if MS_MatrixManager.getIndicatorMatrixId(ring) ~= wanted then MS_MatrixManager.setIndicatorMatrix(0, ring, wanted, true) end
    end
end

local function rememberRings(was)
    local matrix = MSConfig.getMatrixConfig(0, MATRIX)
    for _, key in ipairs(MATRIX_KEYS) do was["matrix." .. key] = matrix[key] end
    for _, name in ipairs(ringNames()) do
        local config = MSConfig.getIndicatorConfig(0, name)
        for _, key in ipairs(RING_KEYS) do was["ring." .. name .. "." .. key] = config[key] end
        was["ring." .. name .. ".matrix"] = MS_MatrixManager.getIndicatorMatrixId(rings()[name]) or "none"
    end
end

local function placeRings(x, bottom)
    linkRings(function() return MATRIX end)
    changeRings(function()
        for _, name in ipairs(ringNames()) do
            local config = MSConfig.getIndicatorConfig(0, name)
            MSConfig.updateIndicatorConfig(0, name, "hidden", FOOD_RINGS[name] == true)
            MSConfig.updateIndicatorConfig(0, name, "autoHide", true)
            MSConfig.updateIndicatorConfig(0, name, "autoHideThreshold", ALWAYS_RINGS[name] and 0 or config.animationThreshold or 0)
        end
        local size = MSConfig.getMatrixConfig(0, MATRIX).height or 48
        MSConfig.updateMatrixConfigBatch(0, { x = math.floor(x), y = math.floor(bottom - size), columns = RING_COLUMNS, horizontalDirection = "right",
            verticalDirection = "up", sortDirection = "rows", compactHiddenIndicators = true, hidden = false }, MATRIX)
    end)
    showRings()
end

local function restoreRings(was)
    if was["matrix.x"] == nil then return end
    linkRings(function(name)
        local before = was["ring." .. name .. ".matrix"]
        if before == nil then return MATRIX end
        return before ~= "none" and before or nil
    end)
    changeRings(function()
        for _, name in ipairs(ringNames()) do
            for _, key in ipairs(RING_KEYS) do
                local before = was["ring." .. name .. "." .. key]
                if before ~= nil then MSConfig.updateIndicatorConfig(0, name, key, before) end
            end
        end
        local matrix = {}
        for _, key in ipairs(MATRIX_KEYS) do matrix[key] = was["matrix." .. key] end
        MSConfig.updateMatrixConfigBatch(0, matrix, MATRIX)
    end)
    showRings()
end

local function remember()
    local was = {}
    local body = Layout.body()
    if body then was["body.x"], was["body.y"] = body:getX(), body:getY() end
    local hud = pdaHud()
    if hud then was["card.x"], was["card.y"] = hud.card:getX(), hud.card:getY() end
    eachPiece("EBAActionBar", function(bar) was["tab.x"], was["tab.y"] = bar:getX(), bar.anchorY or bar:getY() end)
    was["map.x"], was["map.y"] = UI.MiniMap.settings.x, UI.MiniMap.settings.y
    was["xp.x"], was["xp.y"] = UI.XPFeed.settings.x, UI.XPFeed.settings.y
    was["moodles.x"], was["moodles.y"] = UI.HUD.settings.x, UI.HUD.settings.y
    if rings() then rememberRings(was) end
    return was
end

function Layout.hasRing(moodle)
    local ring = RING_OF[moodle] and rings() and rings()[RING_OF[moodle]]
    return ring ~= nil and ring.hidden ~= true
end

local function keep()
    showVersion(false)
    if not rings() then return end
    UI.HUD.coveredBy = Layout.hasRing
    if Layout.was["moodles.moved"] then return end
    local _, h = screenSize()
    local body = Layout.body()
    UI.HUD.foot = { x = MARGIN, y = (body and body:getY() or h - MARGIN) - RING_GAP }
end

UI.HUD.leftFoot = function()
    Layout.was["moodles.moved"] = true
    save()
end

local function corners()
    local w, h = screenSize()
    local body, bodyRight = Layout.body(), MARGIN
    if body then
        moveBody(body, MARGIN, h - MARGIN - body:getHeight())
        bodyRight = MARGIN + body:getWidth() + RING_GAP
    end
    local hud = pdaHud()
    if hud then moveCard(hud, MARGIN, MARGIN) end
    moveTab(w - TAB_X, TAB_Y)
    local map, xp = UI.MiniMap.panel, UI.XPFeed.panel
    if map then moveOwn(UI.MiniMap, w - MARGIN - map.width, h - WEAPON_H - map.height) end
    if xp then moveOwn(UI.XPFeed, w - MARGIN - xp.width, XP_Y) end
    if rings() then placeRings(bodyRight, h - MARGIN) end
end

local function oldPlaces(was)
    local body = Layout.body()
    if body and was["body.x"] then moveBody(body, was["body.x"], was["body.y"]) end
    local hud = pdaHud()
    if hud and was["card.x"] then moveCard(hud, was["card.x"], was["card.y"]) end
    if was["tab.x"] then moveTab(was["tab.x"], was["tab.y"]) end
    if was["map.x"] then moveOwn(UI.MiniMap, was["map.x"], was["map.y"]) end
    if was["xp.x"] then moveOwn(UI.XPFeed, was["xp.x"], was["xp.y"]) end
    if rings() then restoreRings(was) end
end

function Layout.apply()
    if not Layout.on then
        Layout.was = remember()
        Layout.on = true
    end
    Layout.was["moodles.moved"] = nil
    save()
    UI.guard("screen layout", corners)
    UI.guard("screen layout moodles", keep)
end

function Layout.undo()
    if not Layout.on then return end
    UI.guard("screen layout undo", oldPlaces, Layout.was)
    UI.HUD.coveredBy, UI.HUD.foot = nil, nil
    if Layout.was["moodles.x"] then moveOwn(UI.HUD, Layout.was["moodles.x"], Layout.was["moodles.y"]) end
    showVersion(true)
    Layout.on = false
    save()
end

function Layout.start()
    Layout.on, Layout.was = Layout.decode(Float.readLines(FILE))
    if Layout.on then keep() end
end

Layout.PAGE = { id = "layout", title = "Screen layout", order = 5, resetLabel = "Put every old place back",
    note = "Everything can still be dragged after this.", reset = Layout.undo, sections = {
    { title = "Whole screen at once", rows = {
        { kind = "choice", label = "Places", tip = "Corners: body and warnings bottom left, map bottom right, PDA card top left, XP under the clock. My own: back to where everything was before.",
            choices = { { "own", "My own" }, { "corners", "Corners" } },
            get = function() return Layout.on and "corners" or "own" end,
            set = function(v) if v == "corners" then Layout.apply() else Layout.undo() end end },
    } },
} }
UI.Settings.addPage(Layout.PAGE)

local started = false
Events.OnGameStart.Add(function() started = true end)
Events.OnTick.Add(function()
    if not started then return end
    started = false
    UI.guard("screen layout start", Layout.start)
end)

return Layout
