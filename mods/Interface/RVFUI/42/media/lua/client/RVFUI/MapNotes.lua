require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Scroll"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
if UI.MapNotes then return end

local Notes = {}
UI.MapNotes = Notes

local REBUILD_MS = 1000
local CELL = 256
local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

Notes.filters = {
    { id = "all", title = "All" },
    { id = "mine", title = "Mine" },
    { id = "others", title = "From others" },
}
Notes.sortModes = { "nearest", "name" }
Notes.sortTitles = { nearest = "Nearest first", name = "By name" }

function Notes.allowed()
    if not ISWorldMap or type(ISWorldMap.IsAllowed) ~= "function" then return false end
    local ok, allowed = pcall(ISWorldMap.IsAllowed)
    return ok and allowed == true
end

function Notes.symbolsAPI()
    if ISWorldMap_instance and ISWorldMap_instance.mapAPI then
        return ISWorldMap_instance.mapAPI:getSymbolsAPIv2()
    end
    if not Notes.mapAPI then
        local item = MapItem and MapItem.getSingleton()
        if not item or not UIWorldMap then return nil end
        Notes.mapAPI = UIWorldMap.new({}):getAPIv3()
        Notes.mapAPI:setMapItem(item)
    end
    return Notes.mapAPI:getSymbolsAPIv2()
end

function Notes.symbolLabel(symbol)
    if symbol:isText() then
        local text = symbol:getUntranslatedText() or symbol:getTranslatedText() or ""
        return (text:gsub("<br>", " "):gsub("\n", " "))
    end
    local id = symbol:getSymbolID() or "?"
    return (id:gsub("(%l)(%u)", "%1 %2"))
end

function Notes.symbolIcon(symbol)
    if not symbol:isTexture() then return nil end
    local def = MapSymbolDefinitions.getInstance():getSymbolById(symbol:getSymbolID())
    return def and Theme.texture(def:getTexturePath()) or nil
end

function Notes.readable(r, g, b)
    local light = 0.3 * r + 0.59 * g + 0.11 * b
    if light >= 0.45 then return { r = r, g = g, b = b } end
    local t = (0.45 - light) / 0.45 * 0.7
    return { r = r + (1 - r) * t, g = g + (1 - g) * t, b = b + (1 - b) * t }
end

function Notes.direction(dx, dy)
    local angle = UI.floorMod(math.deg(math.atan2(dx, -dy)), 360)
    return COMPASS[UI.floorMod(math.floor((angle + 22.5) / 45), 8) + 1]
end

function Notes.distanceText(tiles)
    if tiles < 1000 then return math.floor(tiles + 0.5) .. " m" end
    return string.format("%.1f km", tiles / 1000)
end

local function letters(n)
    local negative = n < 1
    if negative then n = 1 - n end
    local looped = math.floor((n - 1) / 26)
    local text = (looped > 0 and string.char(looped + 64) or "") .. string.char(n - looped * 26 + 64)
    return negative and ("-" .. text) or text
end

function Notes.gridShown()
    return SandboxVars ~= nil and SandboxVars.MGRS ~= nil
end

function Notes.gridStyle()
    local vars = SandboxVars and SandboxVars.MGRS
    return vars and tonumber(vars.style) or 1
end

function Notes.gridRef(x, y, style)
    style = style or Notes.gridStyle()
    local cx, cy = math.floor(x / CELL) + 1, math.floor(y / CELL) + 1
    local square
    if style == 2 then square = cx .. "-" .. cy
    elseif style == 3 then square = letters(cx) .. "-" .. letters(cy)
    else square = letters(cx) .. cy end
    local tx, ty = math.floor(UI.floorMod(x, CELL) / CELL * 10), math.floor(UI.floorMod(y, CELL) / CELL * 10)
    return square .. " " .. tx .. ty, square
end

