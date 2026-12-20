require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "ISUI/ISUI3DModel"
require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Sections"
require "RVFCreator/Start"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local col = C.color

local Screen = ISPanel:derive("RVFCreatorScreen")
C.Screen = Screen

local BAR = 52
local RAIL = 210
local PAD = 12
local TIP = 96

local function sectionTitle(s)
    return C.text(s.title, s.fallback)
end

function Screen.open()
    local ms = MainScreen.instance
    M.prepare()
    C.Start.reset()
    if Screen.instance then Screen.instance:close() end
    local o = Screen:new(0, 0, ms:getWidth(), ms:getHeight())
    o:initialise()
    o:instantiate()
    ms:addChild(o)
    o:bringToTop()
    Screen.instance = o
    o:select(C.Sections.list[1])
end

function Screen:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.scroll = 0
    o.rows = {}
    o.search = ""
    o.message = nil
    o.turnAccum = 0
    o:setAnchorRight(true)
    o:setAnchorBottom(true)
    return o
end

function Screen:createChildren()
    self.avatar = ISUI3DModel:new(0, 0, 10, 10)
    self:addChild(self.avatar)
    self.avatar:setState("idle")
    self.avatar:setDirection(IsoDirections.S)
    self.avatar:setIsometric(false)
    self.avatar:setDoRandomExtAnimations(true)
    self.avatar:setSurvivorDesc(MainScreen.instance.desc)
    local screen = self
    self.avatar.onMouseDown = function(_, x) screen.turning = x; return true end
    self.avatar.onMouseMove = function(_, dx) screen:turn(dx) end
    self.avatar.onMouseMoveOutside = function(_, dx) screen:turn(dx) end
    self.avatar.onMouseUp = function() screen.turning = nil; return true end
    self.avatar.onMouseUpOutside = function() screen.turning = nil end

    self.searchBox = ISTextEntryBox:new("", 0, 0, 10, 26)
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox:setClearButton(true)
    self.searchBox.onTextChange = function(box) screen.search = box:getInternalText() or ""; screen.scroll = 0; screen:rebuild() end
    self:addChild(self.searchBox)

    self.firstBox = ISTextEntryBox:new("", 0, 0, 10, 26)
    self.lastBox = ISTextEntryBox:new("", 0, 0, 10, 26)
    for _, box in ipairs({ self.firstBox, self.lastBox }) do
        box:initialise()
        box:instantiate()
        box.onTextChange = function() screen:readNames() end
        self:addChild(box)
    end
    self:syncNames()
    self:layout()
end

function Screen:syncNames()
    if not self.firstBox then return end
    local first, last = M.name()
    self.firstBox:setText(first or "")
    self.lastBox:setText(last or "")
end

function Screen:readNames()
    M.setName(self.firstBox:getInternalText(), self.lastBox:getInternalText())
end

function Screen:geometry()
    local w, h = self.width, self.height
    local side = math.max(380, math.floor(w * 0.36))
    local stage = { x = RAIL, y = BAR, w = w - RAIL - side, h = h - BAR }
    local panel = { x = w - side, y = BAR, w = side, h = h - BAR }
    return stage, panel
end

function Screen:layout()
    local stage, panel = self:geometry()
    local ah = stage.h - 90
    local aw = math.floor(ah / 2)
    self.avatar:setX(stage.x + (stage.w - aw) / 2)
    self.avatar:setY(stage.y + 40)
    self.avatar:setWidth(aw)
    self.avatar:setHeight(ah)
    local top = panel.y + PAD + D.height(D.FONT_LARGE) + 8
    local inner = panel.w - 2 * PAD
    self.searchBox:setX(panel.x + PAD)
    self.searchBox:setY(top)
    self.searchBox:setWidth(inner)
    local half = math.floor((inner - 8) / 2)
    self.firstBox:setX(panel.x + PAD)
    self.firstBox:setY(top + 18)
    self.firstBox:setWidth(half)
    self.lastBox:setX(panel.x + PAD + half + 8)
    self.lastBox:setY(top + 18)
    self.lastBox:setWidth(half)
    self.listTop = top
    if self.section then
        if self.section.search then self.listTop = top + 34 end
        if self.section.names then self.listTop = top + 52 end
    end
    self:measure()
end

function Screen:onResize()
    ISPanel.onResize(self)
    self:layout()
end

