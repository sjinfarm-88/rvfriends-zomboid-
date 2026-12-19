require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Inventory/Model"
require "RVFUI/Inventory/Moves"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Model = UI.Inventory.Model
local Moves = UI.Inventory.Moves
if UI.Inventory.Panel then return end

local Panel = ISPanel:derive("RVFUIInventory")
UI.Inventory.Panel = Panel

local PAD = 8
local SIDES = { "near", "you" }
local REBUILD_MS = 500
local BACKPACKS_MS = 1000

function Panel:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.background = false
    o.category = "all"
    o.search = ""
    o.sortIndex = 1
    o.sides = {
        near = { chip = 0, scroll = 0, selected = {}, rows = {}, entries = {}, title = "Nearby" },
        you = { chip = 0, scroll = 0, selected = {}, rows = {}, entries = {}, title = "You" },
    }
    o.counts = {}
    o.hits = {}
    o.lastRebuild = 0
    o.lastBackpacks = 0
    o.fontH = Theme.fontHeight(UIFont.Small)
    o.rowH = math.max(o.fontH + 6, 22)
    return o
end

function Panel:ensureControls()
    if self.searchBox or not self.rvf then return end
    local box = ISTextEntryBox:new("", 0, 0, 200, self.fontH + 8)
    box.font = UIFont.Small
    box.onTextChange = function()
        self.search = box:getInternalText() or ""
        self:rebuild(false)
    end
    self.rvf.addControl(box)
    box:setClearButton(true)
    self.searchBox = box
    self:placeControls()
end

function Panel:placeControls()
    if not self.searchBox or not self.rvf then return end
    self.rvf.placeControl(self.searchBox, 0, 0, math.floor(self.width * 0.38), self.fontH + 8)
end

function Panel:layout()
    self:placeControls()
end

function Panel:entryOf(side)
    local s = self.sides[side]
    return s.chip > 0 and s.entries[s.chip] or nil
end

function Panel:destinationFor(fromSide)
    local pn = self.player:getPlayerNum()
    if fromSide == "near" then
        local e = self:entryOf("you")
        return e and e.container or self.player:getInventory()
    end
    local e = self:entryOf("near")
    if e then return e.container end
    local loot = getPlayerLoot(pn)
    if loot and loot.inventory then return loot.inventory end
    return ISInventoryPage.GetFloorContainer(pn)
end

function Panel:rebuild(refreshPages)
    local player = self.player
    if not player then return end
    for _, side in ipairs(SIDES) do
        local s = self.sides[side]
        local previous = s.chip > 0 and s.entries[s.chip] and s.entries[s.chip].container or nil
        s.entries = Model.containers(player, side, refreshPages)
        s.chip = 0
        if previous then
            for i, e in ipairs(s.entries) do
                if e.container == previous then s.chip = i end
            end
        end
        local source = s.chip > 0 and { s.entries[s.chip] } or s.entries
        local groups, counts = Model.collect(player, source)
        s.counts = counts
        s.rows = Model.filter(groups, self.category, self.search, Model.sortModes[self.sortIndex])
        local keep = {}
        for _, g in ipairs(s.rows) do
            if s.selected[g.key] then keep[g.key] = true end
        end
        s.selected = keep
    end
    self.counts = {}
    for _, c in ipairs(Model.categories) do
        self.counts[c.id] = (self.sides.near.counts[c.id] or 0) + (self.sides.you.counts[c.id] or 0)
    end
    self.lastRebuild = getTimestampMs()
end

function Panel:refresh()
    if not self:getIsVisible() then return end
    self:ensureControls()
    local now = getTimestampMs()
    if now - self.lastRebuild < REBUILD_MS then return end
    local pages = now - self.lastBackpacks >= BACKPACKS_MS
    if pages then self.lastBackpacks = now end
    self:rebuild(pages)
end

function Panel:onShow(args)
    self:ensureControls()
    self:rebuild(true)
    self.lastBackpacks = getTimestampMs()
    local wanted = args and args.containers and args.containers[1]
    if wanted then
        wanted = wanted.container or wanted
        for i, e in ipairs(self.sides.near.entries) do
            if e.container == wanted then self.sides.near.chip = i end
        end
        self:rebuild(false)
    end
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

function Panel:button(label, x, y, kind, data, on)
    local w = Theme.textWidth(label) + 20
    local h = self.fontH + 8
    local over = self:isMouseOver() and self:hitIsUnderMouse(x, y, w, h)
    local c = on and C.select or C.row
    self:drawRect(x, y, w, h, over and 1 or 0.85, c.r, c.g, c.b)
    self:drawRectBorder(x, y, w, h, 0.6, C.faint.r, C.faint.g, C.faint.b)
    Theme.text(self, label, x + 10, y + 4, on and C.text or C.dim)
    self:hit(kind, x, y, w, h, data)
    return w
