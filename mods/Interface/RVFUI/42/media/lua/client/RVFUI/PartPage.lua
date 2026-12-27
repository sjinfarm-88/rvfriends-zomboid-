require "ISUI/ISPanel"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Scroll"
require "RVFUI/Figure"
require "RVFUI/Protection"
require "RVFUI/Warmth"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Figure = UI.Figure
if UI.PartPage then return end

local PartPage = {}
UI.PartPage = PartPage

local READ_MS = 500
local DETAIL_LINES = 7
local WRAP_CACHE = 400
local TWO_COLUMNS = 760

function PartPage.wrap(text, width, font)
    local lines, line = {}, ""
    for word in tostring(text):gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if line ~= "" and Theme.textWidth(try, font) > width then
            lines[#lines + 1] = line
            line = word
        else
            line = try
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

local Panel = ISPanel:derive("RVFUIPartPage")
PartPage.Panel = Panel

function Panel:new(x, y, w, h, player, page)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.page = page
    o.background = false
    o.state = {}
    o.hits = {}
    o.scroll = 0
    o.nextRead = 0
    o.wraps, o.wrapCount = {}, 0
    o.fontH = Theme.fontHeight()
    return o
end

function Panel:rebuild()
    if not self.player or self.player:isDead() then return end
    self.female = self.player:isFemale()
    self.data = UI.guard("page " .. self.page.id, self.page.read, self.player, self.state)
    self.nextRead = getTimestampMs() + READ_MS
end

-- A page that came from another mod keeps its own panel as the plain layout
function Panel:showPlain()
    local plain = self.page.plain
    if not plain or self.nextRead == 0 then return end
    local wanted, child = not self:boarded(), self.plain
    if wanted and not child then
        child = UI.buildPanel({ id = self.page.id, create = plain.create }, self.player, 0, 0, self.width, self.height)
        if not child then return end
        child.rvf = self.rvf
        self:addChild(child)
        local host = self.parent and self.parent.rvf
        if host and host.guardChild then host.guardChild(child) end
        self.plain = child
    end
    if not child then return end
    child:setVisible(wanted)
    if wanted and (child:getWidth() ~= self.width or child:getHeight() ~= self.height) then UI.resizePanel(plain, child, 0, 0, self.width, self.height) end
end

function Panel:refresh()
    if not self:getIsVisible() then return end
    if getTimestampMs() >= self.nextRead then self:rebuild() end
    self:showPlain()
end

function Panel:onShow()
    self.state.sure, self.state.path = nil, nil
    self:rebuild()
end

function Panel:layout()
    self.wraps, self.wrapCount = {}, 0
    self:showPlain()
end

function Panel:hit(kind, x, y, w, h, data)
    table.insert(self.hits, { kind = kind, x = x, y = y, w = w, h = h, data = data })
end

function Panel:hitAt(x, y)
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then return h end
    end
    return nil
end

function Panel:under(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end

function Panel:wrapped(text, w)
    local key = w .. "|" .. text
    local lines = self.wraps[key]
    if not lines then
        if self.wrapCount >= WRAP_CACHE then self.wraps, self.wrapCount = {}, 0 end
        lines = PartPage.wrap(text, w)
        self.wraps[key] = lines
        self.wrapCount = self.wrapCount + 1
    end
    return lines
end

function Panel:button(label, x, y, data, on)
    local w = Theme.textWidth(label) + 20
    local h = self.fontH + 8
    local c = on and C.select or C.row
    self:drawRect(x, y, w, h, self:under(x, y, w, h) and 1 or 0.85, c.r, c.g, c.b)
    self:drawRectBorder(x, y, w, h, 0.6, C.faint.r, C.faint.g, C.faint.b)
    Theme.text(self, label, x + 10, y + 4, on and C.text or C.dim)
    self:hit("button", x, y, w, h, data)
    return w
end

function Panel:drawButtons(y)
    local x = 0
    for _, b in ipairs(self.page.buttons(self.state)) do x = x + self:button(b.label, x, y, b.data, b.on) + 6 end
    return y + self.fontH + 14
end

function Panel:lineHeight(line, w)
    if line.kind == "head" then return self.fontH + 10 end
    if line.kind == "stat" or line.kind == "band" then return self.fontH + 14 end
    if line.kind == "bar" then return self.fontH + 6 end
    return #self:wrapped(line.text, w) * (self.fontH + 2) + 2
end

function Panel:meter(x, y, w, h, value, c)
    self:drawRect(x, y, w, h, 0.6, C.row.r, C.row.g, C.row.b)
    local fill = math.floor(w * math.max(0, math.min(1, value)))
    if fill > 0 then self:drawRect(x, y, fill, h, 0.95, c.r, c.g, c.b) end
end

function Panel:drawBand(line, x, y, w)
    local span = line.max - line.min
    local function at(v) return x + math.floor((math.max(line.min, math.min(line.max, v)) - line.min) / span * w) end
    local by, bh = y + self.fontH + 6, 5
    for _, b in ipairs(line.bands) do
        local bx = at(b.from)
        self:drawRect(bx, by, at(b.to) - bx, bh, 0.6, b.c.r, b.c.g, b.c.b)
    end
    self:drawRect(at(line.value) - 1, by - 3, 3, bh + 6, 1, 1, 1, 1)
end

function Panel:drawLine(line, x, y, w, lh, clip, selected)
    local k = line.kind
    if k == "head" then
        Theme.text(self, line.text, x, y + 4, C.accent)
        self:drawRect(x, y + lh - 3, w, 1, 0.4, C.accent.r, C.accent.g, C.accent.b)
    elseif k == "stat" then
        Theme.text(self, Theme.fit(line.text, w - Theme.textWidth("100%") - 16), x, y + 2, C.dim)
        Theme.textRight(self, UI.Protection.percent(line.value), x + w, y + 2, C.text)
        self:meter(x, y + self.fontH + 6, w, 4, line.value, (UI.Protection.colour(line.value)))
    elseif k == "band" then
        Theme.text(self, Theme.fit(line.text, w - Theme.textWidth(line.right) - 16), x, y + 2, C.text)
        Theme.textRight(self, line.right, x + w, y + 2, line.c)
        self:drawBand(line, x, y, w)
    elseif k == "bar" then
        local inside = y >= clip.y and y + lh <= clip.y + clip.h
        local over = line.part ~= nil and inside and self:under(x - 4, y, w + 8, lh)
        if over then self.rowOver = line.part end
        if over or (line.part ~= nil and line.part == selected) then
            self:drawRect(x - 4, y, w + 8, lh, over and 0.5 or 0.35, C.select.r, C.select.g, C.select.b)
        end
        local nameW = math.floor(w * 0.30)
        local barW = math.floor(w * 0.28)
        Theme.text(self, Theme.fit(line.text, nameW - 6), x, y + 2, C.text)
        self:meter(x + nameW, y + 5, barW, math.max(4, self.fontH - 8), line.value, line.c or C.accent)
        Theme.text(self, line.right or "", x + nameW + barW + 8, y + 2, C.text)
        if line.sub and line.sub ~= "" then
            local subX = x + nameW + barW + 8 + Theme.textWidth(line.right or "") + 12
            Theme.textRight(self, Theme.fit(line.sub, x + w - subX), x + w, y + 2, C.faint)
        end
        if line.part and inside then self:hit("row", x - 4, y, w + 8, lh, line.part) end
    else
        local ty = y
        for _, text in ipairs(self:wrapped(line.text, w)) do
            Theme.text(self, text, x, ty, line.c or C.dim)
            ty = ty + self.fontH + 2
        end
    end
end

function Panel:drawLines(lines, x, y, w, h, selected)
    Theme.panel(self, Theme.tex.inner, x, y, w, h, 0.9)
    local innerW = w - 24
    local total = 0
    for _, line in ipairs(lines) do total = total + self:lineHeight(line, innerW) end
    local clip = { y = y + 6, h = h - 12 }
    self.scroll = math.max(0, math.min(self.scroll, total - clip.h))
    self:setStencilRect(x, clip.y, w, clip.h)
    local ty = clip.y - self.scroll
    for _, line in ipairs(lines) do
        local lh = self:lineHeight(line, innerW)
        if ty + lh >= clip.y and ty <= clip.y + clip.h then self:drawLine(line, x + 10, ty, innerW, lh, clip, selected) end
        ty = ty + lh
    end
    self:clearStencilRect()
    self.bar = { x = x + w - UI.Scroll.WIDTH - 1, y = clip.y, h = clip.h, content = total, scroll = self.scroll }
    UI.Scroll.draw(self, self.bar, self.barGrab ~= nil)
end

function Panel:drawDetails(index, x, y, w, h)
    local page = self.page
    Theme.panel(self, Theme.tex.inner, x, y, w, h, 0.95)
    if not index then
        Theme.text(self, Theme.fit(page.empty or "", w - 24), x + 12, y + 8, C.faint)
        return
    end
    local ty = y + 6
    for _, line in ipairs(page.details(self.data, index)) do
        if ty + self.fontH > y + h - 4 then break end
        local right = line.right or ""
        local rightW = right ~= "" and (Theme.textWidth(right) + 12) or 0
        Theme.text(self, Theme.fit(line.text, w - 24 - rightW), x + 12, ty, line.c or C.dim)
        if rightW > 0 then Theme.textRight(self, right, x + w - 12, ty, C.faint) end
        ty = ty + self.fontH + 2
    end
end

function Panel:drawBody(y, bodyH)
    local page, state, d = self.page, self.state, self.data
    local figH = bodyH - self.fontH - 22
    local figW = math.min(math.floor(self.width * 0.26), math.floor(figH * Figure.W / Figure.H) + 12)
    Theme.panel(self, Theme.tex.inner, 0, y, figW, bodyH, 0.9)
    local f = Figure.place(self.female, 6, y + 6, figW - 12, figH)
    self.figure = f
    local overFigure = Figure.partAt(f, self:getMouseX(), self:getMouseY())
    local shown = overFigure or self.rowOver or state.part
    Figure.draw(self, f, function(i) return page.colour(d, i) end, shown)
    if shown then Theme.text(self, Theme.fit(page.label(d, shown), figW - 12), 6, f.y + f.h + 6, C.text) end
    self:hit("figure", f.x, f.y, f.w, f.h)
    local lx = figW + 8
    local lw = self.width - lx
    local detailsH = (self.fontH + 2) * DETAIL_LINES + 12
    local listH = bodyH - detailsH - 6
    self.rowOver = nil
    self:drawLines(page.lines(d), lx, y, lw, listH, state.part)
    self:drawDetails(overFigure or self.rowOver or state.part, lx, y + listH + 6, lw, detailsH)
end

function Panel:drawColumns(y, bodyH)
    local page, d = self.page, self.data
    local lines, stores = page.lines(d), page.stores(d)
    if self.width < TWO_COLUMNS * Theme.scale() then
        for _, line in ipairs(stores) do lines[#lines + 1] = line end
        return self:drawLines(lines, 0, y, self.width, bodyH)
    end
    local w = math.floor((self.width - 8) / 2)
    self:drawLines(stores, w + 8, y, w, bodyH)
    self:drawLines(lines, 0, y, w, bodyH)
end

function Panel:boardName() return "page layout " .. self.page.id end

-- The new look, drawn by the page itself, when the Health window has it on and there is room
function Panel:boarded()
    return self.page.board ~= nil and self.data ~= nil and self.parent ~= nil and self.parent.board ~= nil
        and not UI.stopped[self:boardName()] and self.parent:board()
end

-- The part whose row was under the mouse in the last picture
function Panel:rowUnder(x, y)
    for _, h in ipairs(self.lastHits or {}) do
        if h.kind == "row" and x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then return h.data end
    end
    return nil
end

function Panel:render()
    self.lastHits = self.hits
    self.hits = {}
    self.fontH = Theme.fontHeight()
    local page = self.page
    if self:boarded() then
        UI.guard(self:boardName(), page.board, self, self.data)
        self:clearStencilRect()
        return
    end
    if page.plain then return end
    local y = page.buttons and self:drawButtons(0) or 0
    local footerH = self.fontH + 6
    local drawing = "page draw " .. page.id
    if not self.data or UI.stopped[drawing] then
        local failed = UI.stopped["page " .. page.id] or UI.stopped[drawing]
        Theme.text(self, failed and "This page stopped after an error (see the console)" or "Reading...", 8, y + 8, failed and C.warn or C.faint)
        return
    end
    UI.guard(drawing, page.stores and self.drawColumns or self.drawBody, self, y, self.height - y - footerH)
    Theme.hint(self, page.hint or "", 0, self.height - footerH + 4, self.width)
end

function Panel:onMouseDown(x, y)
    local h = self:hitAt(x, y)
    if not h then return true end
    local state = self.state
    if self.page.click and self.page.click(self, h, x, y) then return true end
    if h.kind == "act" then
        UI.stopped["page action"] = nil
        UI.guard("page action", self.page.act, self, h.data)
        state.failed = UI.stopped["page action"]
        self:rebuild()
    elseif h.kind == "button" then
        self.page.press(state, h.data)
        self:rebuild()
    elseif h.kind == "row" then
        state.part = state.part ~= h.data and h.data or nil
    elseif h.kind == "figure" then
        local part = self:boarded() and UI.Mannequin.partAt(self.mannequin, x, y) or not self:boarded() and Figure.partAt(self.figure, x, y) or nil
        state.part = state.part ~= part and part or nil
    end
    return true
end

function Panel:onMouseWheel(del)
    self.scroll = self.scroll + del * (self.fontH + 2) * 3
    return true
end

UI.Scroll.listPanel(Panel)

function PartPage.register(page, order)
    UI.registerTab({
        id = page.id,
        title = page.title,
        order = order,
        host = "health",
        badge = page.badge,
        create = function(player, x, y, w, h) return Panel:new(x, y, w, h, player, page) end,
        layout = function(panel) panel:layout() end,
        onShow = function(panel) panel:onShow() end,
        refresh = function(panel) panel:refresh() end,
    })
end

-- Keeps another mod's own panel as the plain layout and draws ours over it
function PartPage.dress(page)
    UI.onTabRegistered(function(def)
        if def.id ~= page.id or def.dressed then return end
        page.plain = { create = def.create, layout = def.layout }
        def.dressed = true
        def.create = function(player, x, y, w, h) return Panel:new(x, y, w, h, player, page) end
        def.layout = function(panel) panel:layout() end
        def.onShow = function(panel) panel:onShow() end
        def.refresh = function(panel) panel:refresh() end
    end)
end

PartPage.register(UI.Protection.page(), 50)
PartPage.register(UI.Warmth.page(), 55)

return PartPage
