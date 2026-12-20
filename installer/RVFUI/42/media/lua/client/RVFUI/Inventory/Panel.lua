require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Scroll"
require "RVFUI/Inventory/Model"
require "RVFUI/Inventory/Moves"
require "RVFUI/Inventory/Gear"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Model = UI.Inventory.Model
local Moves = UI.Inventory.Moves
local Gear = UI.Inventory.Gear
if UI.Inventory.Panel then return end

local Panel = ISPanel:derive("RVFUIInventory")
UI.Inventory.Panel = Panel

local PAD = 8
local SIDES = { "near", "you" }
local REBUILD_MS = 500
local BACKPACKS_MS = 1000
local FIGURE_FROM_W = 980
local TURN_STEP = 40
local FIGURE_ASPECT = 0.5

function Panel:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.background = false
    o.category = "all"
    o.search = ""
    o.sortIndex = 1
    o.view = "list"
    o.sides = {
        near = { scroll = 0, selected = {}, rows = {}, lines = {}, entries = {}, collapsed = {}, title = "Nearby" },
        you = { scroll = 0, selected = {}, rows = {}, lines = {}, entries = {}, collapsed = {}, title = "Your bags" },
    }
    o.counts = {}
    o.hits = {}
    o.gear = {}
    o.hotbarSlots = {}
    o.lastRebuild = 0
    o.lastBackpacks = 0
    o.fontH = Theme.fontHeight()
    o.rowH = math.max(o.fontH + 6, 22)
    return o
end

function Panel:fitFont()
    local fh = Theme.fontHeight()
    if fh == self.fontH then return end
    self.fontH = fh
    self.rowH = math.max(fh + 6, 22)
    for _, side in ipairs(SIDES) do
        if self.sides and self.sides[side] then self.sides[side].vis = nil end
    end
    if self.searchBox then
        self.searchBox.font = Theme.font()
        pcall(function() self.searchBox.javaObject:setFont(Theme.font()) end)
        self:placeControls()
    end
end

function Panel:ensureControls()
    if self.searchBox or not self.rvf then return end
    local box = ISTextEntryBox:new("", 0, 0, 200, self.fontH + 8)
    box.font = Theme.font()
    box.onTextChange = function()
        self.search = box:getInternalText() or ""
        self:rebuild(false)
    end
    self.rvf.addControl(box)
    box:setClearButton(true)
    self.searchBox = box
    local ok, avatar = pcall(function()
        local a = Gear.Avatar:new(self)
        self.rvf.addControl(a)
        a:show(self.player)
        return a
    end)
    if ok then self.avatar = avatar else UI.log("character view unavailable: " .. tostring(avatar)) end
    self:placeControls()
end

function Panel:placeControls()
    if not self.searchBox or not self.rvf then return end
    self.rvf.placeControl(self.searchBox, 0, 0, math.floor(self.width * 0.38), self.fontH + 8)
    self.avatarRect = nil
end

function Panel:layout()
    self:placeControls()
end

function Panel:showsFigure()
    return self.width >= FIGURE_FROM_W
end

function Panel:lootBagOpen()
    for _, e in ipairs(self.sides.you.entries) do
        if e.container == self.lootBag and not e.locked then return true end
    end
    return false
end

function Panel:destinationFor(fromSide)
    if fromSide == "near" then
        if self.lootBag and self:lootBagOpen() then return self.lootBag end
        return self.player:getInventory()
    end
    local near = self.sides.near
    for _, e in ipairs(near.entries) do
        if e.container == near.focus and not e.locked then return e.container end
    end
    local loot = getPlayerLoot(self.player:getPlayerNum())
    if loot and loot.inventory then return loot.inventory end
    return ISInventoryPage.GetFloorContainer(self.player:getPlayerNum())
end

local function filtering(self)
    return self.category ~= "all" or self.search ~= ""
end

