require "ISUI/ISRadialMenu"
require "RVFRadial/Core"
require "RVFRadial/Gather"

local R = RVFRadial

local Menu = ISRadialMenu:derive("RVFRadialMenu")
R.MenuClass = Menu

local PER_RING = 12
local OPEN_MS = 120
local LABEL_GAP = 14
local LABEL_WIDTH = 210

local FALLBACK = {
    accent = { r = 0.95, g = 0.55, b = 0.15 },
    text = { r = 0.92, g = 0.91, b = 0.88 },
    dim = { r = 0.62, g = 0.60, b = 0.56 },
    faint = { r = 0.40, g = 0.38, b = 0.35 },
    panel = { r = 0.10, g = 0.095, b = 0.09 },
    row = { r = 0.16, g = 0.15, b = 0.14 },
    warn = { r = 0.92, g = 0.38, b = 0.28 },
}

local function colors()
    return (RVFUI and RVFUI.Theme and RVFUI.Theme.color) or FALLBACK
end

local function now()
    return getTimestampMs()
end

function Menu:instantiate()
    ISUIElement.instantiate(self)
end

function Menu:new(player, page, cx, cy, holdKey)
    local playerNum = player:getPlayerNum()
    local x, y = getPlayerScreenLeft(playerNum), getPlayerScreenTop(playerNum)
    local w, h = getPlayerScreenWidth(playerNum), getPlayerScreenHeight(playerNum)
    local o = ISPanelJoypad.new(self, x, y, w, h)
    o.player = player
    o.playerNum = playerNum
    o.background = false
    o.slices = {}
    o.sounds = {}
    o.ignoreAim = true
    o.forceCursorVisible = true
    o.root = page
    o.stack = { { title = page.title, items = page.items, offset = 0 } }
    o.holdKey = holdKey
    o.clickMode = holdKey == nil
    o.openedAt = now()
    local scale = math.max(1, getTextManager():getFontHeight(UIFont.Small) / 15)
    o.inner = math.floor(62 * scale)
    o.outer = math.floor(150 * scale)
    local reach = o.outer + LABEL_GAP + LABEL_WIDTH * 0.5
    o.cx = math.max(reach, math.min(w - reach, (cx or (x + w / 2)) - x))
    o.cy = math.max(o.outer + 40, math.min(h - o.outer - 40, (cy or (y + h / 2)) - y))
    return o
end

