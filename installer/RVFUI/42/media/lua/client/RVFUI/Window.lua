require "ISUI/ISCollapsableWindow"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
if UI.Window then return end

local Window = ISCollapsableWindow:derive("RVFUIWindow")
UI.Window = Window

local RAIL_W = 52
local PAD = 8
local REFRESH_MS = 250

function Window:new(x, y, w, h, player)
    local o = ISCollapsableWindow.new(self, x, y, w, h)
    o.player = player
    o.panels = {}
    o.activeId = nil
    o.lastRefresh = 0
    o.minimumWidth = 640
    o.minimumHeight = 380
    o:setTitle("RVF")
    o:setResizable(true)
    return o
end

function Window:contentRect()
    local top = self:titleBarHeight() + PAD
    local x = RAIL_W + PAD * 2
    local bottom = self.resizable and self:resizeWidgetHeight() or 0
    return x, top, self.width - x - PAD, self.height - top - PAD - bottom
end

function Window:host(panel)
    panel.rvf = {
        host = "window",
        player = self.player,
        window = self,
        addControl = function(el)
            el:initialise()
            el:instantiate()
            panel:addChild(el)
            return el
        end,
        placeControl = function(el, x, y, w, h)
            el:setX(x)
            el:setY(y)
            if w then el:setWidth(w) end
            if h then el:setHeight(h) end
        end,
    }
end

function Window:panelFor(def)
    local panel = self.panels[def.id]
    if panel then return panel end
    local x, y, w, h = self:contentRect()
    panel = UI.buildPanel(def, self.player, x, y, w, h)
    if not panel then return nil end
    self:host(panel)
    self:addChild(panel)
    panel:setVisible(false)
    self.panels[def.id] = panel
    UI.resizePanel(def, panel, x, y, w, h)
    return panel
end

function Window:switchTo(id)
    local def = UI.byId[id]
    if not def then return false end
    local old = self.activeId and self.panels[self.activeId]
    if old and self.activeId ~= id then
        UI.call(UI.byId[self.activeId], "onHide", old)
        old:setVisible(false)
    end
    local panel = self:panelFor(def)
    if not panel then return false end
    self.activeId = id
    local x, y, w, h = self:contentRect()
    UI.resizePanel(def, panel, x, y, w, h)
    panel:setVisible(true)
    UI.call(def, "onShow", panel)
    UI.call(def, "refresh", panel)
    return true
end

function Window:relayout()
    local def = self.activeId and UI.byId[self.activeId]
    local panel = self.activeId and self.panels[self.activeId]
    if def and panel then
        local x, y, w, h = self:contentRect()
        UI.resizePanel(def, panel, x, y, w, h)
    end
end

function Window:railTabs()
    return UI.visibleTabs(self.player)
end

function Window:prerender()
    local th = self:titleBarHeight()
    Theme.panel(self, Theme.tex.window, 0, 0, self.width, self.height, 0.94)
    Theme.panel(self, Theme.tex.title, 0, 0, self.width, th, 0.95)
    Theme.text(self, self.title, PAD * 2, math.floor((th - Theme.fontHeight()) / 2), Theme.color.text)
    local _, top, _, h = self:contentRect()
    Theme.panel(self, Theme.tex.content, PAD, top, RAIL_W, h, 0.7)
    local size = RAIL_W - PAD
    local mx, my = self:getMouseX(), self:getMouseY()
    self.railHits = {}
    for i, def in ipairs(self:railTabs()) do
        local y = top + PAD / 2 + (i - 1) * (size + PAD / 2)
        local x = PAD + PAD / 2
        local on = def.id == self.activeId
        local over = mx >= x and mx < x + size and my >= y and my < y + size
        local c = on and Theme.color.select or Theme.color.row
        self:drawRect(x, y, size, size, (on or over) and 0.95 or 0.7, c.r, c.g, c.b)
        if on then self:drawRect(x, y + size - 2, size, 2, 1, Theme.color.accent.r, Theme.color.accent.g, Theme.color.accent.b) end
        local icon = def.icon and Theme.texture(def.icon)
        if icon then
            self:drawTextureScaledAspect(icon, x + 6, y + 6, size - 12, size - 12, 1, 1, 1, 1)
        else
            local label = string.upper(string.sub(def.title, 1, 3))
            local c2 = on and Theme.color.accent or Theme.color.dim
            self:drawTextCentre(label, x + size / 2, y + (size - Theme.fontHeight()) / 2, c2.r, c2.g, c2.b, 1, UIFont.Small)
        end
        if over then self.hoverTitle = def.title end
        table.insert(self.railHits, { x = x, y = y, w = size, h = size, id = def.id })
    end
end

function Window:render()
    ISCollapsableWindow.render(self)
end

function Window:onMouseDown(x, y)
    for _, hit in ipairs(self.railHits or {}) do
        if x >= hit.x and x < hit.x + hit.w and y >= hit.y and y < hit.y + hit.h then
            self:switchTo(hit.id)
            return true
        end
    end
    return ISCollapsableWindow.onMouseDown(self, x, y)
end

function Window:update()
    ISCollapsableWindow.update(self)
    if not self:getIsVisible() then return end
    if self.width ~= self.laidW or self.height ~= self.laidH then
        self.laidW, self.laidH = self.width, self.height
        self:relayout()
    end
    local now = getTimestampMs()
    if now - self.lastRefresh < REFRESH_MS then return end
    self.lastRefresh = now
    local def = self.activeId and UI.byId[self.activeId]
    local panel = self.activeId and self.panels[self.activeId]
    if def and panel then UI.call(def, "refresh", panel) end
end

function Window:close()
    local def = self.activeId and UI.byId[self.activeId]
    local panel = self.activeId and self.panels[self.activeId]
    if def and panel then UI.call(def, "onHide", panel) end
    self:setVisible(false)
end

local window = nil

function UI.openWindow(id)
    local player = UI.player()
    if not player then return end
    if window and window.player ~= player then
        window:removeFromUIManager()
        window = nil
    end
    if not window then
        local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
        local w, h = math.floor(sw * 0.62), math.floor(sh * 0.7)
        window = Window:new(math.floor((sw - w) / 2), math.floor((sh - h) / 2), w, h, player)
        window:initialise()
        window:instantiate()
        window:addToUIManager()
    end
    window:setVisible(true)
    window:bringToTop()
    local tabs = UI.visibleTabs(player)
    local target = id or window.activeId or (tabs[1] and tabs[1].id)
    if target then window:switchTo(target) end
end

function UI.closeWindow()
    if window and window:getIsVisible() then window:close() end
end

function UI.windowOpen()
    return window ~= nil and window:getIsVisible()
end

function UI.toggleWindow(id)
    if UI.windowOpen() and (id == nil or window.activeId == id) then UI.closeWindow() else UI.openWindow(id) end
end

Events.OnPlayerDeath.Add(function()
    if window then
        window:removeFromUIManager()
        window = nil
    end
end)
