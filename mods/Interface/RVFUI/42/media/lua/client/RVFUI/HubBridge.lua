require "RVFUI/Core"

local UI = RVFUI
if UI.Bridge then return end

local Bridge = { registered = {}, savedTabs = {}, takenIds = {} }
UI.Bridge = Bridge

local REFRESH_MS = 250
local BLOCKED = { "onMouseDown", "onMouseUp", "onRightMouseDown", "onMouseWheel", "onMouseDoubleClick" }

local TAKES_OVER = {
    skills = { option = "takeOverSkillsKey", key = function() return getCore():getKey(KeybindId.TOGGLE_SKILL_PANEL) end },
    health = { option = "takeOverHealthKey", key = function() return getCore():getKey(KeybindId.TOGGLE_HEALTH_PANEL) end },
}

local function hub()
    return ViewpointUI and ViewpointUI.Hub
end

local function ourIdFor(interfaceId)
    return Bridge.takenIds[interfaceId] or interfaceId
end

local function wrapInterface()
    local VPUI = ViewpointUI
    if Bridge.wrapped or not (VPUI and VPUI.Hub) then return end
    Bridge.wrapped = true
    local Hub = VPUI.Hub
    local open, toggle = Hub.open, Hub.toggle
    Hub.open = function(id, args) return open(ourIdFor(id), args) end
    if toggle then Hub.toggle = function(id, args) return toggle(ourIdFor(id), args) end end
    local VPScreen = VPUI.UI and VPUI.UI.VPScreen
    if VPScreen and VPScreen.switchTo then
        local switchTo = VPScreen.switchTo
        VPScreen.switchTo = function(self, id, args) return switchTo(self, ourIdFor(id), args) end
    end
    local Legacy = VPUI.Legacy
    if Legacy and type(Legacy.tabForKey) == "function" then
        local tabForKey = Legacy.tabForKey
        Legacy.tabForKey = function(key, player)
            local tab = tabForKey(key, player)
            return tab and ourIdFor(tab) or tab
        end
    end
end

local function screenBusy(screen)
    return screen.popup ~= nil or screen.amount ~= nil or screen.drag ~= nil
end

local function attach(screen, inst, el)
    if not el.javaObject then
        el:initialise()
        el:instantiate()
    end
    screen:addChild(el)
    table.insert(inst.children, el)
    el:setVisible(screen.activeId == inst.id)
    if screen.ensureOverlay then pcall(screen.ensureOverlay, screen, true) end
    return el
end

local function yieldToScreen(screen, el)
    for _, name in ipairs(BLOCKED) do
        local own = el[name]
        el[name] = function(self, ...)
            if screenBusy(screen) then return false end
            if own then return own(self, ...) end
            return false
        end
    end
end

local function makeInstance(def, hubId, screen)
    local player = UI.player()
    local c = screen.content or { x = 0, y = 0, w = 800, h = 600 }
    local inst = { id = hubId, children = {}, consumes = {}, lastRefresh = 0 }
    local panel = UI.buildPanel(def, player, c.x, c.y, c.w, c.h)
    if not panel then return nil end
    panel.rvf = {
        host = "hub",
        player = player,
        screen = screen,
        addControl = function(el) return attach(screen, inst, el) end,
        placeControl = function(el, x, y, w, h)
            el:setX(panel:getX() + x)
            el:setY(panel:getY() + y)
            if w then el:setWidth(w) end
            if h then el:setHeight(h) end
        end,
        openMenu = function(x, y, title, actions)
            screen:openMenu(panel:getAbsoluteX() + x, panel:getAbsoluteY() + y, title, actions)
        end,
        guardChild = function(el) yieldToScreen(screen, el) end,
    }
    attach(screen, inst, panel)
    yieldToScreen(screen, panel)
    local rightUp = panel.onRightMouseUp
    panel.onRightMouseUp = function() return false end
    inst.rightClick = function(self, x, y)
        if not rightUp or screen.amount or screen.drag then return false end
        return rightUp(panel, x - panel:getX(), y - panel:getY()) == true
    end
    inst.panel = panel
    inst.layout = function(self, x, y, w, h) UI.resizePanel(def, panel, x, y, w, h) end
    inst.open = function(self, args)
        UI.call(def, "onShow", panel, args)
        UI.call(def, "refresh", panel)
    end
    inst.close = function(self) UI.call(def, "onHide", panel) end
    setmetatable(inst.consumes, { __index = function(_, key) return UI.call(def, "consumesKey", panel, key) == true end })
    inst.keyPressed = function(self, key) return UI.call(def, "keyPressed", panel, key) == true end
    inst.update = function(self, now)
        if now - self.lastRefresh < REFRESH_MS then return end
        self.lastRefresh = now
        UI.call(def, "refresh", panel)
    end
    return inst