function Menu:top()
    return self.stack[#self.stack]
end

function Menu:ring()
    local page = self:top()
    local items = page.items
    if #items <= PER_RING then return items end
    local shown = {}
    local per = PER_RING - 1
    for i = 1, per do
        local entry = items[(page.offset + i - 1) % #items + 1]
        shown[#shown + 1] = entry
    end
    shown[#shown + 1] = { name = getText("IGUI_RVFRadial_More", #items - per), more = true, enabled = true }
    return shown
end

function Menu:hovered(ring)
    local dx, dy = self:getMouseX() - self.cx, self:getMouseY() - self.cy
    if dx * dx + dy * dy < (self.inner * 0.55) ^ 2 or #ring == 0 then return nil end
    local step = 2 * math.pi / #ring
    local angle = math.atan2(dy, dx) + math.pi / 2 + step / 2
    if angle < 0 then angle = angle + 2 * math.pi end
    if angle >= 2 * math.pi then angle = angle - 2 * math.pi end
    return math.min(#ring, math.floor(angle / step) + 1)
end

local function point(cx, cy, radius, angle)
    return cx + radius * math.cos(angle), cy + radius * math.sin(angle)
end

function Menu:wedge(a0, a1, r0, r1, c, alpha)
    local parts = math.max(2, math.ceil((a1 - a0) / 0.12))
    local step = (a1 - a0) / parts
    for k = 0, parts - 1 do
        local s, e = a0 + k * step, a0 + (k + 1) * step
        local x0, y0 = point(self.cx, self.cy, r0, s)
        local x1, y1 = point(self.cx, self.cy, r0, e)
        local x2, y2 = point(self.cx, self.cy, r1, s)
        local x3, y3 = point(self.cx, self.cy, r1, e)
        self.javaObject:DrawPolygon(nil, x0, y0, x2, y2, x3, y3, x1, y1, c.r, c.g, c.b, alpha)
    end
end

function Menu:disk(radius, c, alpha)
    local parts = 48
    for k = 0, parts - 1 do
        local x2, y2 = point(self.cx, self.cy, radius, k * 2 * math.pi / parts)
        local x3, y3 = point(self.cx, self.cy, radius, (k + 1) * 2 * math.pi / parts)
        self.javaObject:DrawPolygon(nil, self.cx, self.cy, x2, y2, x3, y3, self.cx, self.cy, c.r, c.g, c.b, alpha)
    end
end

local function fit(text, width, font)
    text = tostring(text)
    local tm = getTextManager()
    if tm:MeasureStringX(font, text) <= width then return text end
    while #text > 1 and tm:MeasureStringX(font, text .. "...") > width do text = text:sub(1, -2) end
    return text .. "..."
end

local function lines(text, width, font, most)
    local out, line = {}, ""
    for word in tostring(text):gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if getTextManager():MeasureStringX(font, try) <= width or line == "" then
            line = try
        else
            out[#out + 1] = line
            line = word
        end
    end
    if line ~= "" then out[#out + 1] = line end
    if #out > most then
        out[most] = fit(table.concat(out, " ", most), width, font)
        for i = #out, most + 1, -1 do out[i] = nil end
    end
    return out
end

function Menu:label(entry, angle, r, hot, c)
    local font = UIFont.Small
    local text = fit(entry.name, LABEL_WIDTH, font)
    local tw = getTextManager():MeasureStringX(font, text)
    local th = getTextManager():getFontHeight(font)
    local x, y = point(self.cx, self.cy, r, angle)
    local cos, sin = math.cos(angle), math.sin(angle)
    if cos > 0.3 then
        x = x
    elseif cos < -0.3 then
        x = x - tw
    else
        x = x - tw / 2
    end
    if sin > 0.3 then
        y = y
    elseif sin < -0.3 then
        y = y - th
    else
        y = y - th / 2
    end
    local pill = hot and c.accent or c.panel
    self:drawRect(x - 6, y - 2, tw + 12, th + 4, hot and 0.92 or 0.72, pill.r, pill.g, pill.b)
    local tc = (not entry.enabled and c.faint) or (hot and c.panel) or c.text
    self:drawText(text, x, y, tc.r, tc.g, tc.b, 1, font)
end

function Menu:arrow(angle, r, c, alpha)
    local tipX, tipY = point(self.cx, self.cy, r + 9, angle)
    local side = 0.045
    local ax, ay = point(self.cx, self.cy, r + 1, angle - side)
    local bx, by = point(self.cx, self.cy, r + 1, angle + side)
    self.javaObject:DrawPolygon(nil, ax, ay, tipX, tipY, tipX, tipY, bx, by, c.r, c.g, c.b, alpha)
end

function Menu:icon(entry, angle, r)
    local tex = entry.icon
    if type(tex) == "string" then tex = getTexture(tex) end
    if not tex then return false end
    local size = math.min(36, (self.outer - self.inner) * 0.42)
    local x, y = point(self.cx, self.cy, r, angle)
    self:drawTextureScaledAspect(tex, x - size / 2, y - size / 2, size, size, entry.enabled and 1 or 0.4, 1, 1, 1)
    return true
end

function Menu:showTip(entry)
    local tip = entry and entry.tip or nil
    if tip == self.tip then return end
    if self.tip then
        self.tip:removeFromUIManager()
        self.tip:setVisible(false)
    end
    self.tip = tip
    if tip and tip.addToUIManager then
        tip:setVisible(true)
        tip:addToUIManager()
        tip.followMouse = false
        local x = self:getAbsoluteX() + self.cx + self.outer + LABEL_GAP + LABEL_WIDTH + 20
        if x + (tip:getWidth() or 300) > getCore():getScreenWidth() then
            x = self:getAbsoluteX() + self.cx - self.outer - LABEL_GAP - LABEL_WIDTH - 20 - (tip:getWidth() or 300)
        end
        tip:setDesiredPosition(x, self:getAbsoluteY() + self.cy - self.outer)
    end
end

function Menu:prerender()
end

function Menu:render()
    local c = colors()
    local ring = self:ring()
    local hot = self:hovered(ring)
    self.hot = hot
    local grow = math.min(1, (now() - self.openedAt) / OPEN_MS)
    local fade = 0.35 + 0.65 * grow
    local inner = self.inner * (0.9 + 0.1 * grow)
    local outer = self.outer * (0.9 + 0.1 * grow)

    self:disk(outer + 26, c.panel, 0.35 * fade)
    local count = math.max(#ring, 1)
    local step = 2 * math.pi / count
    local gap = count > 1 and 0.025 or 0
    for i, entry in ipairs(ring) do
        local mid = -math.pi / 2 + (i - 1) * step
        local a0, a1 = mid - step / 2 + gap, mid + step / 2 - gap
        local isHot = i == hot
        local fill = isHot and (entry.enabled and c.accent or c.warn) or (entry.enabled and c.row or c.panel)
        self:wedge(a0, a1, inner, outer, fill, (isHot and 0.88 or 0.80) * fade)
        self:wedge(a0, a1, outer - 3, outer, isHot and c.text or c.accent, (isHot and 0.9 or (entry.children and 0.55 or 0.18)) * fade)
        if entry.children or entry.more then self:arrow(mid, outer, isHot and c.accent or c.dim, 0.9 * fade) end
        if not self:icon(entry, mid, (inner + outer) / 2) then
            local short = fit(entry.name, (outer - inner) * 0.9, UIFont.Small)
            local tw = getTextManager():MeasureStringX(UIFont.Small, short)
            local x, y = point(self.cx, self.cy, (inner + outer) / 2, mid)
            local tc = isHot and c.panel or (entry.enabled and c.dim or c.faint)
            self:drawText(short, x - tw / 2, y - getTextManager():getFontHeight(UIFont.Small) / 2, tc.r, tc.g, tc.b, fade, UIFont.Small)
        end
        self:label(entry, mid, outer + LABEL_GAP, isHot, c)
    end

    self:disk(inner - 5, c.panel, 0.94 * fade)
    self:wedge(0, 2 * math.pi, inner - 7, inner - 5, c.accent, 0.6 * fade)
    local page = self:top()
    local small = getTextManager():getFontHeight(UIFont.Small)
    local width = (inner - 10) * 1.7
    local title = fit(page.title or "", width, UIFont.Small)
    self:drawTextCentre(title, self.cx, self.cy - inner * 0.62, c.dim.r, c.dim.g, c.dim.b, fade, UIFont.Small)
    local center = hot and ring[hot] and ring[hot].name or (#ring == 0 and getText("IGUI_RVFRadial_Nothing"))
    if center then
        local font = UIFont.Medium
        local rows = lines(center, width, font, 2)
        local mh = getTextManager():getFontHeight(font)
        local y = self.cy - (#rows * mh) / 2
        for _, row in ipairs(rows) do
            self:drawTextCentre(row, self.cx, y, c.text.r, c.text.g, c.text.b, fade, font)
            y = y + mh
        end
    end
    local hint = #self.stack > 1 and getText("IGUI_RVFRadial_Back") or getText("IGUI_RVFRadial_Close")
    if not hot then
        self:drawTextCentre(hint, self.cx, self.cy + inner * 0.62 - small, c.accent.r, c.accent.g, c.accent.b, fade, UIFont.Small)
    end
    self:showTip(hot and ring[hot] or nil)
end

function Menu:back()
    if #self.stack > 1 then
        table.remove(self.stack)
    else
        self:close()
    end
end

function Menu:activate(index)
    local ring = self:ring()
    local entry = index and ring[index]
    if not entry then
        self:back()
        return
    end
    if entry.more then
        local page = self:top()
        page.offset = (page.offset + PER_RING - 1) % #page.items
        return
    end
    if entry.children then
        self.stack[#self.stack + 1] = { title = entry.name, items = entry.children, offset = 0 }
        self.clickMode = true
        return
    end
    if not entry.enabled then return end
    self:close()
    R.Gather.run(entry, self.root, self.player)
end

function Menu:keyHeld()
    local key = self.holdKey
    if not key or key == 0 then return false end
    if key >= 10000 then
        return Mouse.isButtonDown(key - 10000)
    end
    return isKeyDown(key)
end

function Menu:update()
    ISPanelJoypad.update(self)
    if self.player:isDead() or isKeyDown(Keyboard.KEY_ESCAPE) then
        self:close()
        return
    end
    if not self.clickMode and not self:keyHeld() then
        if now() - self.openedAt < R.options.holdMs then
            self.clickMode = true
        else
            self:activate(self.hot)
            self.clickMode = true
        end
    end
end

function Menu:onMouseDown()
    self.clickMode = true
    self:activate(self.hot)
    return true
end

function Menu:onMouseUp() return true end
function Menu:onMouseDownOutside() return true end
function Menu:onRightMouseDown()
    self:back()
    return true
end
function Menu:onRightMouseUp() return true end
function Menu:onMouseWheel(del)
    local page = self:top()
    if #page.items > PER_RING then
        page.offset = (page.offset + (del > 0 and 1 or -1) * (PER_RING - 1)) % #page.items
    end
    return true
end

function Menu:close()
    self:showTip(nil)
    self:setVisible(false)
    self:removeFromUIManager()
    if R.current == self then R.current = nil end
end

function R.isOpen()
    return R.current ~= nil and R.current:isVisible()
end

function R.close()
    if R.current then R.current:close() end
end

function R.show(player, page, cx, cy, holdKey)
    R.close()
    local menu = Menu:new(player, page, cx, cy, holdKey)
    menu:initialise()
    menu:instantiate()
    menu:addToUIManager()
    menu:setAlwaysOnTop(true)
    R.current = menu
    return menu
end
