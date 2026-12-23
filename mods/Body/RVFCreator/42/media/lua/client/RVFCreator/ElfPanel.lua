require "ISUI/ISPanel"
require "ISUI/ISButton"
require "RVFCreator/Core"
require "RVFCreator/Draw"
require "RVFCreator/Widgets"
require "RVFCreator/Model"
require "RVFCreator/Start"
require "RVFCreator/Sections"

local C = RVFCreator
local D = C.Draw
local M = C.Model
local St = C.Start
local col = C.color
local T = C.text

local ElfPanel = ISPanel:derive("RVFCreatorElfPanel")
C.ElfPanel = ElfPanel

local sz = D.px
local PAD, HEAD, FOOT, SB = 14, 44, 58, 10
local BUTTON_GAP, BUTTON_PAD = 10, 60

table.insert(D.measures, function() PAD, HEAD, FOOT, SB = sz(14), sz(44), sz(58), sz(10) end)

ElfPanel.TABS = {
    { id = "heritage", label = "UI_RVFCreator_heritageTab", fallback = "Heritage" },
    { id = "implants", label = "UI_RVFCreator_implantsTab", fallback = "Implants" },
}

function ElfPanel.available()
    return #M.heritages() > 0
end

function ElfPanel.open()
    if ElfPanel.instance then ElfPanel.instance:close() end
    D.setSize()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local w = math.min(sz(900), sw - sz(40))
    local h = math.min(sz(640), sh - sz(40))
    local o = ElfPanel:new((sw - w) / 2, (sh - h) / 2, w, h)
    o:initialise()
    o:instantiate()
    o:addToUIManager()
    o:setWantKeyEvents(true)
    o:setAlwaysOnTop(true)
    ElfPanel.instance = o
    o:rebuild()
    C.logWindow("Elf and implants window", true)
    return o
end

function ElfPanel:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.moveWithMouse = true
    o.scroll = 0
    o.rows = {}
    o.tab = "heritage"
    return o
end

function ElfPanel:rebuild()
    local build = self.tab == "implants" and C.Sections.implants or C.Sections.heritage
    self.idleCard = nil
    local ok, rows = pcall(build, self)
    if not ok then
        C.log("elf panel page " .. self.tab .. " failed: " .. tostring(rows))
        rows = {}
    end
    self.rows = rows
    self:measure()
end

function ElfPanel:changed()
    self:rebuild()
end

function ElfPanel:flash(text, good)
    self.message = { text = text, good = good, until_ = getTimestampMs() + 4000 }
end

function ElfPanel:listArea()
    local x = PAD
    local y = HEAD + D.height(D.FONT_SMALL) + sz(22)
    local w = math.floor((self.width - PAD * 3) * 0.58)
    return x, y, w - SB - sz(4), self.height - y - FOOT
end

function ElfPanel:cardArea()
    local lx, ly, lw, lh = self:listArea()
    local x = lx + lw + SB + sz(4) + PAD
    return x, ly, self.width - x - PAD, lh
end

function ElfPanel:measure()
    local _, _, w, lh = self:listArea()
    local total = 0
    for _, r in ipairs(self.rows) do
        if r.measure then r.h = r.measure(w) end
        total = total + (r.h or 0)
    end
    self.contentHeight = total
    self.scroll = math.max(0, math.min(math.max(0, total - lh), self.scroll or 0))
end

function ElfPanel:targetAt(mx, my)
    local lx, ly, lw, lh = self:listArea()
    if not D.inside(mx, my, lx, ly, lw, lh) then return nil end
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if my >= y and my < y + r.h then
            if r.hit then return r.hit(mx - lx, my - y, lw), r end
            return nil, r
        end
        y = y + r.h
    end
end

function ElfPanel:tabRects()
    local out = {}
    local x = PAD
    local h = D.height(D.FONT_SMALL) + sz(10)
    for _, t in ipairs(ElfPanel.TABS) do
        local label = T(t.label, t.fallback)
        local w = D.width(D.FONT_SMALL, label) + sz(20)
        table.insert(out, { tab = t.id, label = label, x = x, y = HEAD + sz(4), w = w, h = h })
        x = x + w + sz(6)
    end
    return out