end

function Panel:hitIsUnderMouse(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end

function Panel:drawTopBar()
    local h = self.fontH + 8
    local x = self.width
    local labels = {
        { "Put loose in", "storeAll" },
        { "Take all", "takeAll" },
        { Model.sortTitles[Model.sortModes[self.sortIndex]], "sort" },
    }
    for _, l in ipairs(labels) do
        local w = Theme.textWidth(l[1]) + 20
        x = x - w
        self:button(l[1], x, 0, l[2])
        x = x - 6
    end
    return h + 6
end

function Panel:drawTabs(y)
    local x = 0
    local h = self.fontH + 8
    for _, c in ipairs(Model.categories) do
        local n = self.counts[c.id] or 0
        local label = c.title .. "  " .. n
        local w = Theme.textWidth(label) + 18
        if x + w > self.width and x > 0 then
            x = 0
            y = y + h + 2
        end
        local on = self.category == c.id
        local over = self:hitIsUnderMouse(x, y, w, h)
        local bg = on and C.select or C.panel
        self:drawRect(x, y, w, h, (on or over) and 0.95 or 0.75, bg.r, bg.g, bg.b)
        local cc = Theme.category[c.id] or C.dim
        self:drawRect(x, y + h - 2, w, 2, on and 1 or 0.5, cc.r, cc.g, cc.b)
        Theme.text(self, label, x + 9, y + 4, on and C.text or (n > 0 and C.dim or C.faint))
        self:hit("tab", x, y, w, h, c.id)
        x = x + w + 3
    end
    return y + h + 8
end

function Panel:drawChips(side, x, y, w)
    local s = self.sides[side]
    local h = self.fontH + 4
    local cx = x
    local list = { { title = side == "near" and "All nearby" or "All yours", index = 0 } }
    for i, e in ipairs(s.entries) do
        local title = e.depth and (string.rep(">", e.depth) .. " " .. e.title) or e.title
        table.insert(list, { title = title, index = i, locked = e.locked })
    end
    for _, chip in ipairs(list) do
        local label = Theme.fit(chip.title, 140)
        local cw = Theme.textWidth(label) + 14
        if cx + cw > x + w and cx > x then
            cx = x
            y = y + h + 3
        end
        local on = s.chip == chip.index
        local bg = on and C.select or C.row
        self:drawRect(cx, y, cw, h, on and 1 or 0.8, bg.r, bg.g, bg.b)
        Theme.text(self, label, cx + 7, y + 2, chip.locked and C.faint or (on and C.text or C.dim))
        local target = chip.index > 0 and s.entries[chip.index].container or nil
        if self.drag and self.drag.active and target and not chip.locked and self:hitIsUnderMouse(cx, y, cw, h) then
            self:drawRectBorder(cx, y, cw, h, 1, C.accent.r, C.accent.g, C.accent.b)
        end
        self:hit("chip", cx, y, cw, h, { side = side, index = chip.index, container = target })
        cx = cx + cw + 4
    end
    return y + h + 6
end

local function weightText(v)
    return string.format("%.1f", v or 0)
end

function Panel:drawColumn(side, x, y, w, bottom)
    local s = self.sides[side]
    Theme.panel(self, Theme.tex.inner, x, y, w, bottom - y, 0.8)
    local ix, iw = x + PAD, w - PAD * 2
    local cy = y + PAD
    Theme.text(self, s.title, ix, cy, C.text, 1, UIFont.Medium)
    local used, cap = Model.weightLine(self.player, side, self:entryOf(side))
    local mh = Theme.fontHeight(UIFont.Medium)
    if cap and cap > 0 then
        Theme.textRight(self, weightText(used) .. " / " .. weightText(cap), ix + iw, cy + mh - self.fontH, C.dim)
    else
        Theme.textRight(self, #s.rows .. " stacks", ix + iw, cy + mh - self.fontH, C.dim)
    end
    cy = cy + mh + 4
    if cap and cap > 0 then
        local f = math.min(1, used / cap)
        local bar = used > cap and C.warn or C.accent
        self:drawRect(ix, cy, iw, 5, 0.8, C.row.r, C.row.g, C.row.b)
        self:drawRect(ix, cy, math.floor(iw * f), 5, 1, bar.r, bar.g, bar.b)
    end
    cy = cy + 10
    cy = self:drawChips(side, ix, cy, iw)
    self:drawRows(side, ix, cy, iw, bottom - PAD - cy)
end

function Panel:drawRows(side, x, y, w, h)
    local s = self.sides[side]
    local rowH = self.rowH
    local total = #s.rows * rowH
    s.scroll = math.max(0, math.min(s.scroll, total - h))
    s.listRect = { x = x, y = y, w = w, h = h }
    self:setStencilRect(x, y, w, h)
    local first = math.floor(s.scroll / rowH) + 1
    local last = math.min(#s.rows, first + math.ceil(h / rowH) + 1)
    local mx, my = self:getMouseX(), self:getMouseY()
    for i = first, last do
        local g = s.rows[i]
        local ry = y + (i - 1) * rowH - s.scroll
        local sel = s.selected[g.key]
        local over = mx >= x and mx < x + w and my >= ry and my < ry + rowH and my >= y and my < y + h
        if over then self.hover = g end
        if sel then
            self:drawRect(x, ry, w, rowH - 1, 0.9, C.select.r, C.select.g, C.select.b)
        elseif over or i % 2 == 0 then
            self:drawRect(x, ry, w, rowH - 1, over and 0.6 or 0.35, C.row.r, C.row.g, C.row.b)
        end
        local cc = Theme.category[g.category] or C.dim
        self:drawRect(x, ry + 2, 4, rowH - 5, 1, cc.r, cc.g, cc.b)
        local icon = g.first:getTex()
        local is = rowH - 4
        if icon then self:drawTextureScaledAspect(icon, x + 8, ry + 2, is, is, 1, 1, 1, 1) end
        local tx = x + 12 + is
        if g.favorite then
            local star = Theme.texture(Theme.tex.star)
            if star then self:drawTextureScaledAspect(star, tx, ry + (rowH - 12) / 2, 12, 12, 1, 1, 1, 1) end
            tx = tx + 15
        end
        local weight = weightText(g.weight)
        local ww = Theme.textWidth(weight) + 6
        local label = g.name
        if #g.items > 1 then label = label .. "  x" .. #g.items end
        if g.state then label = label .. "  (" .. g.state .. ")" end
        Theme.text(self, Theme.fit(label, x + w - ww - tx - 4), tx, ry + (rowH - self.fontH) / 2, g.state and C.accent or C.text)
        Theme.textRight(self, weight, x + w - 4, ry + (rowH - self.fontH) / 2, C.dim)
        self:hit("row", x, math.max(ry, y), w, math.min(ry + rowH, y + h) - math.max(ry, y), { side = side, group = g, starX = x + 12 + is })
    end
    self:clearStencilRect()
    if #s.rows == 0 then
        local text = self.search ~= "" and "Nothing matches the search" or "Nothing here"
        Theme.text(self, text, x + 8, y + 6, C.faint)
    end
end

function Panel:drawFooter(y)
    local g = self.hover
    local text = "Drag to a column or a container, Ctrl+click or double-click moves the stack, Alt+click equips or wears, right-click for every action"
    if g then
        local item = g.first
        local parts = { item:getDisplayName() }
        table.insert(parts, "weight " .. weightText(item:getUnequippedWeight()))
        local okM, max = pcall(item.getConditionMax, item)
        if okM and type(max) == "number" and max > 0 then
            table.insert(parts, "condition " .. math.floor(item:getCondition() * 100 / max) .. "%")
        end
        local okA, maxAmmo = pcall(item.getMaxAmmo, item)
        if okA and type(maxAmmo) == "number" and maxAmmo > 0 then
            table.insert(parts, "rounds " .. item:getCurrentAmmoCount() .. "/" .. maxAmmo)
        end
        text = table.concat(parts, "   ")
    end
    Theme.text(self, Theme.fit(text, self.width), 0, y, g and C.text or C.faint)
end

function Panel:render()
    self.hits = {}
    self.hover = nil
    local y = self:drawTopBar()
    y = self:drawTabs(y)
    local footerH = self.fontH + 6
    local bottom = self.height - footerH
    local colW = math.floor((self.width - PAD) / 2)
    self:drawColumn("near", 0, y, colW, bottom)
    self:drawColumn("you", colW + PAD, y, self.width - colW - PAD, bottom)
    self:drawFooter(bottom + 4)
    self:drawDrag()
    self:drawAmount()
end

function Panel:drawDrag()
    local d = self.drag
    if not d or not d.active then return end
    local mx, my = self:getMouseX(), self:getMouseY()
    local label = d.group.name .. (#d.items > 1 and ("  x" .. #d.items) or "")
    local w = Theme.textWidth(label) + 34
    self:drawRect(mx + 12, my + 6, w, self.rowH, 0.9, C.select.r, C.select.g, C.select.b)
    local icon = d.group.first:getTex()
    if icon then self:drawTextureScaledAspect(icon, mx + 14, my + 8, self.rowH - 4, self.rowH - 4, 1, 1, 1, 1) end
    Theme.text(self, label, mx + 18 + self.rowH, my + 6 + (self.rowH - self.fontH) / 2, C.text)
end

local AMOUNT_W, AMOUNT_H = 300, 110

function Panel:amountRect()
    return math.floor((self.width - AMOUNT_W) / 2), math.floor((self.height - AMOUNT_H) / 2), AMOUNT_W, AMOUNT_H
end

function Panel:drawAmount()
    local a = self.amount
    if not a then return end
    self.hits = {}
    local x, y, w, h = self:amountRect()
    self:drawRect(0, 0, self.width, self.height, 0.35, 0, 0, 0)
    Theme.panel(self, Theme.tex.inner, x, y, w, h, 0.97)
    self:drawRectBorder(x, y, w, h, 1, C.accent.r, C.accent.g, C.accent.b)
    Theme.text(self, Theme.fit(a.verb .. " how many " .. a.group.name .. "?", w - 20), x + 10, y + 8, C.text)
    local bx, by, bw = x + 10, y + 34, w - 20
    self:drawRect(bx, by, bw, 10, 1, C.row.r, C.row.g, C.row.b)
    self:drawRect(bx, by, math.floor(bw * a.n / a.max), 10, 1, C.accent.r, C.accent.g, C.accent.b)
    self:hit("amountBar", bx, by - 6, bw, 22, nil)
    Theme.text(self, a.n .. " of " .. a.max, bx, by + 16, C.dim)
    local ok = a.verb .. " " .. a.n
    local okW = Theme.textWidth(ok) + 20
    self:button("Cancel", x + w - 10 - okW - 8 - (Theme.textWidth("Cancel") + 20), y + h - self.fontH - 18, "amountCancel")
    self:button(ok, x + w - 10 - okW, y + h - self.fontH - 18, "amountOk", nil, true)
end

function Panel:openAmount(side, group)
    if #group.items < 2 then return end
    self.amount = { side = side, group = group, n = math.max(1, math.floor(#group.items / 2)), max = #group.items,
                    verb = side == "near" and "Take" or "Move" }
end

function Panel:amountClick(h, x)
    local a = self.amount
    if h and h.kind == "amountBar" then
        a.n = math.max(1, math.min(a.max, math.floor((x - h.x) / h.w * a.max + 0.5)))
    elseif h and h.kind == "amountOk" then
        local items = {}
        for i = 1, a.n do items[i] = a.group.items[i] end
        Moves.move(self.player, items, self:destinationFor(a.side))
        self.amount = nil
        self.lastRebuild = 0
    elseif h and h.kind == "amountCancel" then
        self.amount = nil
    end
end

function Panel:itemsOf(side, group, one)
    if one then return { group.items[1] } end
    local s = self.sides[side]
    if not s.selected[group.key] then return group.items end
    local out = {}
    for _, g in ipairs(s.rows) do
        if s.selected[g.key] then
            for _, item in ipairs(g.items) do table.insert(out, item) end
        end
    end
    return out
end

function Panel:moveGroup(side, group, one)
    local items = self:itemsOf(side, group, one)
    Moves.move(self.player, items, self:destinationFor(side))
    self.sides[side].selected = {}
    self.lastRebuild = 0
end

function Panel:onMouseDown(x, y)
    local h = self:hitAt(x, y)
    if self.amount then
        self:amountClick(h, x)
        return true
    end
    if not h then return true end
    if h.kind == "tab" then
        self.category = h.data
        for _, side in ipairs(SIDES) do self.sides[side].scroll = 0 end
        self:rebuild(false)
    elseif h.kind == "chip" then
        local s = self.sides[h.data.side]
        s.chip = h.data.index
        s.scroll = 0
        s.selected = {}
        self:rebuild(false)
    elseif h.kind == "sort" then
        self.sortIndex = self.sortIndex % #Model.sortModes + 1
        self:rebuild(false)
    elseif h.kind == "takeAll" then
        local e = self:entryOf("near")
        if e then Moves.takeAll(self.player, e.container)
        else
            for _, entry in ipairs(self.sides.near.entries) do
                if not entry.locked then Moves.takeAll(self.player, entry.container) end
            end
        end
        self.lastRebuild = 0
    elseif h.kind == "storeAll" then
        Moves.storeAll(self.player, self:destinationFor("you"))
        self.lastRebuild = 0
    elseif h.kind == "row" then
        local side, g = h.data.side, h.data.group
        local s = self.sides[side]
        if x >= h.data.starX - 2 and x < h.data.starX + 14 and g.favorite then
            Moves.toggleStar(g.items)
            self.lastRebuild = 0
        elseif isAltKeyDown and isAltKeyDown() then
            Moves.use(self.player, g.items[1])
        elseif isCtrlKeyDown() then
            self:moveGroup(side, g, false)
        elseif isShiftKeyDown() then
            s.selected[g.key] = not s.selected[g.key] or nil
        else
            self.drag = { side = side, group = g, items = self:itemsOf(side, g, false), x = x, y = y, active = false }
            if s.selected[g.key] then return true end
            s.selected = {}
            s.selected[g.key] = true
            for _, other in ipairs(SIDES) do
                if other ~= side then self.sides[other].selected = {} end
            end
        end
    end
    return true
end

local DRAG_START = 6

function Panel:onMouseMove(dx, dy)
    local d = self.drag
    if d and not d.active then
        local mx, my = self:getMouseX(), self:getMouseY()
        if math.abs(mx - d.x) + math.abs(my - d.y) >= DRAG_START then d.active = true end
    end
    return true
end

function Panel:onMouseMoveOutside(dx, dy)
    return self:onMouseMove(dx, dy)
end

function Panel:dropTarget(x, y, d)
    local h = self:hitAt(x, y)
    if h and h.kind == "chip" and h.data.container then return h.data.container, h.data.side end
    for _, side in ipairs(SIDES) do
        local r = self.sides[side].listRect
        if r and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
            if side ~= d.side then return self:destinationFor(d.side), side end
            return nil, side
        end
    end
    return nil, nil
end

function Panel:onMouseUp(x, y)
    local d = self.drag
    self.drag = nil
    if not d or not d.active then return true end
    local dest = self:dropTarget(x, y, d)
    if dest then
        local moving = {}
        for _, item in ipairs(d.items) do
            if item:getContainer() ~= dest then table.insert(moving, item) end
        end
        Moves.move(self.player, moving, dest)
        self.sides[d.side].selected = {}
        self.lastRebuild = 0
    end
    return true
end

function Panel:onMouseUpOutside(x, y)
    self.drag = nil
    return true
end

function Panel:onMouseDoubleClick(x, y)
    local h = self:hitAt(x, y)
    if h and h.kind == "row" then
        self:moveGroup(h.data.side, h.data.group, false)
        return true
    end
    return self:onMouseDown(x, y)
end

function Panel:onRightMouseDown(x, y)
    return true
end

function Panel:onRightMouseUp(x, y)
    local h = self:hitAt(x, y)
    if not h or h.kind ~= "row" then return true end
    local side, g = h.data.side, h.data.group
    local items = self:itemsOf(side, g, false)
    local verb = side == "near" and "Take" or "Move out"
    local extra = {
        { label = verb .. (#items > 1 and (" (" .. #items .. ")") or ""), run = function() self:moveGroup(side, g, false) end },
    }
    if #items > 1 then
        table.insert(extra, { label = verb .. " one", run = function() self:moveGroup(side, g, true) end })
    end
    if #g.items > 2 then
        table.insert(extra, { label = verb .. " some...", run = function() self:openAmount(side, g) end })
    end
    table.insert(extra, { label = g.favorite and "Unstar" or "Star", run = function()
        Moves.toggleStar(g.items)
        self.lastRebuild = 0
    end })
    Moves.menu(self, items, side == "you", x, y, extra)
    return true
end

function Panel:onMouseWheel(del)
    if self.amount then
        self.amount.n = math.max(1, math.min(self.amount.max, self.amount.n - del))
        return true
    end
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, side in ipairs(SIDES) do
        local r = self.sides[side].listRect
        if r and mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h then
            self.sides[side].scroll = self.sides[side].scroll + del * self.rowH * 3
            return true
        end
    end
    return true
end

UI.registerTab({
    id = "inventory",
    title = "Inventory",
    order = 10,
    icon = "media/ui/Sidebar/48/Inventory_On_48.png",
    replacesInventory = true,
    create = function(player, x, y, w, h) return Panel:new(x, y, w, h, player) end,
    layout = function(panel) panel:layout() end,
    onShow = function(panel, args) panel:onShow(args) end,
    refresh = function(panel) panel:refresh() end,
})