function Notes.collect(player)
    local api = Notes.symbolsAPI()
    local list = {}
    if not api then return list end
    local px, py = player:getX(), player:getY()
    for i = 0, api:getSymbolCount() - 1 do
        local symbol = api:getSymbolByIndex(i)
        if symbol and symbol:isUserDefined() then
            local author = symbol:getAuthor()
            if not (author and api:isAuthorHidden(author)) then
                local x, y = symbol:getWorldX(), symbol:getWorldY()
                local dx, dy = x - px, y - py
                local label = Notes.symbolLabel(symbol)
                local grid = Notes.gridShown() and Notes.gridRef(x, y) or nil
                table.insert(list, {
                    grid = grid,
                    gridLower = grid and (grid:lower():gsub("[ %-]", "")),
                    symbol = symbol,
                    label = label,
                    lower = label:lower(),
                    text = symbol:isText(),
                    symbolId = symbol:isTexture() and symbol:getSymbolID() or nil,
                    icon = Notes.symbolIcon(symbol),
                    x = x,
                    y = y,
                    distance = math.sqrt(dx * dx + dy * dy),
                    heading = Notes.direction(dx, dy),
                    mine = author == nil or symbol:isAuthorLocalPlayer(),
                    author = author,
                    shared = symbol:isShared(),
                    color = Notes.readable(symbol:getRed(), symbol:getGreen(), symbol:getBlue()),
                })
            end
        end
    end
    return list
end