end

function ElfPanel:doneRect()
    return { x = self.width - PAD - sz(150), y = self.height - FOOT + sz(12), w = sz(150), h = sz(34) }
end

function ElfPanel:pointsLeft()
    local _, prof = M.screens()
    return prof and prof:PointToSpend() or 0
end

function ElfPanel:prerender()
    D.rect(self, 0, 0, self.width, self.height, col.bg, 0.97)
    D.border(self, 0, 0, self.width, self.height, col.line)
    D.text(self, T("UI_RVFCreator_elfPanelTitle", "Elf and implants"), PAD, sz(12), col.accent, D.FONT_MEDIUM)
    local points = self:pointsLeft()
    D.textRight(self, T("UI_RVFCreator_pointsLeft", "Points left: %1", points), self.width - PAD, sz(14), points < 0 and col.bad or col.good, D.FONT_MEDIUM)
    local cx, cy, cw, ch = self:cardArea()
    D.rect(self, cx, cy, cw, ch, col.panel)
end

local function drawCard(ui, card, x, y, w, h)
    if not card then return end
    local lh = D.height(D.FONT_SMALL)
    local ty = y + sz(10)
    D.text(ui, D.fit(card.title or "", D.FONT_MEDIUM, w - sz(20)), x + sz(10), ty, col.text, D.FONT_MEDIUM)
    ty = ty + D.height(D.FONT_MEDIUM) + sz(10)
    for _, line in ipairs(card.lines or {}) do
        if ty > y + h - lh then return end
        D.text(ui, line[1], x + sz(10), ty, col.faint)
        ty = ty + lh
        for _, l in ipairs(D.wrap(D.plain(line[2] or ""), D.FONT_SMALL, w - sz(20))) do
            if ty > y + h - lh then return end
            D.text(ui, l, x + sz(10), ty, line[3] or col.dim)
            ty = ty + lh
        end
        ty = ty + sz(8)
    end
end

function ElfPanel:render()
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, r in ipairs(self:tabRects()) do
        D.chip(self, r.x, r.y, r.label, r.tab == self.tab, D.inside(mx, my, r.x, r.y, r.w, r.h))
    end
    local hover, hoverRow = self:targetAt(mx, my)
    local lx, ly, lw, lh = self:listArea()
    self:setStencilRect(lx, ly, lw, lh)
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if y + r.h >= ly and y <= ly + lh then r.draw(self, lx, y, lw, r.h, r == hoverRow and hover or nil) end
        y = y + r.h
    end
    self:clearStencilRect()
    local total = self.contentHeight or 0
    if total > lh then
        local th = math.max(sz(30), lh * lh / total)
        local ty = ly + (lh - th) * self.scroll / (total - lh)
        D.rect(self, lx + lw + sz(4), ly, SB, lh, col.row)
        D.rect(self, lx + lw + sz(4), ty, SB, th, col.dim)
    end
    drawCard(self, hover and hover.card or self.idleCard, self:cardArea())
    local b = self:doneRect()
    D.button(self, b.x, b.y, b.w, b.h, T("UI_RVFCreator_elfPanelDone", "Done"), D.inside(mx, my, b.x, b.y, b.w, b.h), true)
    local text, colour
    if self.message and getTimestampMs() < self.message.until_ then
        text, colour = self.message.text, self.message.good and col.good or col.bad
    else
        text, colour = T("UI_RVFCreator_elfPanelHint", "Heritage is a trait: it also shows in your trait list. Implants come at the start of the game."), col.dim
    end
    D.text(self, D.fit(text, D.FONT_SMALL, b.x - PAD * 2), PAD, b.y + sz(9), colour)
end

function ElfPanel:onMouseWheel(del)
    self.scroll = (self.scroll or 0) + del * sz(48)
    self:measure()
    return true
end