function Screen:select(section)
    self.section = section
    self.scroll = 0
    self.clothingSlot = nil
    self.injuryPart = nil
    self.pendingDelete = nil
    self.search = ""
    self.searchBox:setText("")
    self.searchBox:setVisible(section.search == true)
    self.firstBox:setVisible(section.names == true)
    self.lastBox:setVisible(section.names == true)
    if section.face then
        self.avatar:setZoom(10)
        self.avatar:setYOffset(-0.8)
    else
        self.avatar:setZoom(0)
        self.avatar:setYOffset(0)
    end
    self:layout()
    self:rebuild()
end

function Screen:rebuild()
    local ok, rows = pcall(self.section.build, self)
    if not ok then
        C.log("section " .. self.section.id .. " failed: " .. tostring(rows))
        rows = {}
    end
    self.rows = rows
    self:measure()
end

function Screen:measure()
    local _, panel = self:geometry()
    local w = panel.w - 2 * PAD
    local total = 0
    for _, r in ipairs(self.rows or {}) do
        if r.measure then r.h = r.measure(w) end
        total = total + (r.h or 0)
    end
    self.contentHeight = total
end

function Screen:changed()
    self.avatar:setSurvivorDesc(MainScreen.instance.desc)
    self:rebuild()
end

function Screen:flash(text)
    self.message = { text = text, until_ = getTimestampMs() + 4000 }
end

function Screen:turn(dx)
    if not self.turning then return end
    self.turnAccum = self.turnAccum + (dx or 0)
    while math.abs(self.turnAccum) >= 24 do
        local dir = self.avatar:getDirection()
        if self.turnAccum > 0 then
            self.avatar:setDirection(dir:RotLeft())
            self.turnAccum = self.turnAccum - 24
        else
            self.avatar:setDirection(dir:RotRight())
            self.turnAccum = self.turnAccum + 24
        end
    end
end

function Screen:listArea()
    local _, panel = self:geometry()
    return panel.x + PAD, self.listTop, panel.w - 2 * PAD, panel.y + panel.h - self.listTop - TIP - PAD
end

function Screen:rowAt(mx, my)
    local lx, ly, lw, lh = self:listArea()
    if not D.inside(mx, my, lx, ly, lw, lh) then return nil end
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if my >= y and my < y + r.h then return r, mx - lx, my - y, lw end
        y = y + r.h
    end
end

function Screen:barButtons()
    local w = self.width
    return {
        play = { x = w - 150, y = 9, w = 138, h = BAR - 18 },
        random = { x = w - 300, y = 9, w = 138, h = BAR - 18 },
        back = { x = w - 420, y = 9, w = 108, h = BAR - 18 },
    }
end

function Screen:prerender()
    local stage, panel = self:geometry()
    D.rect(self, 0, 0, self.width, self.height, col.bg, 0.97)
    D.rect(self, 0, 0, self.width, BAR, col.panel)
    D.rect(self, 0, BAR - 1, self.width, 1, col.line)
    D.text(self, "RVF Creator", PAD + 4, (BAR - D.height(D.FONT_LARGE)) / 2, col.accent, D.FONT_LARGE)

    local points = M.points()
    local label = C.text("UI_RVFCreator_points", "Points left") .. "  "
    local px = self.width - 450
    D.textRight(self, label, px - D.width(D.FONT_LARGE, tostring(points)) - 6, (BAR - D.height(D.FONT_SMALL)) / 2, col.dim)
    D.textRight(self, tostring(points), px, (BAR - D.height(D.FONT_LARGE)) / 2, points >= 0 and col.good or col.bad, D.FONT_LARGE)

    local mx, my = self:getMouseX(), self:getMouseY()
    local b = self:barButtons()
    D.button(self, b.back.x, b.back.y, b.back.w, b.back.h, C.text("UI_RVFCreator_back", "Back"), D.inside(mx, my, b.back.x, b.back.y, b.back.w, b.back.h))
    D.button(self, b.random.x, b.random.y, b.random.w, b.random.h, C.text("UI_RVFCreator_random", "Random look"), D.inside(mx, my, b.random.x, b.random.y, b.random.w, b.random.h))
    if M.canPlay() then
        D.button(self, b.play.x, b.play.y, b.play.w, b.play.h, C.text("UI_RVFCreator_play", "Play"), D.inside(mx, my, b.play.x, b.play.y, b.play.w, b.play.h), true)
    else
        D.button(self, b.play.x, b.play.y, b.play.w, b.play.h, C.text("UI_RVFCreator_overBudget", "Too many points"), false)
    end

    D.rect(self, 0, BAR, RAIL, self.height - BAR, col.panel)
    local y = BAR + PAD
    for _, s in ipairs(C.Sections.list) do
        local on = s == self.section
        local hot = D.inside(mx, my, PAD, y, RAIL - 2 * PAD, 36)
        if on or hot then D.rect(self, PAD, y, RAIL - 2 * PAD, 36, on and col.select or col.rowHover) end
        D.text(self, sectionTitle(s), PAD * 2, y + (36 - D.height(D.FONT_MEDIUM)) / 2, on and col.text or col.dim, D.FONT_MEDIUM)
        y = y + 40
    end
    local heritage = M.heritage()
    local prof = M.profession()
    local first, last = M.name()
    D.text(self, (first or "") .. " " .. (last or ""), stage.x + PAD * 2, stage.y + PAD, col.text, D.FONT_LARGE)
    local sub = (heritage and heritage.name or "") .. (prof and ("  -  " .. prof:getUIName()) or "")
    D.text(self, sub, stage.x + PAD * 2, stage.y + PAD + D.height(D.FONT_LARGE), heritage and heritage.id ~= "human" and col.elf or col.dim)
    D.textCentre(self, C.text("UI_RVFCreator_drag", "Drag to turn"), stage.x + stage.w / 2, stage.y + stage.h - 30, col.faint)

    D.rect(self, panel.x, panel.y, panel.w, panel.h, col.panel)
    D.rect(self, panel.x, panel.y, 1, panel.h, col.line)
    D.text(self, sectionTitle(self.section), panel.x + PAD, panel.y + PAD, col.text, D.FONT_LARGE)