function Notes.authors(list)
    local names, seen = {}, {}
    for _, n in ipairs(list) do
        if not n.mine and n.author and not seen[n.author] then
            seen[n.author] = true
            names[#names + 1] = n.author
        end
    end
    table.sort(names)
    return names
end

function Notes.filter(list, filterId, search, sortMode, author)
    local out, counts = {}, { all = 0, mine = 0, others = 0 }
    search = (search or ""):lower()
    local gridSearch = search:gsub("[ %-]", "")
    for _, n in ipairs(list) do
        local matches = search == "" or n.lower:find(search, 1, true)
            or (n.author and n.author:lower():find(search, 1, true))
            or (gridSearch:find("%d") and n.gridLower and n.gridLower:find(gridSearch, 1, true) == 1)
        if matches then
            counts.all = counts.all + 1
            counts[n.mine and "mine" or "others"] = counts[n.mine and "mine" or "others"] + 1
            local byAuthor = not author or filterId ~= "others" or n.author == author
            if byAuthor and (filterId == "all" or (filterId == "mine") == n.mine) then table.insert(out, n) end
        end
    end
    table.sort(out, function(a, b)
        if sortMode == "name" and a.lower ~= b.lower then return a.lower < b.lower end
        return a.distance < b.distance
    end)
    return out, counts
end

function Notes.known(list, value)
    for _, v in ipairs(list) do
        if v == value then return true end
    end
    return false
end

function Notes.nextAuthor(authors, current)
    if not current then return authors[1] end
    for i, name in ipairs(authors) do
        if name == current then return authors[i + 1] end
    end
    return nil
end

function Notes.showOnMap(player, x, y, fromHub)
    local pn = player:getPlayerNum()
    local function open()
        if not (ISWorldMap_instance and ISWorldMap_instance:isVisible()) then
            ISWorldMap.ToggleWorldMap(pn)
        end
        if ISWorldMap_instance and ISWorldMap_instance:isVisible() then
            ISWorldMap_instance.mapAPI:centerOn(x, y)
            ISWorldMap_instance.mapAPI:setZoom(18.0)
        end
    end
    local VP = ViewpointUI
    if fromHub and VP and VP.Hub then
        VP.Hub.close()
        if VP.Legacy and VP.Legacy.openWindow then return VP.Legacy.openWindow(open) end
    else
        UI.closeWindow()
    end
    open()
end

local Panel = ISPanel:derive("RVFUIMapNotes")
Notes.Panel = Panel

function Panel:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.background = false
    o.filterId = "all"
    o.sortIndex = 1
    o.search = ""
    o.rows = {}
    o.counts = {}
    o.scroll = 0
    o.hits = {}
    o.lastRebuild = 0
    o.fontH = Theme.fontHeight()
    o.rowH = math.max(o.fontH * 2 + 8, 34)
    return o
end

function Panel:ensureControls()
    if self.searchBox or not self.rvf then return end
    local box = ISTextEntryBox:new("", 0, 0, 200, self.fontH + 8)
    box.font = Theme.font()
    box.onTextChange = function()
        self.search = box:getInternalText() or ""
        self:rebuild()
    end
    self.rvf.addControl(box)
    box:setClearButton(true)
    self.searchBox = box
    self:layout()
end

function Panel:layout()
    if not self.searchBox or not self.rvf then return end
    self.rvf.placeControl(self.searchBox, 0, 0, math.floor(self.width * 0.38), self.fontH + 8)
end

function Panel:rebuild()
    if not self.player then return end
    local ok, list = pcall(Notes.collect, self.player)
    self.failed = not ok
    self.authors = Notes.authors(ok and list or {})
    if self.author and not Notes.known(self.authors, self.author) then self.author = nil end
    self.rows, self.counts = Notes.filter(ok and list or {}, self.filterId, self.search, Notes.sortModes[self.sortIndex], self.author)
    self.here = Notes.gridShown() and Notes.gridRef(self.player:getX(), self.player:getY()) or nil
    self.lastRebuild = getTimestampMs()
end

function Panel:refresh()
    if not self:getIsVisible() then return end
    self:ensureControls()
    if getTimestampMs() - self.lastRebuild >= REBUILD_MS then self:rebuild() end
end

function Panel:onShow()
    self:ensureControls()
    self:rebuild()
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
    local mx, my = self:getMouseX(), self:getMouseY()
    local over = mx >= x and mx < x + w and my >= y and my < y + h
    local c = on and C.select or C.row
    self:drawRect(x, y, w, h, over and 1 or 0.85, c.r, c.g, c.b)
    self:drawRectBorder(x, y, w, h, 0.6, C.faint.r, C.faint.g, C.faint.b)
    Theme.text(self, label, x + 10, y + 4, on and C.text or C.dim)
    self:hit(kind, x, y, w, h, data)
    return w
end

function Panel:drawTop()
    local x = math.floor(self.width * 0.38) + 10
    for _, f in ipairs(Notes.filters) do
        x = x + self:button(f.title .. "  " .. (self.counts[f.id] or 0), x, 0, "filter", f.id, self.filterId == f.id) + 6
    end
    if self.filterId == "others" and self.authors and #self.authors > 1 then
        self:button("By: " .. (self.author or "anyone"), x, 0, "author")
    end
    local sortLabel = Notes.sortTitles[Notes.sortModes[self.sortIndex]]
    self:button(sortLabel, self.width - Theme.textWidth(sortLabel) - 20, 0, "sort")
    return self.fontH + 14
end

function Panel:drawRow(n, x, y, w)
    local rowH = self.rowH
    local mx, my = self:getMouseX(), self:getMouseY()
    local over = mx >= x and mx < x + w and my >= y and my < y + rowH
    if over then self.hover = n end
    self:drawRect(x, y, w, rowH - 2, over and 0.7 or 0.4, C.row.r, C.row.g, C.row.b)
    self:drawRect(x, y + 2, 4, rowH - 6, 1, n.color.r, n.color.g, n.color.b)
    local is = rowH - 10
    if n.icon then
        self:drawTextureScaledAspect(n.icon, x + 10, y + 4, is, is, 1, n.color.r, n.color.g, n.color.b)
    else
        Theme.text(self, "Aa", x + 10 + (is - Theme.textWidth("Aa")) / 2, y + (rowH - self.fontH) / 2 - 1, n.color)
    end
    local tx = x + 18 + is
    local where = Notes.distanceText(n.distance) .. " " .. n.heading
    local ww = Theme.textWidth(where) + 10
    Theme.text(self, Theme.fit(n.label ~= "" and n.label or "(empty note)", w - (tx - x) - ww), tx, y + 4, C.text)
    Theme.textRight(self, where, x + w - 8, y + 4, C.accent)
    local by = n.mine and "You" or (n.author or "Someone")
    local sharing = n.shared and "shared" or "private"
    local second = by .. ", " .. sharing .. (n.grid and ("   grid " .. n.grid) or "")
    Theme.text(self, second, tx, y + 4 + self.fontH, C.dim)
    self:hit("row", x, y, w, rowH - 2, n)
    local Route = UI.Route
    if not Route then return end
    if Route.settings.avoid and Route.isDanger(n) then
        Theme.text(self, "routes steer around this", tx + Theme.textWidth(second) + 16, y + 4 + self.fontH, C.warn)
    end
    local goal = Route.goal
    local routed = goal ~= nil and goal.kind == "note" and math.abs(goal.x - n.x) < 1 and math.abs(goal.y - n.y) < 1
    local label = routed and "Clear route" or "Route"
    local bw, bh = Theme.textWidth(label) + 16, self.fontH + 2
    local bx, by2 = x + w - bw - 8, y + 4 + self.fontH
    local overButton = mx >= bx and mx < bx + bw and my >= by2 and my < by2 + bh
    local bc = routed and C.select or C.row
    self:drawRect(bx, by2, bw, bh, overButton and 1 or 0.85, bc.r, bc.g, bc.b)
    self:drawRectBorder(bx, by2, bw, bh, 0.8, C.accent.r, C.accent.g, C.accent.b)
    Theme.text(self, label, bx + 8, by2 + 1, routed and C.text or C.accent)
    self:hit("route", bx, by2, bw, bh, { note = n, routed = routed })
end

function Panel:render()
    self.hits = {}
    self.hover = nil
    local top = self:drawTop()
    local footerH = self.fontH + 6
    local listH = self.height - top - footerH
    Theme.panel(self, Theme.tex.inner, 0, top, self.width, listH, 0.9)
    local x, w = 6, self.width - 12
    local total = #self.rows * self.rowH
    self.scroll = math.max(0, math.min(self.scroll, total - (listH - 12)))
    self.listRect = { x = 0, y = top, w = self.width, h = listH }
    self:setStencilRect(0, top + 6, self.width, listH - 12)
    local first = math.floor(self.scroll / self.rowH) + 1
    local last = math.min(#self.rows, first + math.ceil(listH / self.rowH) + 1)
    for i = first, last do
        self:drawRow(self.rows[i], x, top + 6 + (i - 1) * self.rowH - self.scroll, w)
    end
    self:clearStencilRect()
    self.bar = { x = self.width - UI.Scroll.WIDTH - 1, y = top + 6, h = listH - 12, content = total, scroll = self.scroll }
    UI.Scroll.draw(self, self.bar, self.barGrab ~= nil)
    if #self.rows == 0 then
        local text = self.failed and "The map notes could not be read" or
            (self.search ~= "" and "No note matches the search" or "No notes on your map yet")
        Theme.text(self, text, 14, top + 12, C.faint)
    end
    local hint = "Click a note to open the map on it, Route to be led there"
    if self.here then
        hint = "You are in grid " .. self.here .. ". " .. hint .. ". Type a grid like " .. self.here:match("^%S+") .. " to search by place"
    end
    Theme.text(self, Theme.fit(hint, self.width), 0, self.height - footerH + 4, C.faint)
end

function Panel:onMouseDown(x, y)
    local h = self:hitAt(x, y)
    if not h then return true end
    if h.kind == "filter" then
        self.filterId = h.data
        self.scroll = 0
        self:rebuild()
    elseif h.kind == "author" then
        self.author = Notes.nextAuthor(self.authors or {}, self.author)
        self.scroll = 0
        self:rebuild()
    elseif h.kind == "sort" then
        self.sortIndex = UI.floorMod(self.sortIndex, #Notes.sortModes) + 1
        self:rebuild()
    elseif h.kind == "route" then
        local n = h.data.note
        if h.data.routed then
            UI.Route.clear()
        else
            UI.Route.to(n.x, n.y, n.label ~= "" and n.label or "note", "note")
        end
    elseif h.kind == "row" then
        Notes.showOnMap(self.player, h.data.x, h.data.y, self.rvf and self.rvf.host == "hub")
    end
    return true
end

function Panel:onMouseWheel(del)
    self.scroll = self.scroll + del * self.rowH * 2
    return true
end

UI.Scroll.listPanel(Panel)

UI.registerTab({
    id = "mapnotes",
    title = "Map notes",
    order = 30,
    icon = "media/ui/LootableMaps/map_star.png",
    isVisible = function() return Notes.allowed() end,
    create = function(player, x, y, w, h) return Panel:new(x, y, w, h, player) end,
    layout = function(panel) panel:layout() end,
    onShow = function(panel) panel:onShow() end,
    refresh = function(panel) panel:refresh() end,
})

return Notes