function ElfPanel:onMouseDown(x, y)
    for _, r in ipairs(self:tabRects()) do
        if D.inside(x, y, r.x, r.y, r.w, r.h) then
            self.tab = r.tab
            self.scroll = 0
            self:rebuild()
            return true
        end
    end
    local b = self:doneRect()
    if D.inside(x, y, b.x, b.y, b.w, b.h) then self:close() return true end
    local target = self:targetAt(x, y)
    if target and target.click then
        getSoundManager():playUISound("UIActivateButton")
        local ok, err = pcall(target.click)
        if not ok then C.log("elf panel click failed: " .. tostring(err)) end
        return true
    end
    return ISPanel.onMouseDown(self, x, y)
end

function ElfPanel:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:close() end
end

function ElfPanel:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

function ElfPanel:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if ElfPanel.instance == self then
        ElfPanel.instance = nil
        C.logWindow("Elf and implants window", false)
    end
end

function ElfPanel.buttonLabel()
    local h = M.heritage()
    local n = St.pickedImplants and #St.pickedImplants() or 0
    local label = T("UI_RVFCreator_elfButton", "Elf and implants")
    if h and h.id ~= "human" then label = h.name end
    if n > 0 then label = label .. " +" .. n end
    return label
end

function ElfPanel.addButton(prof)
    if prof.rvfElfButton or not prof.resetButton or not ElfPanel.available() then return end
    local w = getTextManager():MeasureStringX(UIFont.Small, T("UI_RVFCreator_elfButton", "Elf and implants")) + BUTTON_PAD
    local button = ISButton:new(prof.resetButton:getX() - BUTTON_GAP - w, prof.resetButton:getY(), w, prof.resetButton:getHeight(),
        T("UI_RVFCreator_elfButton", "Elf and implants"), prof, ElfPanel.open)
    button:initialise()
    button:instantiate()
    button:setAnchorLeft(false)
    button:setAnchorRight(true)
    button:setAnchorTop(false)
    button:setAnchorBottom(true)
    button:setTooltip(T("UI_RVFCreator_elfButtonTip", "Pick human, elf or half-elf, and the implants you start with."))
    prof:addChild(button)
    prof.rvfElfButton = button
end

function ElfPanel.install()
    if ElfPanel.installed or not CharacterCreationProfession then return end
    ElfPanel.installed = true
    local P = CharacterCreationProfession
    local create, points, mouse, prerender = P.create, P.PointToSpend, P.onOptionMouseDown, P.prerender
    P.create = function(self, ...)
        local r = create(self, ...)
        local ok, err = pcall(ElfPanel.addButton, self)
        if not ok then C.log("no Elf and implants button: " .. tostring(err)) end
        return r
    end
    P.PointToSpend = function(self, ...)
        local left = points(self, ...)
        if table.isempty(St.choice.implants) then return left end
        return left - St.implantCost()
    end
    P.onOptionMouseDown = function(self, button, ...)
        if button and button.internal == "RESETTRAITS" then St.choice.implants = {} end
        if button and (button.internal == "BACK" or button.internal == "NEXT") and ElfPanel.instance then ElfPanel.instance:close() end
        return mouse(self, button, ...)
    end
    P.prerender = function(self, ...)
        local r = prerender(self, ...)
        if self.rvfElfButton then self.rvfElfButton:setTitle(ElfPanel.buttonLabel()) end
        return r
    end
    if CharacterCreationMain then
        local init = CharacterCreationMain.initPlayer
        CharacterCreationMain.initPlayer = function(self, ...)
            St.commitImplants()
            return init(self, ...)
        end
    end
    if CoopCharacterCreation then
        local coopInit = CoopCharacterCreation.initPlayer
        CoopCharacterCreation.initPlayer = function(self, ...)
            St.commitImplants()
            return coopInit(self, ...)
        end
    end
end

Events.OnGameBoot.Add(ElfPanel.install)
Events.OnMainMenuEnter.Add(ElfPanel.install)

return ElfPanel
