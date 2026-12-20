RVFUI = RVFUI or {}
local UI = RVFUI
if UI.registerTab then return end

UI.tabs = {}
UI.byId = {}
UI.listeners = {}

function UI.log(text)
    print("[RVFUI] " .. tostring(text))
end

function UI.floorMod(value, size)
    return value - math.floor(value / size) * size
end

UI.stopped = {}

function UI.guard(what, fn, ...)
    if UI.stopped[what] then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    UI.stopped[what] = true
    UI.log(what .. " stopped until the next start after an error: " .. tostring(result))
    return nil
end

function UI.registerTab(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or type(def.create) ~= "function" then
        UI.log("registerTab needs { id, title, create }")
        return false
    end
    def.title = def.title or def.id
    def.order = def.order or 100
    if UI.byId[def.id] then
        for i = #UI.tabs, 1, -1 do
            if UI.tabs[i].id == def.id then table.remove(UI.tabs, i) end
        end
    end
    UI.byId[def.id] = def
    table.insert(UI.tabs, def)
    table.sort(UI.tabs, function(a, b) return a.order < b.order end)
    for _, fn in ipairs(UI.listeners) do pcall(fn, def) end
    return true
end

function UI.onTabRegistered(fn)
    table.insert(UI.listeners, fn)
    for _, def in ipairs(UI.tabs) do pcall(fn, def) end
end

function UI.visibleTabs(player)
    local out = {}
    for _, def in ipairs(UI.tabs) do
        local show = true
        if def.isVisible then
            local ok, v = pcall(def.isVisible, player)
            show = ok and v ~= false
        end
        if show then table.insert(out, def) end
    end
    return out
end

function UI.player()
    return getSpecificPlayer(0)
end

function UI.call(def, name, ...)
    local fn = def and def[name]
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if not ok then UI.log("tab " .. tostring(def.id) .. " " .. name .. " failed: " .. tostring(result)) end
    return result
end

function UI.buildPanel(def, player, x, y, w, h)
    local ok, panel = pcall(def.create, player, x, y, w, h)
    if not ok or type(panel) ~= "table" then
        UI.log("tab " .. def.id .. " failed to build: " .. tostring(panel))
        return nil
    end
    if not panel.javaObject then
        panel:initialise()
        panel:instantiate()
    end
    return panel
end

function UI.resizePanel(def, panel, x, y, w, h)
    panel:setX(x)
    panel:setY(y)
    panel:setWidth(w)
    panel:setHeight(h)
    UI.call(def, "layout", panel, w, h)
end

function UI.viewpointView()
    local legacy = ViewpointUI and ViewpointUI.Legacy
    return legacy ~= nil and legacy.active == true and ViewpointUI.Hub ~= nil
end

UI.options = { windowKey = Keyboard.KEY_TAB, takeOverInventoryKey = true, takeOverSkillsKey = true, takeOverHealthKey = true, hudBars = true, hudMoodles = true, hudXP = true, hudWounds = true, hudHotbar = true, hudMinimap = true, hudStrip = true, hudAlarm = true,
                hotbarAutoHide = false, hotbarWarn = true, hotbarOpacity = 92, textSize = 1, hudOpacity = 100 }
UI.onOptionsApplied = {}

local function tick(opts, id)
    local o = opts:getOption(id)
    if o and o.getValue then UI.options[id] = o:getValue() == true end
end

local function readOptions()
    local api = PZAPI and PZAPI.ModOptions
    local opts = api and api:getOptions("RVFUI")
    if not opts then return end
    local key = opts:getOption("windowKey")
    if key and key.getValue then UI.options.windowKey = key:getValue() end
    tick(opts, "takeOverInventoryKey")
    tick(opts, "takeOverSkillsKey")
    tick(opts, "takeOverHealthKey")
    tick(opts, "hudBars")
    tick(opts, "hudMoodles")
    tick(opts, "hudXP")
    tick(opts, "hudWounds")
    tick(opts, "hudHotbar")
    tick(opts, "hudMinimap")
    tick(opts, "hudStrip")
    tick(opts, "hudAlarm")
    tick(opts, "hotbarAutoHide")
    tick(opts, "hotbarWarn")
    local size = opts:getOption("textSize")
    if size and size.getValue then UI.options.textSize = tonumber(size:getValue()) or 1 end
    local hudOpacity = opts:getOption("hudOpacity")
    if hudOpacity and hudOpacity.getValue then UI.options.hudOpacity = tonumber(hudOpacity:getValue()) or 100 end
    local opacity = opts:getOption("hotbarOpacity")
    if opacity and opacity.getValue then UI.options.hotbarOpacity = tonumber(opacity:getValue()) or 92 end
end

local function applyOptions()
    if UI.applyOptions then UI.applyOptions() end
    for _, fn in ipairs(UI.onOptionsApplied) do fn() end
end
UI.readOptions = readOptions

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFUI", "RVF UI")
    opts:addKeyBind("windowKey", "Open the RVF inventory", Keyboard.KEY_TAB)
    local size = opts:addComboBox("textSize", "RVF UI text size (Auto picks larger text on screens 1300 pixels tall or more)")
    for i, name in ipairs({ "Auto (larger on big screens)", "Small", "Medium", "Large" }) do size:addItem(name, i == 1) end
    opts:addTickBox("takeOverInventoryKey", "Inventory key opens the RVF inventory (first and third person)", true)
    opts:addTickBox("takeOverSkillsKey", "Skills key and the Skills icon open the RVF Skills tab (first and third person; off leaves them to Viewpoint - Interface)", true)
    opts:addTickBox("takeOverHealthKey", "Health key and the Health icon open the RVF Health tab (first and third person; off leaves them to Viewpoint - Interface)", true)
    opts:addSlider("hudOpacity", "RVF HUD opacity (status, moodles, XP, wounds; each one also has Look on its right-click menu)", 20, 100, 5, 100)
    opts:addTickBox("hudBars", "RVF status panel (drag to move, right-click for layout and stats)", true)
    opts:addTickBox("hudMoodles", "RVF moodles (top right: icon, name and level; point at one for what it does; hides the game's column)", true)
    opts:addTickBox("hudXP", "RVF XP feed (XP numbers and the skill's level bar; drag to move, right-click for settings)", true)
    opts:addTickBox("hudWounds", "RVF wound outline (shows while a wound needs care; click it for the Health tab)", true)
    opts:addTickBox("hudHotbar", "RVF hotbar with rounds and fire mode (bottom centre)", true)
    opts:addTickBox("hotbarAutoHide", "Hotbar hides itself when nothing changes for a few seconds", false)
    opts:addTickBox("hotbarWarn", "Hotbar slot turns red when its item is nearly broken", true)
    opts:addSlider("hotbarOpacity", "Hotbar opacity", 30, 100, 5, 92)
    opts:addTickBox("hudMinimap", "RVF minimap (replaces the game's: drag anywhere, corner to resize, wheel to zoom, zombie dots, your nearest notes; right-click for settings)", true)
    opts:addTickBox("hudStrip", "RVF compass strip (top centre: headings, your route's next turn, your vehicle and nearest notes; right-click for routes and settings)", true)
    opts:addTickBox("hudAlarm", "RVF zombie warning arcs (first and third person: only what your character can see or hear but the screen does not show)", true)
    opts.apply = function()
        readOptions()
        applyOptions()
    end
end

Events.OnMainMenuEnter.Add(readOptions)
Events.OnGameStart.Add(function()
    readOptions()
    applyOptions()
end)

local info = getModInfoByID("RVFUI")
print("[RVFUI] " .. tostring(info and info:getModVersion()) .. " ready")
