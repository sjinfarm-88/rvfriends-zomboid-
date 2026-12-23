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
    table.sort(UI.tabs, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.id < b.id
    end)
    for _, fn in ipairs(UI.listeners) do pcall(fn, def) end
    return true
end

function UI.onTabRegistered(fn)
    table.insert(UI.listeners, fn)
    for _, def in ipairs(UI.tabs) do pcall(fn, def) end
end

UI.defaultHosts = { body = "health", implants = "health" }

local function wantedHost(def)
    return def.host or UI.defaultHosts[def.id]
end

function UI.hostOf(def)
    local host = def and wantedHost(def)
    local hostDef = host and host ~= def.id and UI.byId[host]
    if hostDef and not wantedHost(hostDef) then return host end
    return nil
end

function UI.isShown(def, player)
    if not def.isVisible then return true end
    local ok, v = pcall(def.isVisible, player)
    return ok and v ~= false
end

function UI.visibleTabs(player)
    local out = {}
    for _, def in ipairs(UI.tabs) do
        if not UI.hostOf(def) and UI.isShown(def, player) then table.insert(out, def) end
    end
    return out
end

function UI.pagesOf(hostId)
    local out = {}
    for _, def in ipairs(UI.tabs) do
        if UI.hostOf(def) == hostId then table.insert(out, def) end
    end
    return out
end

function UI.player()
    return getSpecificPlayer(0)
end

UI.openScreens = {}

function UI.noteScreen(name, open)
    if (UI.openScreens[name] == true) == open then return end
    UI.openScreens[name] = open or nil
    UI.log(name .. (open and " opened" or " closed"))
end

function UI.settingsLine()
    local parts = {}
    for key, value in pairs(UI.options) do parts[#parts + 1] = key .. "=" .. tostring(value) end
    table.sort(parts)
    return "settings: " .. table.concat(parts, " ")
end

function UI.call(def, name, ...)
    if def and (name == "onShow" or name == "onHide") then UI.noteScreen(tostring(def.id), name == "onShow") end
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

UI.options = { windowKey = Keyboard.KEY_TAB, takeOverSkillsKey = true, takeOverHealthKey = true, hudMoodles = true, hudXP = true, hudMinimap = true, hudStrip = true, hudAlarm = true,
                textSize = 1, hudOpacity = 100 }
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
    tick(opts, "takeOverSkillsKey")
    tick(opts, "takeOverHealthKey")
    tick(opts, "hudMoodles")
    tick(opts, "hudXP")
    tick(opts, "hudMinimap")
    tick(opts, "hudStrip")
    tick(opts, "hudAlarm")
    local size = opts:getOption("textSize")
    if size and size.getValue then UI.options.textSize = tonumber(size:getValue()) or 1 end
    local hudOpacity = opts:getOption("hudOpacity")
    if hudOpacity and hudOpacity.getValue then UI.options.hudOpacity = tonumber(hudOpacity:getValue()) or 100 end
end

local function applyOptions()
    if UI.applyOptions then UI.applyOptions() end
    for _, fn in ipairs(UI.onOptionsApplied) do fn() end
end
UI.readOptions = readOptions

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFUI", "RVF UI")
    opts:addKeyBind("windowKey", "Second inventory key: opens the same inventory as the game's inventory key (Viewpoint - Interface's in first and third person)", Keyboard.KEY_TAB)
    local size = opts:addComboBox("textSize", "RVF UI text size (Auto picks larger text on screens 1300 pixels tall or more)")
    for i, name in ipairs({ "Auto (larger on big screens)", "Small", "Medium", "Large" }) do size:addItem(name, i == 1) end
    opts:addTickBox("takeOverSkillsKey", "Skills key and the Skills icon open the RVF Skills tab (first and third person; off leaves them to Viewpoint - Interface)", true)
    opts:addTickBox("takeOverHealthKey", "Health key and the Health icon open the RVF Health tab (first and third person; off leaves them to Viewpoint - Interface)", true)
    opts:addSlider("hudOpacity", "RVF HUD opacity (moodles, XP feed, minimap and compass)", 20, 100, 5, 100)
    opts:addTickBox("hudMoodles", "RVF moodles (right edge: icon and level; point at one for its name and what it does; gear or right-click for settings; replaces the game's moodles)", true)
    opts:addTickBox("hudXP", "RVF XP feed (XP numbers and the skill's level bar; drag to move, gear or right-click for settings)", true)
    opts:addTickBox("hudMinimap", "RVF minimap (replaces the game's: compass ring that turns with the map, street and town under it, zombie dots; drag to move, corner to resize, wheel to zoom; gear on the ring or right-click for settings)", true)
    opts:addTickBox("hudStrip", "RVF compass strip (top centre: headings, your route's next turn, your vehicle and nearest notes; right-click for routes, gear for settings)", true)
    opts:addTickBox("hudAlarm", "RVF zombie warning arcs (first and third person: only what your character can see or hear but the screen does not show; settings in the minimap and compass strip menus)", true)
    opts.apply = function()
        readOptions()
        applyOptions()
    end
end

Events.OnMainMenuEnter.Add(readOptions)
Events.OnGameStart.Add(function()
    readOptions()
    applyOptions()
    UI.log(UI.settingsLine())
end)

local info = getModInfoByID("RVFUI")
print("[RVFUI] " .. tostring(info and info:getModVersion()) .. " ready")