end

local function unregister(Hub, id)
    for i = #Hub.tabs, 1, -1 do
        if Hub.tabs[i].id == id then table.remove(Hub.tabs, i) end
    end
    Hub.byId[id] = nil
end

local function dropTile(Hub, def)
    local id = Bridge.registered[def.id]
    if not id then return end
    unregister(Hub, id)
    Bridge.registered[def.id] = nil
end

local function register(def)
    local Hub = hub()
    if not Hub then return end
    local id = "rvf_" .. def.id
    local hubDef = {
        id = id,
        rvfriends = true,
        label = def.title,
        icon = def.icon,
        order = 10 + def.order / 1000,
        visible = def.isVisible,
        create = function(screen) return makeInstance(def, id, screen) end,
    }
    local rule = TAKES_OVER[def.id]
    if rule and UI.options[rule.option] == true then
        local theirs = Hub.byId[def.id]
        if theirs and not theirs.rvfriends then
            Bridge.savedTabs[def.id] = theirs
            unregister(Hub, def.id)
        end
        hubDef.key = rule.key
        Bridge.takenIds[def.id] = id
    end
    Hub.register(hubDef)
    Bridge.registered[def.id] = id
end

function Bridge.sync()
    local Hub = hub()
    if not Hub then return end
    if Hub.isOpen() then Hub.close() end
    for defId, hubId in pairs(Bridge.registered) do
        unregister(Hub, hubId)
        Bridge.registered[defId] = nil
    end
    for interfaceId in pairs(Bridge.takenIds) do
        local theirs = Bridge.savedTabs[interfaceId]
        if theirs and not Hub.byId[interfaceId] then Hub.register(theirs) end
        Bridge.takenIds[interfaceId] = nil
    end
    for _, def in ipairs(UI.tabs) do
        if not UI.hostOf(def) then register(def) end
    end
    wrapInterface()
    if Hub.reset then Hub.reset() end
end

function Bridge.hubTabFor(defId)
    return Bridge.registered[defId]
end

UI.onTabRegistered(function(def)
    local Hub = hub()
    if not Hub then return end
    if UI.hostOf(def) then dropTile(Hub, def) else register(def) end
    for _, page in ipairs(UI.pagesOf(def.id)) do dropTile(Hub, page) end
end)

UI.applyOptions = function()
    Bridge.sync()
end

function UI.screenCovered()
    local Hub = hub()
    if Hub and Hub.isOpen and Hub.isOpen() then return true end
    return UI.windowOpen ~= nil and UI.windowOpen()
end

function UI.openTab(tabId, args)
    local host = UI.hostOf(UI.byId[tabId])
    if host then return UI.openTab(host, { page = tabId }) end
    local Hub = hub()
    local id = Bridge.registered[tabId]
    if UI.viewpointView() and Hub and id then
        Hub.open(id, args)
    elseif UI.openWindow then
        UI.openWindow(tabId, args)
    end
end

local function openInventory(player)
    local inventoryKey = getCore():getKey(KeybindId.TOGGLE_INVENTORY)
    if UI.viewpointView() then
        local Hub = hub()
        if Hub.isOpen() then return Hub.toggle("inventory") end
        if inventoryKey <= 0 or ViewpointUI.Legacy.tabForKey(inventoryKey, player) == "inventory" then return Hub.open("inventory") end
    end
    if inventoryKey > 0 then ISInventoryPage.onKeyPressed(inventoryKey) end
end

Events.OnKeyPressed.Add(function(key)
    if key == nil or key <= 0 or key ~= UI.options.windowKey then return end
    if key == getCore():getKey(KeybindId.TOGGLE_INVENTORY) then return end
    local player = UI.player()
    if not player or player:isDead() then return end
    local cell = getCell()
    if cell and cell:getDrag(player:getPlayerNum()) ~= nil then return end
    openInventory(player)
end)
