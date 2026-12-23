require "ISUI/ISUIElement"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Scroll"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
local Scroll = UI.Scroll
if UI.Settings then return end

local Settings = { pages = {} }
UI.Settings = Settings

local WIDTH, MIN_WIDTH = 780, 420
local RAIL = 150
local PAD = 14
local GAP = 28
local TWO_COLUMNS = 560
local WHEEL = 48
local EDGE = 40
local DARK = { r = 0.10, g = 0.07, b = 0.03 }
local WHITE = { r = 1, g = 1, b = 1 }

local function px(v) return math.floor(v * Theme.scale() + 0.5) end

function Settings.addPage(page)
    for i = #Settings.pages, 1, -1 do
        if Settings.pages[i].id == page.id then table.remove(Settings.pages, i) end
    end
    Settings.pages[#Settings.pages + 1] = page
    table.sort(Settings.pages, function(a, b)
        if (a.order or 100) ~= (b.order or 100) then return (a.order or 100) < (b.order or 100) end
        return a.id < b.id
    end)
end

function Settings.page(id)
    for _, page in ipairs(Settings.pages) do
        if page.id == id then return page end
    end
    return Settings.pages[1]
end

function Settings.wrap(text, width, font)
    local lines, line = {}, ""
    for word in tostring(text):gmatch("%S+") do
        local longer = line == "" and word or (line .. " " .. word)
        if line ~= "" and Theme.textWidth(longer, font) > width then
            lines[#lines + 1] = line
            line = word
        else
            line = longer
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

function Settings.usable(row)
    return not row.enabled or row.enabled() == true
end

function Settings.sectionsOf(page)
    if type(page.sections) == "function" then return page.sections() or {} end
    return page.sections or {}
end

function Settings.snap(row, value)
    local step = row.step or 1
    value = math.max(row.min, math.min(row.max, value))
    return row.min + math.floor((value - row.min) / step + 0.5) * step
end

local Panel = ISUIElement:derive("RVFUISettings")
Settings.Panel = Panel

function Panel:new()
    local o = ISUIElement.new(self, 0, 0, 200, 200)
    o.scroll = 0
    o.hits = {}
    o.wrapped = {}
    -- Viewpoint - Interface frees the cursor for windows that say this
    o.moveWithMouse = true
    return o
end

function Panel:initialise()
    ISUIElement.initialise(self)
    self:setWantKeyEvents(true)
end

function Panel:measureFonts()
    self.font, self.small = Theme.font(), Theme.fontShift(-1)
    self.fh, self.sh = Theme.fontHeight(self.font), Theme.fontHeight(self.small)
    self.titleH = self.fh + px(14)
    self.footH = self.fh + px(20)
    self.railW = px(RAIL)
    self.itemH = self.fh + px(14)
end

function Panel:tipOf(row)
    if not Settings.usable(row) and row.why then return row.why, C.amber end
    return row.tip, C.dim
end

function Panel:tipLines(row, width)
    local text = self:tipOf(row)
    if not text or text == "" then return {} end
    local known = self.wrapped[text]
    if not known or known.width ~= width or known.font ~= self.small then
        known = { width = width, font = self.small, lines = Settings.wrap(text, width, self.small) }
        self.wrapped[text] = known
    end
    return known.lines
end

function Panel:segments(row, x, y, width)
    local out, cx, cy = {}, x, y
    local h = self.fh + px(6)
    for _, choice in ipairs(row.choices) do
        local w = Theme.textWidth(choice[2], self.font) + px(16)
        if cx > x and cx + w > x + width then cx, cy = x, cy + h + px(4) end
        out[#out + 1] = { id = choice[1], text = choice[2], x = cx, y = cy, w = w, h = h }
        cx = cx + w + px(4)
    end
    return out, cy + h - y
end

function Panel:controlHeight(row, width)
    if row.kind == "choice" or row.kind == "chips" then
        local _, h = self:segments(row, 0, 0, width)
        return h
    end
    return px(18)
end

function Panel:rowHeight(row, width)
    local h = px(8) + self.fh + px(4) + self:controlHeight(row, width)
    local tips = self:tipLines(row, width)
    if #tips > 0 then h = h + px(4) + #tips * self.sh end
    return h + px(8)
end

function Panel:layoutPage(page, width)
    local inner = width - px(PAD) * 2 - Scroll.WIDTH
    local columns = inner >= px(TWO_COLUMNS) and 2 or 1
    local gap = px(GAP)
    local cw = math.floor((inner - (columns - 1) * gap) / columns)
    local heights, items = {}, {}
    for i = 1, columns do heights[i] = 0 end
    for _, section in ipairs(Settings.sectionsOf(page)) do
        local col = 1
        for i = 2, columns do
            if heights[i] < heights[col] then col = i end
        end
        local x = px(PAD) + (col - 1) * (cw + gap)
        local y = heights[col] + (heights[col] > 0 and px(14) or px(8))
        items[#items + 1] = { kind = "head", text = section.title, x = x, y = y, w = cw }
        y = y + self.fh + px(4)
        for _, row in ipairs(section.rows) do
            local h = self:rowHeight(row, cw)
            items[#items + 1] = { kind = "row", row = row, x = x, y = y, w = cw, h = h }
            y = y + h
        end
        heights[col] = y
    end
    local total = 0
    for i = 1, columns do total = math.max(total, heights[i]) end
    return items, total + px(PAD)
end

function Panel:arrange()
    self:measureFonts()
    local page = Settings.page(self.pageId)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local w = math.min(sw, math.max(math.min(px(WIDTH), sw - EDGE), px(MIN_WIDTH)))
    local items, contentH = {}, 0
    if page then items, contentH = self:layoutPage(page, w - self.railW) end
    local railH = #Settings.pages * self.itemH + px(PAD)
    local bodyH = math.max(railH, math.min(contentH, sh - EDGE * 2 - self.titleH - self.footH))
    self:setWidth(w)
    self:setHeight(self.titleH + bodyH + self.footH)
    self.page, self.items, self.contentH, self.bodyH = page, items, contentH, bodyH
    self.scroll = math.max(0, math.min(self.scroll, contentH - bodyH))
    if not self.moving then
        local x = Settings.x or math.floor((sw - self.width) / 2)
        local y = Settings.y or math.floor((sh - self.height) / 2)
        x, y = Float.clampToScreen(self, x, y)
        self:setX(x)
        self:setY(y)
    end
end

function Panel:line(x1, y1, x2, y2, w, c, a)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.01 then return end
    local nx, ny = -dy / len * w / 2, dx / len * w / 2
    self.javaObject:DrawPolygon(nil, x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, c.r, c.g, c.b, a)
end

function Panel:hit(kind, x, y, w, h, data)
    local hit = { kind = kind, x = x, y = y, w = w, h = h }
    for k, v in pairs(data or {}) do hit[k] = v end
    self.hits[#self.hits + 1] = hit
    return hit
end

function Panel:over(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and my >= y and mx < x + w and my < y + h
end

function Panel:prerender()
    self:arrange()
    Theme.panel(self, Theme.tex.window, 0, 0, self.width, self.height, 0.97, C.glass)
    self:drawRect(0, self.titleH, self.width, 1, 0.08, 1, 1, 1)
    self:drawRect(0, self.titleH + self.bodyH, self.width, 1, 0.08, 1, 1, 1)
    self:drawRect(0, self.titleH + 1, self.railW, self.bodyH - 1, 0.25, 0, 0, 0)
    self:drawRect(self.railW, self.titleH + 1, 1, self.bodyH - 1, 0.08, 1, 1, 1)
end

function Panel:drawTitle()
    local th, fh = self.titleH, self.fh
    Theme.text(self, "RVF HUD settings", px(PAD), math.floor((th - fh) / 2), C.text, 1, self.font)
    local x, s = self.width - th, th
    local hot = self:over(x, 0, s, s)
    if hot then self:drawRect(x, 0, s, s, 0.12, 1, 1, 1) end
    local m = math.floor(s * 0.34)
    self:line(x + m, m, x + s - m, s - m, math.max(1.5, px(1.5)), hot and C.text or C.dim, 1)
    self:line(x + s - m, m, x + m, s - m, math.max(1.5, px(1.5)), hot and C.text or C.dim, 1)
    self:hit("close", x, 0, s, s)
    local hint = "Drag here to move, Esc closes"
    Theme.textRight(self, hint, x - px(8), math.floor((th - self.sh) / 2), C.dim, 1, self.small)
end

function Panel:drawRail()
    for i, page in ipairs(Settings.pages) do
        local y = self.titleH + px(PAD) / 2 + (i - 1) * self.itemH
        local on = self.page == page
        if on then
            self:drawRect(0, y, self.railW, self.itemH, 0.14, C.amber.r, C.amber.g, C.amber.b)
            self:drawRect(0, y, px(3), self.itemH, 1, C.amber.r, C.amber.g, C.amber.b)
        elseif self:over(0, y, self.railW, self.itemH) then
            self:drawRect(0, y, self.railW, self.itemH, 0.06, 1, 1, 1)
        end
        local c = on and C.text or (Settings.usable(page) and C.dim or C.faint)
        Theme.text(self, page.title, px(16), y + math.floor((self.itemH - self.fh) / 2), c, 1, self.font)
        self:hit("page", 0, y, self.railW, self.itemH, { id = page.id })
    end
end

function Panel:paneHit(kind, x, y, w, h, data)
    local top, bottom = self.titleH, self.titleH + self.bodyH
    local y1, y2 = math.max(top, y), math.min(bottom, y + h)
    if y2 <= y1 then return end
    self:hit(kind, x, y1, w, y2 - y1, data)
end

function Panel:drawChoice(row, x, y, width, usable)
    local segs = self:segments(row, x, y, width)
    local value = row.get()
    for _, seg in ipairs(segs) do
        local open = usable and (not row.choiceOk or row.choiceOk(seg.id))
        local on = seg.id == value
        local hot = open and self:over(seg.x, seg.y, seg.w, seg.h)
        if on then
            self:drawRect(seg.x, seg.y, seg.w, seg.h, usable and 0.95 or 0.4, C.amber.r, C.amber.g, C.amber.b)
        else
            self:drawRect(seg.x, seg.y, seg.w, seg.h, hot and 0.16 or 0.07, 1, 1, 1)
        end
        local c = on and DARK or (open and C.text or C.faint)
        Theme.text(self, seg.text, seg.x + px(8), seg.y + px(3), c, 1, self.font)
        if open then self:paneHit("choice", seg.x, seg.y, seg.w, seg.h, { row = row, id = seg.id }) end
    end
end

function Panel:drawChips(row, x, y, width, usable)
    for _, seg in ipairs(self:segments(row, x, y, width)) do
        local on = row.isOn(seg.id)
        local hot = usable and self:over(seg.x, seg.y, seg.w, seg.h)
        if on then
            self:drawRect(seg.x, seg.y, seg.w, seg.h, (usable and 0.3 or 0.12) + (hot and 0.1 or 0), C.amber.r, C.amber.g, C.amber.b)
            self:drawRect(seg.x, seg.y + seg.h - px(2), seg.w, px(2), usable and 0.95 or 0.4, C.amber.r, C.amber.g, C.amber.b)
        else
            self:drawRect(seg.x, seg.y, seg.w, seg.h, hot and 0.12 or 0.04, 1, 1, 1)
        end
        Theme.text(self, seg.text, seg.x + px(8), seg.y + px(3), usable and (on and C.text or C.dim) or C.faint, 1, self.font)
        if usable then self:paneHit("chip", seg.x, seg.y, seg.w, seg.h, { row = row, id = seg.id }) end
    end
end

function Panel:drawTick(row, x, y, usable)
    local on = row.get() == true
    local w, h = px(34), px(18)
    local c = on and C.amber or WHITE
    self:drawRect(x, y, w, h, on and (usable and 0.95 or 0.4) or 0.14, c.r, c.g, c.b)
    local k = h - 4
    local kx = on and (x + w - k - 2) or (x + 2)
    local knob = on and DARK or C.text
    self:drawRect(kx, y + 2, k, k, usable and 1 or 0.5, knob.r, knob.g, knob.b)
    Theme.text(self, on and "On" or "Off", x + w + px(8), y + math.floor((h - self.fh) / 2), usable and C.text or C.faint, 1, self.font)
end

function Panel:drawSlider(row, x, y, width, usable)
    local value = row.get()
    local valueW = Theme.textWidth(row.show(row.max), self.font) + px(12)
    local tw = math.max(px(40), width - valueW)
    local h = px(18)
    local t = (value - row.min) / math.max(1, row.max - row.min)
    t = math.max(0, math.min(1, t))
    local ty = y + math.floor(h / 2) - px(2)
    self:drawRect(x, ty, tw, px(4), 0.14, 1, 1, 1)
    self:drawRect(x, ty, tw * t, px(4), usable and 0.95 or 0.4, C.amber.r, C.amber.g, C.amber.b)
    local kw = px(8)
    self:drawRect(x + tw * t - kw / 2, y, kw, h, usable and 1 or 0.5, C.text.r, C.text.g, C.text.b)
    Theme.text(self, row.show(value), x + tw + px(12), y + math.floor((h - self.fh) / 2), usable and C.text or C.faint, 1, self.font)
    if usable then self:paneHit("slider", x - kw, y, tw + kw * 2, h, { row = row, x0 = x, tw = tw }) end
end

function Panel:drawRow(item, ox, oy)
    local row, x, y, w = item.row, item.x + ox, item.y + oy, item.w
    local usable = self.pageOk and Settings.usable(row)
    if usable and self:over(x - px(6), y, w + px(12), item.h) then self:drawRect(x - px(6), y, w + px(12), item.h, 0.035, 1, 1, 1) end
    self:drawRect(x, y, w, 1, 0.06, 1, 1, 1)
    Theme.text(self, row.label, x, y + px(8), usable and C.text or C.dim, 1, self.font)
    local cy = y + px(8) + self.fh + px(4)
    if row.kind == "choice" then
        self:drawChoice(row, x, cy, w, usable)
    elseif row.kind == "chips" then
        self:drawChips(row, x, cy, w, usable)
    elseif row.kind == "tick" then
        self:drawTick(row, x, cy, usable)
        if usable then self:paneHit("tick", x - px(6), y, w + px(12), item.h, { row = row }) end
    elseif row.kind == "slider" then
        self:drawSlider(row, x, cy, w, usable)
    end
    local tips = self:tipLines(row, w)
    local _, c = self:tipOf(row)
    local ty = cy + self:controlHeight(row, w) + px(4)
    for i, text in ipairs(tips) do Theme.text(self, text, x, ty + (i - 1) * self.sh, c, 1, self.small) end
end

function Panel:drawPane()
    local x0, y0 = self.railW, self.titleH
    local w = self.width - self.railW
    self:setStencilRect(x0, y0 + 1, w, self.bodyH - 1)
    local oy = y0 - self.scroll
    for _, item in ipairs(self.items) do
        local top = item.y + oy
        local bottom = top + (item.h or self.fh)
        if bottom >= y0 and top <= y0 + self.bodyH then
            if item.kind == "head" then
                Theme.text(self, item.text, x0 + item.x, top, C.amber, 1, self.font)
            else
                self:drawRow(item, x0, oy)
            end
        end
    end
    self:clearStencilRect()
    if self.contentH > self.bodyH then
        self.bar = { x = self.width - Scroll.WIDTH - px(4), y = y0 + px(4), h = self.bodyH - px(8), content = self.contentH, scroll = self.scroll }
        Scroll.draw(self, self.bar, self.barGrab ~= nil)
    else
        self.bar = nil
    end
end

function Panel:drawFooter()
    local y = self.titleH + self.bodyH
    local page = self.page
    local note, c = page and page.note, C.dim
    if page and not self.pageOk then note, c = page.why, C.amber end
    if note then
        Theme.text(self, note, px(PAD), y + math.floor((self.footH - self.sh) / 2), c, 1, self.small)
    end
    if page and page.reset and self.pageOk then
        local text = page.resetLabel or "Reset"
        local bw, bh = Theme.textWidth(text, self.font) + px(20), self.fh + px(8)
        local bx, by = self.width - bw - px(PAD), y + math.floor((self.footH - bh) / 2)
        self:drawRect(bx, by, bw, bh, self:over(bx, by, bw, bh) and 0.18 or 0.08, 1, 1, 1)
        Theme.text(self, text, bx + px(10), by + px(4), C.text, 1, self.font)
        self:hit("reset", bx, by, bw, bh)
    end
end

function Panel:render()
    self.hits = {}
    self.pageOk = self.page ~= nil and Settings.usable(self.page)
    self:drawTitle()
    self:drawRail()
    self:drawPane()
    self:drawFooter()
end

function Panel:hitAt(x, y)
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and y >= h.y and x < h.x + h.w and y < h.y + h.h then return h end
    end
    return nil
end

function Panel:slide(x)
    local grab = self.sliding
    local t = math.max(0, math.min(1, (x - grab.x0) / math.max(1, grab.tw)))
    local row = grab.row
    local value = Settings.snap(row, row.min + t * (row.max - row.min))
    if value ~= row.get() then row.set(value) end
end

function Panel:onMouseDown(x, y)
    if self.bar then
        local grab = Scroll.press(self.bar, x, y)
        if grab then
            self.scroll, self.barGrab = grab.scroll, grab
            self:setCapture(true)
            return true
        end
    end
    local hit = self:hitAt(x, y)
    if not hit then
        if y < self.titleH then
            self.moving = { dx = x, dy = y }
            self:setCapture(true)
        end
        return true
    end
    if hit.kind == "close" then
        Settings.close()
    elseif hit.kind == "page" then
        self.pageId, self.scroll = hit.id, 0
    elseif hit.kind == "choice" then
        hit.row.set(hit.id)
    elseif hit.kind == "chip" then
        hit.row.toggle(hit.id)
    elseif hit.kind == "tick" then
        hit.row.set(not (hit.row.get() == true))
    elseif hit.kind == "slider" then
        self.sliding = hit
        self:slide(x)
        self:setCapture(true)
    elseif hit.kind == "reset" then
        self.page.reset()
    end
    return true
end

function Panel:onMouseMove()
    if self.moving then
        local x, y = Float.clampToScreen(self, getMouseX() - self.moving.dx, getMouseY() - self.moving.dy)
        self:setX(x)
        self:setY(y)
    elseif self.sliding then
        self:slide(self:getMouseX())
    elseif self.barGrab then
        self.scroll = Scroll.drag(self.barGrab, self:getMouseY())
    end
    return true
end
Panel.onMouseMoveOutside = Panel.onMouseMove

function Panel:onMouseUp()
    if self.moving then Settings.x, Settings.y = self:getX(), self:getY() end
    if self.moving or self.sliding or self.barGrab then self:setCapture(false) end
    self.moving, self.sliding, self.barGrab = nil, nil, nil
    return true
end
Panel.onMouseUpOutside = Panel.onMouseUp

function Panel:onMouseWheel(del)
    self.scroll = math.max(0, math.min((self.contentH or 0) - (self.bodyH or 0), self.scroll + del * px(WHEEL)))
    return true
end

function Panel:onRightMouseDown() return true end
function Panel:onRightMouseUp() return true end

function Panel:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

function Panel:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then Settings.close() end
end

function Settings.open(id)
    if not UI.player() then return end
    if not Settings.window then
        Settings.window = Panel:new()
        Settings.window:initialise()
        Settings.window:instantiate()
        Settings.window:addToUIManager()
    end
    local w = Settings.window
    if id and w.pageId ~= id then w.pageId, w.scroll = id, 0 end
    w:setVisible(true)
    w:bringToTop()
    UI.noteScreen("HUD settings", true)
end

function Settings.close()
    local w = Settings.window
    if not w then return end
    w.moving, w.sliding, w.barGrab = nil, nil, nil
    w:setVisible(false)
    UI.noteScreen("HUD settings", false)
    Float.saveDue()
end

function Settings.isOpen()
    return Settings.window ~= nil and Settings.window:getIsVisible()
end

function Settings.showing(id)
    if not Settings.isOpen() then return false end
    local page = Settings.page(Settings.window.pageId)
    return page ~= nil and page.id == id
end

Events.OnPlayerDeath.Add(function()
    if Settings.window then
        Settings.window:removeFromUIManager()
        Settings.window = nil
        UI.noteScreen("HUD settings", false)
    end
end)

return Settings