function Panel:rebuildSide(side, refreshPages)
    local s = self.sides[side]
    s.entries = Model.containers(self.player, side, refreshPages)
    s.rows, s.lines, s.counts = {}, {}, {}
    for _, c in ipairs(Model.categories) do s.counts[c.id] = 0 end
    for _, entry in ipairs(s.entries) do
        local groups, counts = Model.collect(self.player, { entry })
        for id, n in pairs(counts) do s.counts[id] = (s.counts[id] or 0) + n end
        local rows = Model.filter(groups, self.category, self.search, Model.sortModes[self.sortIndex])
        if #rows > 0 or not filtering(self) then
            local open = not s.collapsed[entry.container]
            table.insert(s.lines, { head = true, entry = entry, count = #rows, open = open })
            for _, g in ipairs(rows) do
                g.tags, g.condition, g.fill = Model.badges(self.player, g.first)
                table.insert(s.rows, g)
                if open then table.insert(s.lines, { group = g, entry = entry }) end
            end
        end
    end
    local keep = {}
    for _, g in ipairs(s.rows) do
        if s.selected[g.key] then keep[g.key] = true end
    end
    s.selected = keep
end

function Panel:rebuild(refreshPages)
    if not self.player then return end
    for _, side in ipairs(SIDES) do self:rebuildSide(side, refreshPages) end
    self.counts = {}
    for _, c in ipairs(Model.categories) do
        self.counts[c.id] = (self.sides.near.counts[c.id] or 0) + (self.sides.you.counts[c.id] or 0)
    end
    self.gear, self.layers = Gear.read(self.player)
    self.hotbarSlots, self.hotbar = Gear.hotbar(self.player)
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

function Panel:scrollTo(side, container)
    local s = self.sides[side]
    local r = s.listRect
    for _, v in ipairs(self:visual(side, r and r.w or self.width / 2)) do
        if v.line and v.line.head and v.entry.container == container then
            s.scroll = v.top
            return
        end
    end
end

function Panel:onShow(args)
    self:ensureControls()
    self:rebuild(true)
    self.lastBackpacks = getTimestampMs()
    local wanted = args and args.containers and args.containers[1]
    if wanted then
        wanted = wanted.container or wanted
        self.sides.near.focus = wanted
        self:scrollTo("near", wanted)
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

function Panel:hitIsUnderMouse(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end

function Panel:dragging()
    return self.drag ~= nil and self.drag.active
end

function Panel:dropGlow(x, y, w, h)
    if self:dragging() and self:hitIsUnderMouse(x, y, w, h) then
        self:drawRectBorder(x, y, w, h, 1, C.accent.r, C.accent.g, C.accent.b)
    end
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

function Panel:drawTopBar()
    local h = self.fontH + 8
    local x = self.width
    local labels = {
        { "Put loose in", "storeAll" },
        { "Take all", "takeAll" },
        { Model.sortTitles[Model.sortModes[self.sortIndex]], "sort" },
        { self.view == "grid" and "View: grid" or "View: list", "view" },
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

local function weightText(v)
    return string.format("%.1f", v or 0)
end

function Panel:containerTitle(container)
    if not container then return "the floor" end
    for _, side in ipairs(SIDES) do
        for _, e in ipairs(self.sides[side].entries) do
            if e.container == container then return e.main and "your inventory" or e.title end
        end
    end
    if container:getType() == "floor" then return "the floor" end
    return container:getType()
end

function Panel:drawContext(y)
    local near = self.sides.near
    local open = 0
    for _, e in ipairs(near.entries) do
        if not e.locked then open = open + 1 end
    end
    local looking = near.focus or (near.entries[1] and near.entries[1].container)
    local parts = {
        "Looking at " .. self:containerTitle(looking),
        open .. (open == 1 and " container" or " containers") .. " in reach",
        "carrying " .. weightText(self.player:getInventoryWeight()) .. " / " .. weightText(self.player:getMaxWeight()),
        "you take into " .. self:containerTitle(self:destinationFor("near")),
        "loose items go into " .. self:containerTitle(self:destinationFor("you")),
    }
    Theme.text(self, Theme.fit(table.concat(parts, "   |   "), self.width), 0, y, C.dim)
    return y + self.fontH + 8
end

function Panel:weightBar(x, y, w, used, cap)
    if not cap or cap <= 0 then return end
    local bar = used > cap and C.warn or C.accent
    self:drawRect(x, y, w, 5, 0.8, C.row.r, C.row.g, C.row.b)
    self:drawRect(x, y, math.floor(w * math.min(1, used / cap)), 5, 1, bar.r, bar.g, bar.b)
end

function Panel:drawSide(side, x, y, w, bottom, withWeight)
    local s = self.sides[side]
    Theme.panel(self, Theme.tex.inner, x, y, w, bottom - y, 0.97)
    local ix, iw = x + PAD, w - PAD * 2
    local cy = y + PAD
    local mh = Theme.fontHeight(Theme.titleFont())
    Theme.text(self, s.title, ix, cy, C.text, 1, Theme.titleFont())
    local used, cap = self.player:getInventoryWeight(), self.player:getMaxWeight()
    local right = withWeight and (weightText(used) .. " / " .. weightText(cap)) or (#s.entries .. (side == "near" and " containers" or " bags, all open"))
    Theme.textRight(self, right, ix + iw, cy + mh - self.fontH, C.dim)
    cy = cy + mh + 4
    if withWeight then self:weightBar(ix, cy, iw, used, cap) end
    cy = cy + 10
    local barH = self:selectionCount(side) > 0 and (self.fontH + 16) or 0
    self:drawLines(side, ix, cy, iw, bottom - PAD - cy - barH)
    if barH > 0 then self:drawActionBar(side, ix, bottom - PAD - barH + 4, iw, barH - 4) end
end

function Panel:selectionCount(side)
    local n = 0
    for _ in pairs(self.sides[side].selected) do n = n + 1 end
    return n
end

function Panel:selectedItems(side)
    local s = self.sides[side]
    local out = {}
    for _, g in ipairs(s.rows) do
        if s.selected[g.key] then
            for _, item in ipairs(g.items) do table.insert(out, item) end
        end
    end
    return out
end

function Panel:drawActionBar(side, x, y, w, h)
    local items = self:selectedItems(side)
    local weight = 0
    for _, item in ipairs(items) do weight = weight + item:getUnequippedWeight() end
    self:drawRect(x, y, w, h, 0.95, C.select.r, C.select.g, C.select.b)
    self:drawRectBorder(x, y, w, h, 0.9, C.accent.r, C.accent.g, C.accent.b)
    local by = y + (h - self.fontH - 8) / 2
    local labels = {
        { side == "near" and "Take" or "Move out", "selMove" },
        { "Drop", "selDrop" },
        { "Star", "selStar" },
        { "x", "selClear" },
    }
    local bx = x + w - 4
    for i = #labels, 1, -1 do
        bx = bx - (Theme.textWidth(labels[i][1]) + 20)
        self:button(labels[i][1], bx, by, labels[i][2], side, i == 1)
        bx = bx - 4
    end
    local text = #items .. (#items == 1 and " item" or " items") .. "  " .. weightText(weight)
    Theme.text(self, Theme.fit(text, bx - x - 8), x + 8, y + (h - self.fontH) / 2, C.text)
end

function Panel:selectAll(side)
    local s = self.sides[side]
    s.selected = {}
    for _, g in ipairs(s.rows) do s.selected[g.key] = true end
    for _, other in ipairs(SIDES) do
        if other ~= side then self.sides[other].selected = {} end
    end
end

function Panel:sideUnderMouse()
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, side in ipairs(SIDES) do
        local r = self.sides[side].listRect
        if r and mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h then return side end
    end
    return nil
end

function Panel:lassoSelect()
    local l = self.lasso
    local s = self.sides[l.side]
    local r = s.listRect
    local top, bottom = math.min(l.y0, l.y1), math.max(l.y0, l.y1)
    local picked = {}
    for k in pairs(l.base) do picked[k] = true end
    local left, right = math.min(l.x0, l.x1), math.max(l.x0, l.x1)
    for _, v in ipairs(self:visual(l.side, r.w)) do
        local ry = r.y + v.top - s.scroll
        if ry + v.h > top and ry < bottom then
            if v.line and not v.line.head then
                picked[v.line.group.key] = true
            elseif v.tiles then
                for j, g in ipairs(v.tiles) do
                    local tx, _, size = self:tileRect(v, j, r.x)
                    if tx + size > left and tx < right then picked[g.key] = true end
                end
            end
        end
    end
    s.selected = picked
end

function Panel:startLasso(side, x, y, keep)
    local base = {}
    if keep then
        for k in pairs(self.sides[side].selected) do base[k] = true end
    end
    for _, other in ipairs(SIDES) do
        if other ~= side then self.sides[other].selected = {} end
    end
    self.lasso = { side = side, x0 = x, y0 = y, x1 = x, y1 = y, base = base }
    self:lassoSelect()
end

function Panel:drawLasso(side)
    local l = self.lasso
    if not l or l.side ~= side then return end
    local r = self.sides[side].listRect
    local x0 = math.max(r.x, math.min(l.x0, l.x1))
    local x1 = math.min(r.x + r.w, math.max(l.x0, l.x1))
    local y0 = math.max(r.y, math.min(l.y0, l.y1))
    local y1 = math.min(r.y + r.h, math.max(l.y0, l.y1))
    if x1 <= x0 or y1 <= y0 then return end
    self:drawRect(x0, y0, x1 - x0, y1 - y0, 0.15, C.accent.r, C.accent.g, C.accent.b)
    self:drawRectBorder(x0, y0, x1 - x0, y1 - y0, 0.9, C.accent.r, C.accent.g, C.accent.b)
end

function Panel:drawHead(side, line, x, y, w)
    local e = line.entry
    local rowH = self.rowH
    self:drawRect(x, y + 1, w, rowH - 2, 0.95, C.row.r, C.row.g, C.row.b)
    local indent = (e.depth or 0) * 12
    Theme.text(self, line.open and "-" or "+", x + 6 + indent, y + (rowH - self.fontH) / 2, C.dim)
    local title = e.main and "On you" or e.title
    local used, cap = Model.weightLine(self.player, side, e)
    local right = e.locked and "locked" or (cap and cap > 0 and (weightText(used) .. " / " .. weightText(cap)) or "")
    if not line.open and line.count > 0 then right = line.count .. " stacks  " .. right end
    if e.container == self.lootBag then right = "loot bag   " .. right end
    local rw = Theme.textWidth(right) + 8
    Theme.text(self, Theme.fit(title, w - rw - 24 - indent), x + 20 + indent, y + (rowH - self.fontH) / 2, e.locked and C.faint or C.text)
    Theme.textRight(self, right, x + w - 6, y + (rowH - self.fontH) / 2, C.dim)
    if e.container == self.sides[side].focus then
        self:drawRect(x, y + rowH - 3, w, 2, 0.8, C.accent.r, C.accent.g, C.accent.b)
    end
end

function Panel:drawRow(side, line, x, y, w, mx, my, top, h)
    local s = self.sides[side]
    local g = line.group
    local rowH = self.rowH
    local over = mx >= x and mx < x + w and my >= y and my < y + rowH and my >= top and my < top + h
    if over then self.hover = g end
    if s.selected[g.key] then
        self:drawRect(x, y, w, rowH - 1, 0.9, C.select.r, C.select.g, C.select.b)
    elseif over then
        self:drawRect(x, y, w, rowH - 1, 0.6, C.row.r, C.row.g, C.row.b)
    end
    local cc = Theme.category[g.category] or C.dim
    local indent = ((line.entry.depth or 0) + 1) * 6
    self:drawRect(x + indent, y + 2, 4, rowH - 5, 1, cc.r, cc.g, cc.b)
    local icon = g.first:getTex()
    local is = rowH - 4
    if icon then self:drawTextureScaledAspect(icon, x + indent + 8, y + 2, is, is, 1, 1, 1, 1) end
    local tx = x + indent + 12 + is
    local starX = tx
    if g.favorite then
        local star = Theme.texture(Theme.tex.star)
        if star then self:drawTextureScaledAspect(star, tx, y + (rowH - 12) / 2, 12, 12, 1, 1, 1, 1) end
        tx = tx + 15
    end
    local weight = weightText(g.weight)
    local ww = Theme.textWidth(weight) + 6
    local right = self:drawBadges(g, x + w - ww - 4, y, tx + 80)
    local label = g.name
    if #g.items > 1 then label = label .. "  x" .. #g.items end
    if g.state then label = label .. "  (" .. g.state .. ")" end
    Theme.text(self, Theme.fit(label, right - tx - 4), tx, y + (rowH - self.fontH) / 2, g.state and C.accent or C.text)
    Theme.textRight(self, weight, x + w - 4, y + (rowH - self.fontH) / 2, C.dim)
    return starX
end

local BAR_W = 28

function Panel:meter(x, y, f, c)
    self:drawRect(x, y, BAR_W, 4, 0.9, C.faint.r, C.faint.g, C.faint.b)
    self:drawRect(x, y, math.max(1, math.floor(BAR_W * math.min(1, f))), 4, 1, c.r, c.g, c.b)
end

function Panel:drawBadges(g, right, y, limit)
    local rowH = self.rowH
    local tags = g.tags or {}
    for i = #tags, 1, -1 do
        local t = tags[i]
        local w = Theme.textWidth(t.text) + 8
        if right - w < limit then return right end
        right = right - w
        local c = t.kind == "warn" and C.warn or (Theme.category[t.kind] or C.dim)
        self:drawRect(right, y + 3, w, rowH - 7, 0.35, c.r, c.g, c.b)
        Theme.text(self, t.text, right + 4, y + (rowH - self.fontH) / 2, C.text)
        right = right - 4
    end
    if g.fill and right - BAR_W >= limit then
        right = right - BAR_W
        self:meter(right, y + (rowH - 4) / 2, g.fill, Theme.color.water)
        right = right - 6
    end
    if g.condition and right - BAR_W >= limit then
        right = right - BAR_W
        self:meter(right, y + (rowH - 4) / 2, g.condition, g.condition < 0.35 and C.warn or C.good)
        right = right - 6
    end
    return right
end

local TILE_GAP = 4

function Panel:tileSize()
    return self.rowH * 2 + 8
end

function Panel:visual(side, w)
    local s = self.sides[side]
    if s.vis and s.visLines == s.lines and s.visW == w and s.visView == self.view then return s.vis end
    local vis, top = {}, 0
    local rowH = self.rowH
    local tile = self:tileSize()
    local perRow = math.max(1, math.floor((w + TILE_GAP) / (tile + TILE_GAP)))
    local open
    for _, line in ipairs(s.lines) do
        if line.head or self.view ~= "grid" then
            open = nil
            table.insert(vis, { line = line, entry = line.entry, top = top, h = rowH })
            top = top + rowH
        else
            if not open or #open.tiles >= perRow then
                open = { tiles = {}, entry = line.entry, top = top + 2, h = tile + TILE_GAP }
                table.insert(vis, open)
                top = top + open.h
            end
            table.insert(open.tiles, line.group)
        end
    end
    s.vis, s.visLines, s.visW, s.visView, s.visH = vis, s.lines, w, self.view, top
    return vis
end

function Panel:tileRect(v, j, x)
    local tile = self:tileSize()
    return x + (j - 1) * (tile + TILE_GAP), v.top, tile, tile
end

function Panel:drawTile(side, g, x, y, size, mx, my, clip)
    local s = self.sides[side]
    local over = mx >= x and mx < x + size and my >= y and my < y + size and my >= clip.y and my < clip.y + clip.h
    if over then self.hover = g end
    local bg = s.selected[g.key] and C.select or C.row
    self:drawRect(x, y, size, size, over and 1 or 0.9, bg.r, bg.g, bg.b)
    local cc = Theme.category[g.category] or C.dim
    self:drawRect(x, y + size - 3, size, 3, 1, cc.r, cc.g, cc.b)
    local icon = g.first:getTex()
    if icon then self:drawTextureScaledAspect(icon, x + 8, y + 6, size - 16, size - 16, 1, 1, 1, 1) end
    if #g.items > 1 then Theme.textRight(self, "x" .. #g.items, x + size - 3, y + size - self.fontH - 3, C.text) end
    local tag = g.tags and g.tags[1]
    if tag then
        local c = tag.kind == "warn" and C.warn or (Theme.category[tag.kind] or C.dim)
        self:drawRect(x + 2, y + 2, Theme.textWidth(tag.text) + 6, self.fontH, 0.8, c.r, c.g, c.b)
        Theme.text(self, tag.text, x + 5, y + 2, C.text)
    end
    if g.condition then self:meter(x + 4, y + size - 8, g.condition, g.condition < 0.35 and C.warn or C.good) end
    if g.favorite then
        local star = Theme.texture(Theme.tex.star)
        if star then self:drawTextureScaledAspect(star, x + size - 14, y + 2, 12, 12, 1, 1, 1, 1) end
    end
end

function Panel:drawLines(side, x, y, w, h)
    local s = self.sides[side]
    local vis = self:visual(side, w)
    s.scroll = math.max(0, math.min(s.scroll, s.visH - h))
    s.listRect = { x = x, y = y, w = w, h = h }
    self:setStencilRect(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, v in ipairs(vis) do
        local ry = y + v.top - s.scroll
        if ry + v.h > y and ry < y + h then
            local top, bottom = math.max(ry, y), math.min(ry + v.h, y + h)
            local line = v.line
            if line and line.head then
                self:drawHead(side, line, x, ry, w)
                self:hit("head", x, top, w, bottom - top, { side = side, entry = line.entry })
            elseif line then
                local starX = self:drawRow(side, line, x, ry, w, mx, my, y, h)
                self:hit("row", x, top, w, bottom - top, { side = side, group = line.group, entry = line.entry, starX = starX })
            else
                for j, g in ipairs(v.tiles) do
                    local tx, _, size = self:tileRect(v, j, x)
                    self:drawTile(side, g, tx, ry, size, mx, my, s.listRect)
                    local tTop, tBottom = math.max(ry, y), math.min(ry + size, y + h)
                    if tBottom > tTop then
                        self:hit("row", tx, tTop, size, tBottom - tTop, { side = side, group = g, entry = v.entry, starX = -100 })
                    end
                end
            end
        end
    end
    self:clearStencilRect()
    s.bar = { x = x + w + 1, y = y, h = h, content = s.visH, scroll = s.scroll }
    UI.Scroll.draw(self, s.bar, self.barGrab ~= nil and self.barGrab.side == side)
    self:drawLasso(side)
    local target = self:dragging() and self:hitAt(mx, my)
    if target and (target.kind == "head" or target.kind == "row") and target.data.side == side and not target.data.entry.locked then
        self:outlineSection(side, target.data.entry, x, y, w, h)
    end
    if #s.lines == 0 then
        local text = self.search ~= "" and "Nothing matches the search" or "Nothing here"
        Theme.text(self, text, x + 8, y + 6, C.faint)
    end
end

function Panel:outlineSection(side, entry, x, y, w, h)
    local s = self.sides[side]
    local from, to
    for _, v in ipairs(s.vis or {}) do
        if v.entry == entry then
            from = from or v.top
            to = v.top + v.h
        end
    end
    if not from then return end
    local top = math.max(y, y + from - s.scroll)
    local bottom = math.min(y + h, y + to - s.scroll)
    if bottom > top then self:drawRectBorder(x, top, w, bottom - top, 1, C.accent.r, C.accent.g, C.accent.b) end
end

function Panel:gearNote(slot, item)
    local layers = self.layers and self.layers[slot.id] or {}
    if #layers > 1 then return "+" .. (#layers - 1) end
    if slot.held and item then
        if slot.held == "secondary" and item == self.player:getPrimaryHandItem() then return "both hands" end
        local info = UI.Hotbar and UI.Hotbar.weaponInfo(item)
        if info then return info.jammed and "jammed" or info.rounds end
    end
    return nil
end

function Panel:drawGearSlot(slot, x, y, w, h)
    local item = self.gear[slot.id]
    local over = self:hitIsUnderMouse(x, y, w, h)
    if over then self.hoverGear = slot end
    self:drawRect(x, y, w, h, over and 1 or 0.9, C.row.r, C.row.g, C.row.b)
    self:drawRectBorder(x, y, w, h, 0.5, C.faint.r, C.faint.g, C.faint.b)
    Theme.text(self, slot.title, x + 6, y + 3, C.faint)
    local note = self:gearNote(slot, item)
    if note then Theme.textRight(self, note, x + w - 5, y + 3, C.accent) end
    local name = item and item:getDisplayName() or "-"
    Theme.text(self, Theme.fit(name, w - 10), x + 6, y + 3 + self.fontH, item and C.text or C.faint)
    self:dropGlow(x, y, w, h)
    self:hit("gear", x, y, w, h, { slot = slot, item = item })
end

function Panel:placeAvatar(x, y, w, h)
    local a = self.avatar
    if not a then return end
    a:setVisible(self.amount == nil)
    local key = x .. "," .. y .. "," .. w .. "," .. h
    if self.avatarRect == key then return end
    self.avatarRect = key
    self.rvf.placeControl(a, x, y, w, h)
end

function Panel:drawHotbar(x, y, w)
    Theme.text(self, "Hotbar: drop an item on a slot to attach it", x, y, C.faint)
    y = y + self.fontH + 4
    local n = #self.hotbarSlots
    if n == 0 then
        Theme.text(self, "Wear a belt, holster or sling to get slots", x, y + 4, C.faint)
        return
    end
    local gap = 4
    local sw = math.min(math.floor(90 * Theme.scale()), math.floor((w - gap * (n - 1)) / n))
    local sh = self.fontH * 2 + 8
    for i, s in ipairs(self.hotbarSlots) do
        local sx = x + (i - 1) * (sw + gap)
        local c = s.inHand and C.select or C.row
        local fits = self:dragging() and Gear.fitting(self.hotbar, s.number, self.drag.items) ~= nil
        self:drawRect(sx, y, sw, sh, (self:dragging() and not fits) and 0.4 or 0.9, c.r, c.g, c.b)
        local edge = fits and C.good or C.faint
        self:drawRectBorder(sx, y, sw, sh, fits and 1 or 0.5, edge.r, edge.g, edge.b)
        Theme.text(self, Theme.fit(s.number .. " " .. s.title, sw - 8), sx + 4, y + 3, C.faint)
        Theme.text(self, Theme.fit(s.item and s.name or "Empty", sw - 8), sx + 4, y + 3 + self.fontH, s.item and C.text or C.faint)
        self:dropGlow(sx, y, sw, sh)
        self:hit("hot", sx, y, sw, sh, { index = s.number, item = s.item })
    end
end

function Panel:drawFigure(x, y, w, bottom)
    Theme.panel(self, Theme.tex.inner, x, y, w, bottom - y, 0.97)
    local ix, iw = x + PAD, w - PAD * 2
    local cy = y + PAD
    local mh = Theme.fontHeight(Theme.titleFont())
    Theme.text(self, "You", ix, cy, C.text, 1, Theme.titleFont())
    local used, cap = self.player:getInventoryWeight(), self.player:getMaxWeight()
    Theme.textRight(self, weightText(used) .. " / " .. weightText(cap), ix + iw, cy + mh - self.fontH, C.dim)
    cy = cy + mh + 4
    self:weightBar(ix, cy, iw, used, cap)
    cy = cy + 12
    local hotH = self.fontH * 3 + 16
    local areaBottom = bottom - PAD - hotH
    local slotW = math.floor(math.min(110 * Theme.scale(), iw * 0.24))
    local slotH = self.fontH * 2 + 8
    local rows = { 0, 0 }
    for _, slot in ipairs(Gear.slots) do
        local col = slot.column
        local sx = col == 1 and ix or ix + iw - slotW
        self:drawGearSlot(slot, sx, cy + rows[col] * (slotH + 6), slotW, slotH)
        rows[col] = rows[col] + 1
    end
    local ax, aw = ix + slotW + 6, iw - (slotW + 6) * 2
    local ah = areaBottom - cy - self.fontH - 6
    self:hit("figure", ax, cy, aw, ah, nil)
    self:dropGlow(ax, cy, aw, ah)
    local mh = math.min(ah, math.floor(aw / FIGURE_ASPECT))
    self:placeAvatar(ax, cy + math.floor((ah - mh) / 2), aw, mh)
    Theme.text(self, Theme.fit("Drag to turn, drop clothing to wear it", aw), ax, areaBottom - self.fontH - 2, C.faint)
    self:drawHotbar(ix, areaBottom + 4, iw)
end

function Panel:gearLine(slot)
    local names = {}
    for _, item in ipairs(self.layers and self.layers[slot.id] or {}) do table.insert(names, item:getDisplayName()) end
    if #names == 0 then return slot.title .. ": nothing. Drop an item here to put it on" end
    return slot.title .. ": " .. table.concat(names, ", ") .. "   (drag it to a bag to take it off)"
end

function Panel:drawFooter(y)
    local g = self.hover
    if not g and self.hoverGear then
        Theme.text(self, Theme.fit(self:gearLine(self.hoverGear), self.width), 0, y, C.text)
        return
    end
    local text = "Drag from empty space to pick many, Shift+click adds one, Ctrl+A all  |  Ctrl+drag: how many  |  R take all  T put loose away  Q stack into nearby  . loot bag  |  Alt+click equips"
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
        local compare = Model.compare(self.player, item)
        if compare then table.insert(parts, compare) end
        text = table.concat(parts, "   ")
    end
    Theme.text(self, Theme.fit(text, self.width), 0, y, g and C.text or C.faint)
end

function Panel:prerender()
    self:fitFont()
    self.hits = {}
    self.hover = nil
    self.hoverGear = nil
    local y = self:drawTopBar()
    y = self:drawTabs(y)
    y = self:drawContext(y)
    local footerH = self.fontH + 6
    local bottom = self.height - footerH
    if self:showsFigure() then
        local sc = Theme.scale()
        local figW = math.floor(math.max(340 * sc, math.min(620 * sc, self.width * 0.34)))
        local colW = math.floor((self.width - figW - PAD * 2) / 2)
        self:drawSide("near", 0, y, colW, bottom)
        self:drawFigure(colW + PAD, y, figW, bottom)
        self:drawSide("you", colW + figW + PAD * 2, y, self.width - colW - figW - PAD * 2, bottom)
    else
        if self.avatar then self.avatar:setVisible(false) end
        local colW = math.floor((self.width - PAD) / 2)
        self:drawSide("near", 0, y, colW, bottom)
        self:drawSide("you", colW + PAD, y, self.width - colW - PAD, bottom, true)
    end
    self:drawFooter(bottom + 4)
    self:drawDrag()
    self:drawAmount()
end

function Panel:drawDrag()
    local d = self.drag
    if not d or not d.active then return end
    local mx, my = self:getMouseX(), self:getMouseY()
    local label = d.group.name
    local groups = d.groups or 1
    if groups > 1 then label = label .. "  + " .. (groups - 1) .. " more" end
    local count = tostring(#d.items)
    local cw = #d.items > 1 and (Theme.textWidth(count) + 12) or 0
    local w = Theme.textWidth(label) + 34 + cw
    self:drawRect(mx + 12, my + 6, w, self.rowH, 0.9, C.select.r, C.select.g, C.select.b)
    local icon = d.group.first:getTex()
    if icon then self:drawTextureScaledAspect(icon, mx + 14, my + 8, self.rowH - 4, self.rowH - 4, 1, 1, 1, 1) end
    Theme.text(self, label, mx + 18 + self.rowH, my + 6 + (self.rowH - self.fontH) / 2, C.text)
    if cw > 0 then
        local cx = mx + 12 + w - cw - 4
        self:drawRect(cx, my + 9, cw, self.rowH - 6, 1, C.accent.r, C.accent.g, C.accent.b)
        Theme.text(self, count, cx + 6, my + 6 + (self.rowH - self.fontH) / 2, C.panel)
    end
end

local AMOUNT_W = 300

function Panel:amountRect()
    local w = math.min(self.width - 20, math.floor(AMOUNT_W * Theme.scale()))
    local h = self.fontH * 3 + 76
    return math.floor((self.width - w) / 2), math.floor((self.height - h) / 2), w, h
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
    local bx, by, bw = x + 10, y + 20 + self.fontH, w - 20
    self:drawRect(bx, by, bw, 10, 1, C.row.r, C.row.g, C.row.b)
    self:drawRect(bx, by, math.floor(bw * a.n / a.max), 10, 1, C.accent.r, C.accent.g, C.accent.b)
    self:hit("amountBar", bx, by - 6, bw, 22, nil)
    Theme.text(self, a.n .. " of " .. a.max, bx, by + 16, C.dim)
    local ok = a.verb .. " " .. a.n
    local okW = Theme.textWidth(ok) + 20
    self:button("Cancel", x + w - 10 - okW - 8 - (Theme.textWidth("Cancel") + 20), y + h - self.fontH - 18, "amountCancel")
    self:button(ok, x + w - 10 - okW, y + h - self.fontH - 18, "amountOk", nil, true)
end

function Panel:moveSome(side, group, dest, n)
    local items = {}
    for i = 1, math.min(n, #group.items) do items[i] = group.items[i] end
    Moves.move(self.player, items, dest or self:destinationFor(side))
    self.lastRebuild = 0
end

function Panel:openAmount(side, group, dest)
    if #group.items < 2 then return end
    local verb = side == "near" and "Take" or "Move"
    local half = math.max(1, math.floor(#group.items / 2))
    if self.rvf and self.rvf.openAmount then
        self.rvf.openAmount(self:getMouseX(), self:getMouseY(), { title = verb .. " how many " .. group.name .. "?",
            max = #group.items, initial = half, onConfirm = function(n) self:moveSome(side, group, dest, n) end })
        return
    end
    self.amount = { side = side, group = group, n = half, max = #group.items, verb = verb, dest = dest }
end

function Panel:confirmAmount()
    local a = self.amount
    self.amount = nil
    if a then self:moveSome(a.side, a.group, a.dest, a.n) end
end

function Panel:amountClick(h, x)
    local a = self.amount
    if h and h.kind == "amountBar" then
        a.n = math.max(1, math.min(a.max, math.floor((x - h.x) / h.w * a.max + 0.5)))
    elseif h and h.kind == "amountOk" then
        self:confirmAmount()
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

function Panel:takeAll()
    local focus = self.sides.near.focus
    for _, entry in ipairs(self.sides.near.entries) do
        if not entry.locked and (focus == nil or entry.container == focus) then Moves.takeAll(self.player, entry.container) end
    end
    self.lastRebuild = 0
end

function Panel:storeAll()
    Moves.storeAll(self.player, self:destinationFor("you"))
    self.lastRebuild = 0
end

function Panel:stackNearby()
    Moves.stackInto(self.player, self.sides.near.entries)
    self.lastRebuild = 0
end

function Panel:markLootBag()
    local h = self:hitAt(self:getMouseX(), self:getMouseY())
    local entry = h and (h.kind == "head" or h.kind == "row") and h.data.side == "you" and h.data.entry
    if not entry or entry.main or entry.container == self.lootBag then
        self.lootBag = nil
    else
        self.lootBag = entry.container
    end
end

local KEY_ACTIONS = {
    KEY_R = Panel.takeAll,
    KEY_T = Panel.storeAll,
    KEY_Q = Panel.stackNearby,
    KEY_PERIOD = Panel.markLootBag,
}

local function actionFor(key)
    for name, fn in pairs(KEY_ACTIONS) do
        if Keyboard[name] == key then return fn end
    end
    return nil
end

function Panel:typing()
    local box = self.searchBox
    if not box or not box.isFocused then return false end
    local ok, focused = pcall(box.isFocused, box)
    return ok and focused == true
end

function Panel:consumesKey(key)
    if self.amount then return key == Keyboard.KEY_ESCAPE or key == Keyboard.KEY_RETURN end
    if self:typing() then return false end
    if key == Keyboard.KEY_A then return isCtrlKeyDown() end
    return actionFor(key) ~= nil
end

function Panel:keyPressed(key)
    if not self:consumesKey(key) then return false end
    if self.amount then
        if key == Keyboard.KEY_RETURN then self:confirmAmount() else self.amount = nil end
        return true
    end
    if key == Keyboard.KEY_A then
        self:selectAll(self:sideUnderMouse() or "you")
        return true
    end
    actionFor(key)(self)
    return true
end

function Panel:moveItems(side, items, dest)
    Moves.move(self.player, items, dest)
    self.sides[side].selected = {}
    self.lastRebuild = 0
end

function Panel:moveGroup(side, group, one)
    local items = self:itemsOf(side, group, one)
    Moves.move(self.player, items, self:destinationFor(side))
    self.sides[side].selected = {}
    self.lastRebuild = 0
end

local function single(item)
    return { key = "single", name = item:getName(), first = item, items = { item } }
end

function Panel:startDrag(side, group, items, x, y)
    local groups = 1
    local s = self.sides[side]
    if s and s.selected[group.key] then groups = math.max(1, self:selectionCount(side)) end
    self.drag = { side = side, group = group, items = items, x = x, y = y, active = false, groups = groups }
end

function Panel:clickRow(h, x, y)
    local side, g = h.data.side, h.data.group
    local s = self.sides[side]
    if x >= h.data.starX - 2 and x < h.data.starX + 14 and g.favorite then
        Moves.toggleStar(g.items)
        self.lastRebuild = 0
    elseif isAltKeyDown and isAltKeyDown() then
        Moves.use(self.player, g.items[1])
    elseif isCtrlKeyDown() then
        self:startDrag(side, g, g.items, x, y)
        self.drag.split = true
    elseif isShiftKeyDown() then
        self.pendingShift = { side = side, key = g.key, x = x, y = y }
    else
        self:startDrag(side, g, self:itemsOf(side, g, false), x, y)
        if s.selected[g.key] then return end
        s.selected = {}
        s.selected[g.key] = true
        for _, other in ipairs(SIDES) do
            if other ~= side then self.sides[other].selected = {} end
        end
    end
end

function Panel:onMouseDown(x, y)
    local h = self:hitAt(x, y)
    if self.amount then
        self:amountClick(h, x)
        return true
    end
    for _, side in ipairs(SIDES) do
        local grab = UI.Scroll.press(self.sides[side].bar, x, y)
        if grab then
            grab.side = side
            self.sides[side].scroll, self.barGrab = grab.scroll, grab
            return true
        end
    end
    if not h then
        local side = self:sideUnderMouse()
        if side then
            self.pendingLasso = { side = side, x = x, y = y }
        else
            for _, sd in ipairs(SIDES) do self.sides[sd].selected = {} end
        end
        return true
    end
    if h.kind == "selMove" then
        self:moveItems(h.data, self:selectedItems(h.data), self:destinationFor(h.data))
    elseif h.kind == "selDrop" then
        self:moveItems(h.data, self:selectedItems(h.data), ISInventoryPage.GetFloorContainer(self.player:getPlayerNum()))
    elseif h.kind == "selStar" then
        Moves.toggleStar(self:selectedItems(h.data))
        self.lastRebuild = 0
    elseif h.kind == "selClear" then
        self.sides[h.data].selected = {}
    elseif h.kind == "tab" then
        self.category = h.data
        for _, side in ipairs(SIDES) do self.sides[side].scroll = 0 end
        self:rebuild(false)
    elseif h.kind == "head" then
        local s = self.sides[h.data.side]
        local c = h.data.entry.container
        s.collapsed[c] = not s.collapsed[c] or nil
        self:rebuild(false)
    elseif h.kind == "view" then
        self.view = self.view == "grid" and "list" or "grid"
    elseif h.kind == "sort" then
        self.sortIndex = UI.floorMod(self.sortIndex, #Model.sortModes) + 1
        self:rebuild(false)
    elseif h.kind == "takeAll" then
        self:takeAll()
    elseif h.kind == "storeAll" then
        self:storeAll()
    elseif h.kind == "row" then
        self:clickRow(h, x, y)
    elseif (h.kind == "gear" or h.kind == "hot") and h.data.item then
        self:startDrag("you", single(h.data.item), { h.data.item }, x, y)
    elseif h.kind == "figure" then
        self.turning = { x = x }
    end
    return true
end

local DRAG_START = 6

function Panel:onMouseMove(dx, dy)
    local mx, my = self:getMouseX(), self:getMouseY()
    if self.barGrab then
        self.sides[self.barGrab.side].scroll = UI.Scroll.drag(self.barGrab, my)
        return true
    end
    local d = self.drag
    if d and not d.active and math.abs(mx - d.x) + math.abs(my - d.y) >= DRAG_START then d.active = true end
    local p = self.pendingLasso or self.pendingShift
    if p and math.abs(mx - p.x) + math.abs(my - p.y) >= DRAG_START then
        self:startLasso(p.side, p.x, p.y, self.pendingShift ~= nil)
        self.pendingLasso, self.pendingShift = nil, nil
    end
    if self.lasso then
        self.lasso.x1, self.lasso.y1 = mx, my
        self:lassoSelect()
    end
    local t = self.turning
    if t and self.avatar and math.abs(mx - t.x) >= TURN_STEP then
        self.avatar:turn(mx < t.x and -1 or 1)
        t.x = mx
    end
    return true
end

function Panel:onMouseMoveOutside(dx, dy)
    return self:onMouseMove(dx, dy)
end

function Panel:dropTarget(x, y, d)
    local h = self:hitAt(x, y)
    if h and (h.kind == "head" or h.kind == "row") then
        if h.data.entry.locked then return nil end
        return { container = h.data.entry.container, side = h.data.side }
    end
    if h and (h.kind == "gear" or h.kind == "figure") then return { wear = true } end
    if h and h.kind == "hot" then return { hot = h.data.index } end
    for _, side in ipairs(SIDES) do
        local r = self.sides[side].listRect
        if r and side ~= d.side and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
            return { container = self:destinationFor(d.side), side = side }
        end
    end
    return nil
end

function Panel:drop(d, target)
    if target.wear then
        Gear.putOn(self.player, d.items)
    elseif target.hot then
        Gear.attach(self.hotbar, target.hot, d.items)
    else
        local moving = {}
        for _, item in ipairs(d.items) do
            if item:getContainer() ~= target.container then table.insert(moving, item) end
        end
        Moves.move(self.player, moving, target.container)
        if target.side == "near" then self.sides.near.focus = target.container end
    end
    self.sides[d.side].selected = {}
    self.lastRebuild = 0
end

function Panel:endSelection()
    local shift, lasso = self.pendingShift, self.pendingLasso
    self.pendingShift, self.pendingLasso, self.lasso = nil, nil, nil
    if shift then
        local s = self.sides[shift.side]
        for _, other in ipairs(SIDES) do
            if other ~= shift.side then self.sides[other].selected = {} end
        end
        s.selected[shift.key] = not s.selected[shift.key] or nil
    elseif lasso then
        self.sides[lasso.side].selected = {}
    end
end

function Panel:onMouseUp(x, y)
    if self.barGrab then
        self.barGrab = nil
        return true
    end
    self:endSelection()
    local d = self.drag
    self.drag = nil
    self.turning = nil
    if d and d.split and not d.active then
        self:moveGroup(d.side, d.group, false)
        return true
    end
    if not d or not d.active then return true end
    local target = self:dropTarget(x, y, d)
    if target and d.split and target.container and #d.items > 1 then
        self:openAmount(d.side, d.group, target.container)
    elseif target then
        self:drop(d, target)
    end
    return true
end

function Panel:onMouseUpOutside(x, y)
    self.barGrab = nil
    local mx, my = self:getMouseX(), self:getMouseY()
    if mx >= 0 and my >= 0 and mx < self.width and my < self.height then return self:onMouseUp(mx, my) end
    self:endSelection()
    self.drag = nil
    self.turning = nil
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
    if h and (h.kind == "gear" or h.kind == "hot") and h.data.item then
        Moves.menu(self, { h.data.item }, true, x, y, {})
        return true
    end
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
    onHide = function(panel)
        panel.drag, panel.lasso, panel.pendingLasso, panel.pendingShift = nil, nil, nil, nil
    end,
    consumesKey = function(panel, key) return panel:consumesKey(key) end,
    keyPressed = function(panel, key) return panel:keyPressed(key) end,
    refresh = function(panel) panel:refresh() end,
})