end

function Screen:render()
    local lx, ly, lw, lh = self:listArea()
    local mx, my = self:getMouseX(), self:getMouseY()
    local hotRow = self:rowAt(mx, my)
    self:setStencilRect(lx, ly, lw, lh)
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if y + r.h >= ly and y <= ly + lh then r.draw(self, lx, y, lw, r.h, r == hotRow and r.click ~= nil) end
        y = y + r.h
    end
    self:clearStencilRect()

    local tipY = ly + lh + 6
    D.rect(self, lx, tipY, lw, TIP, col.row)
    local text = hotRow and hotRow.tip
    local colour = col.dim
    if self.message and getTimestampMs() < self.message.until_ then
        text, colour = self.message.text, col.bad
    end
    if text then
        local lines = D.wrap(text, D.FONT_SMALL, lw - 16)
        for i = 1, math.min(#lines, math.floor((TIP - 8) / D.height(D.FONT_SMALL))) do
            D.text(self, lines[i], lx + 8, tipY + 4 + (i - 1) * D.height(D.FONT_SMALL), colour)
        end
    end
end

function Screen:onMouseWheel(del)
    local _, _, _, lh = self:listArea()
    local maxScroll = math.max(0, (self.contentHeight or 0) - lh)
    self.scroll = math.max(0, math.min(maxScroll, self.scroll + del * 40))
    return true
end

function Screen:onMouseDown(x, y)
    local b = self:barButtons()
    if D.inside(x, y, b.play.x, b.play.y, b.play.w, b.play.h) then self:play() return true end
    if D.inside(x, y, b.random.x, b.random.y, b.random.w, b.random.h) then
        M.randomLook()
        self:syncNames()
        self:changed()
        return true
    end
    if D.inside(x, y, b.back.x, b.back.y, b.back.w, b.back.h) then self:back() return true end
    local sy = BAR + PAD
    for _, s in ipairs(C.Sections.list) do
        if D.inside(x, y, PAD, sy, RAIL - 2 * PAD, 36) then self:select(s) return true end
        sy = sy + 40
    end
    local row, rx, ry, rw = self:rowAt(x, y)
    if row and row.click then
        getSoundManager():playUISound("UIActivateButton")
        local ok, err = pcall(row.click, rx, ry, rw)
        if not ok then C.log("click failed: " .. tostring(err)) end
    end
    return true
end

function Screen:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:back() end
end

function Screen:close()
    self:setVisible(false)
    if self.parent then self.parent:removeChild(self) end
    if Screen.instance == self then Screen.instance = nil end
end

function Screen:back()
    self:close()
    M.back()
end

function Screen:play()
    if not M.canPlay() then
        self:flash(C.text("UI_RVFCreator_overBudgetTip", "You've spent more points than you have. Drop a good trait or take a bad one."))
        return
    end
    self:readNames()
    C.Start.commit()
    self:close()
    M.play()
end

return Screen
