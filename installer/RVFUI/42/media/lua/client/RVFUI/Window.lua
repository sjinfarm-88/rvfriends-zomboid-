require "ISUI/ISCollapsableWindow"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
if UI.Window then return end

local Window = ISCollapsableWindow:derive("RVFUIWindow")
UI.Window = Window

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
    o:setWantKeyEvents(true)
    return o
end

function Window:tabBarRect()
    local th = self:titleBarHeight()
    return PAD, th + PAD, self.width - PAD * 2, Theme.fontHeight(Theme.titleFont()) + 14
end

function Window:contentRect()
    local _, barY, _, barH = self:tabBarRect()
    local top = barY + barH + PAD
    local bottom = self.resizable and self:resizeWidgetHeight() or 0
    return PAD, top, self.width - PAD * 2, self.height - top - PAD - bottom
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

function Window:tabKey(def)
    if def.id ~= "inventory" then return nil end
    local key = UI.options.windowKey
    if not key or key <= 0 then return nil end
    local ok, name = pcall(getKeyName, key)
    return ok and name or nil
end

function Window:drawTab(def, x, y, h, mx, my)
    local font = Theme.titleFont()
    local icon = def.icon and Theme.texture(def.icon)
    local iconW = icon and (h - 12) or 0
    local key = self:tabKey(def)
    local keyW = key and (Theme.textWidth(key) + 12) or 0
    local w = 16 + (icon and iconW + 8 or 0) + Theme.textWidth(def.title, font) + (key and keyW + 8 or 0)
    local on = def.id == self.activeId
    local over = mx >= x and mx < x + w and my >= y and my < y + h
    local c = on and C.select or C.row
    self:drawRect(x, y, w, h, (on or over) and 0.95 or 0.7, c.r, c.g, c.b)
    if on then self:drawRect(x, y + h - 3, w, 3, 1, C.accent.r, C.accent.g, C.accent.b) end
    local tx = x + 8
    if icon then
        self:drawTextureScaledAspect(icon, tx, y + 6, iconW, iconW, 1, 1, 1, 1)
        tx = tx + iconW + 8
    end
    Theme.text(self, def.title, tx, y + (h - Theme.fontHeight(font)) / 2, on and C.text or C.dim, 1, font)
    if key then
        local kx = tx + Theme.textWidth(def.title, font) + 8
        local kh = Theme.fontHeight() + 4
        local ky = y + (h - kh) / 2
        self:drawRectBorder(kx, ky, keyW, kh, 0.8, C.faint.r, C.faint.g, C.faint.b)
        Theme.text(self, key, kx + 6, ky + 2, C.dim)
    end
    table.insert(self.tabHits, { x = x, y = y, w = w, h = h, id = def.id })
    return w
end

function Window:prerender()
    local th = self:titleBarHeight()
    Theme.panel(self, Theme.tex.window, 0, 0, self.width, self.height, 0.94)
    Theme.panel(self, Theme.tex.title, 0, 0, self.width, th, 0.95)
    Theme.text(self, self.title, PAD * 2, math.floor((th - Theme.fontHeight()) / 2), C.text)
    local bx, by, bw, bh = self:tabBarRect()
    self:drawRect(bx, by + bh - 1, bw, 1, 0.5, C.faint.r, C.faint.g, C.faint.b)
    local mx, my = self:getMouseX(), self:getMouseY()
    self.tabHits = {}
    local x = bx
    for _, def in ipairs(UI.visibleTabs(self.player)) do
        x = x + self:drawTab(def, x, by, bh, mx, my) + 4
    end
    local key = self:tabKey(UI.byId.inventory or {})
    if key then Theme.textRight(self, key .. " closes", bx + bw, by + (bh - Theme.fontHeight()) / 2, C.faint) end
end

function Window:render()
    ISCollapsableWindow.render(self)
end

function Window:onMouseDown(x, y)
    for _, hit in ipairs(self.tabHits or {}) do
        if x >= hit.x and x < hit.x + hit.w and y >= hit.y and y < hit.y + hit.h then
            self:switchTo(hit.id)
            return true
        end
    end
    return ISCollapsableWindow.onMouseDown(self, x, y)
end

function Window:mouseInside()
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= 0 and my >= 0 and mx < self.width and my < self.height
end

function Window:activePanel()
    local def = self.activeId and UI.byId[self.activeId]
    return def, def and self.panels[self.activeId]
end

function Window:isKeyConsumed(key)
    if key == Keyboard.KEY_ESCAPE then return true end
    local def, panel = self:activePanel()
    return panel ~= nil and self:mouseInside() and UI.call(def, "consumesKey", panel, key) == true
end

function Window:onKeyRelease(key)
    local def, panel = self:activePanel()
    if key == Keyboard.KEY_ESCAPE then
        if not (panel and UI.call(def, "consumesKey", panel, key) == true and UI.call(def, "keyPressed", panel, key) == true) then
            self:close()
        end
        return
    end
    if panel and self:mouseInside() then UI.call(def, "keyPressed", panel, key) end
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
