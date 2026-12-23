require "ISUI/ISRadialMenu"
require "ISUI/ISTextEntryBox"
require "RVFRadial/Core"
require "RVFRadial/Gather"
require "RVFRadial/Learn"

local R = RVFRadial

local Menu = ISRadialMenu:derive("RVFRadialMenu")
R.MenuClass = Menu

local PER_RING = 8
local SLOTS_OF = { [4] = { 1, 2, 3, 4 }, [8] = { 1, 3, 5, 7, 2, 4, 6, 8 } }
local OPEN_MS = 120
local WALK_AWAY = 2
local LONGEST_FRAME_MS = 50
local SETTLE_MS = 60
local TOAST_MS = 2200
local WHITE = { r = 1, g = 1, b = 1 }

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

function Menu:addToUIManager()
    ISUIElement.addToUIManager(self)
end

local function interfaceSteers()
    local ui = ViewpointUI
    if not (ui and ui.Native and ui.Native.setRadial and ui.Settings and ui.Bridge and ui.Controller) then return nil end
    if ui.Settings.get("radialMouse") ~= true or not ui.Bridge.ready() then return nil end
    if ui.Bridge.call("cursorFree", false) == true or (ui.Hub and ui.Hub.isOpen()) then return nil end
    if not ui.Controller.isActive() then return nil end
    return ui.Native.setRadial
end

function Menu:steer(active)
    local setRadial = active and interfaceSteers()
    if not setRadial then
        if self.steering then pcall(ViewpointUI.Native.setRadial, false, 0, 0, 0, 0) end
        self.steering = false
        return
    end
    self.steering = true
    local box = self.searchBox
    local reach = math.max(self.outer + self.labelGap + self.labelWidth / 2,
        box and (box:getY() + box:getHeight() - self.cy + 10) or 0)
    pcall(setRadial, true, self:getAbsoluteX() + self.cx, self:getAbsoluteY() + self.cy, 0, reach)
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
    o.watchedAt = o.openedAt
    o.heldMs = 0
    o.centred = false
    o.pointed = false
    local scale = math.max(1, getTextManager():getFontHeight(UIFont.Small) / 15) * (R.options.size or 160) / 100
    scale = math.min(scale, (math.min(w, h) / 2 - 60) / 215)
    o.scale = scale
    o.font = scale >= 1.3 and UIFont.Medium or UIFont.Small
    o.bigFont = scale >= 1.3 and UIFont.Large or UIFont.Medium
    o.inner = math.floor(62 * scale)
    o.outer = math.floor(150 * scale)
    o.labelGap = math.floor(14 * scale)
    o.labelWidth = math.floor(220 * scale)
    o.searchGap = math.floor(40 * scale) + getTextManager():getFontHeight(o.font)
    local reach = o.outer + o.labelGap + o.labelWidth * 0.5
    o.cx = math.max(reach, math.min(w - reach, (cx or (x + w / 2)) - x))
    o.cy = math.max(o.outer + 40, math.min(h - o.outer - o.searchGap - 40, (cy or (y + h / 2)) - y))
    o.startX, o.startY = player:getX(), player:getY()
    return o
end

function Menu:addSearch()
    local fontH = getTextManager():getFontHeight(self.font)
    local width = math.floor(240 * self.scale)
    local box = ISTextEntryBox:new("", self.cx - width / 2, self.cy + self.outer + self.searchGap, width, fontH + 8)
    box.font = self.font
    box:initialise()
    box:instantiate()
    box:setClearButton(false)
    box.menu = self
    box.backgroundColor = { r = 0.07, g = 0.065, b = 0.06, a = 0.92 }
    box.borderColor = { r = 0.95, g = 0.55, b = 0.15, a = 0.6 }
    box.onTextChange = function(b) b.menu:search(b:getInternalText()) end
    box.onCommandEntered = function(b)
        local ring = b.menu:ring()
        b.menu:activate(ring[1] and not ring[1].more and 1 or nil)
    end
    self:addChild(box)
    self.searchBox = box
end

function Menu:search(text)
    local found = R.Learn.search(self.root, text)
    local top = self:top()
    if top.search then table.remove(self.stack) end
    if found then
        self.stack[#self.stack + 1] = { title = '"' .. tostring(text) .. '"', items = found, offset = 0, search = true }
        self.clickMode = true
    end
end

function Menu:toast(text)
    self.toastText = text
    self.toastUntil = now() + TOAST_MS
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
    for i = page.offset + 1, math.min(#items, page.offset + per) do
        shown[#shown + 1] = items[i]
    end
    shown[#shown + 1] = { name = getText("IGUI_RVFRadial_More", #items - #shown), more = true, enabled = true, icon = R.Icons.more }
    return shown
end

function Menu:slots(ring)
    local count = #ring <= 4 and 4 or 8
    return count, SLOTS_OF[count]
end

function Menu:angleOf(ring, i)
    local count, slots = self:slots(ring)
    return -math.pi / 2 + (slots[i] - 1) * 2 * math.pi / count, 2 * math.pi / count
end

function Menu:inDeadZone()
    local dx, dy = self:getMouseX() - self.cx, self:getMouseY() - self.cy
    return dx * dx + dy * dy < (self.inner * (R.options.deadZone or 55) / 100) ^ 2, dx, dy
end

function Menu:hovered(ring)
    local centre, dx, dy = self:inDeadZone()
    if centre or #ring == 0 then return nil end
    local count, slots = self:slots(ring)
    local step = 2 * math.pi / count
    local angle = math.atan2(dy, dx) + math.pi / 2 + step / 2
    if angle < 0 then angle = angle + 2 * math.pi end
    if angle >= 2 * math.pi then angle = angle - 2 * math.pi end
    local slot = math.min(count, math.floor(angle / step) + 1)
    for i = 1, #ring do
        if slots[i] == slot then return i end
    end
    return nil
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

local fitted = {}
local fittedCount = 0

local function fit(text, width, font)
    text = tostring(text)
    local key = tostring(font) .. "\0" .. width .. "\0" .. text
    local done = fitted[key]
    if done then return done end
    local tm = getTextManager()
    local out = text
    if tm:MeasureStringX(font, text) > width then
        while #out > 1 and tm:MeasureStringX(font, out .. "...") > width do out = out:sub(1, -2) end
        out = out .. "..."
    end
    if fittedCount > 2000 then fitted, fittedCount = {}, 0 end
    fitted[key] = out
    fittedCount = fittedCount + 1
    return out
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

function Menu:label(name, angle, r, entry, hot, c)
    local font = self.font
    local text = fit(name, self.labelWidth, font)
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
    local size = math.min(36 * self.scale, (self.outer - self.inner) * 0.42)
    local x, y = point(self.cx, self.cy, r, angle)
    local alpha = entry.enabled and 1 or 0.4
    if not entry.icon and entry.item and entry.item:getTex() then
        ISInventoryItem.renderItemIcon(self, entry.item, x - size / 2, y - size / 2, alpha, size, size)
        return true
    end
    if entry.icon == nil and not entry.iconTried then
        entry.iconTried = true
        entry.icon = R.Gather.iconFor(entry)
    end
    local tex = entry.icon
    if type(tex) == "string" then tex = getTexture(tex) end
    if not tex then return false end
    local tint = entry.tint or WHITE
    self:drawTextureScaledAspect(tex, x - size / 2, y - size / 2, size, size, alpha, tint.r, tint.g, tint.b)
    return true
end

-- A slice without a picture shows its number key in the picture's place.
function Menu:number(number, angle, r, c, alpha)
    local x, y = point(self.cx, self.cy, r, angle)
    self:drawTextCentre(tostring(number), x, y - getTextManager():getFontHeight(self.bigFont) / 2, c.r, c.g, c.b, alpha, self.bigFont)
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
        local x = self:getAbsoluteX() + self.cx + self.outer + self.labelGap + self.labelWidth + 20
        if x + (tip:getWidth() or 300) > getCore():getScreenWidth() then
            x = self:getAbsoluteX() + self.cx - self.outer - self.labelGap - self.labelWidth - 20 - (tip:getWidth() or 300)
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
    local gap = 0.025
    for i, entry in ipairs(ring) do
        local mid, step = self:angleOf(ring, i)
        local a0, a1 = mid - step / 2 + gap, mid + step / 2 - gap
        local isHot = i == hot
        local fill = isHot and (entry.enabled and c.accent or c.warn) or (entry.enabled and c.row or c.panel)
        self:wedge(a0, a1, inner, outer, fill, (isHot and 0.88 or 0.80) * fade)
        self:wedge(a0, a1, outer - 3, outer, isHot and c.text or c.accent, (isHot and 0.9 or (entry.children and 0.55 or 0.18)) * fade)
        if entry.children or entry.more then self:arrow(mid, outer, isHot and c.accent or c.dim, 0.9 * fade) end
        local name = i .. "  " .. tostring(entry.name)
        if not self:icon(entry, mid, (inner + outer) / 2) then
            self:number(i, mid, (inner + outer) / 2, isHot and c.panel or (entry.enabled and c.dim or c.faint), fade)
            name = tostring(entry.name)
        end
        self:label(name, mid, outer + self.labelGap, entry, isHot, c)
    end

    self:disk(inner - 5, c.panel, 0.94 * fade)
    self:wedge(0, 2 * math.pi, inner - 7, inner - 5, c.accent, 0.6 * fade)
    local page = self:top()
    local small = getTextManager():getFontHeight(self.font)
    local width = (inner - 10) * 1.7
    local hotEntry = hot and ring[hot] or nil
    local title = fit((hotEntry and hotEntry.path) or page.title or "", width, self.font)
    self:drawTextCentre(title, self.cx, self.cy - inner * 0.62, c.dim.r, c.dim.g, c.dim.b, fade, self.font)
    local center = hotEntry and hotEntry.name or (#ring == 0 and getText(page.search and "IGUI_RVFRadial_NoMatch" or "IGUI_RVFRadial_Nothing"))
    local picture = not center and #self.stack == 1 and self.root.picture
    if picture then
        local size = inner * 0.62
        self:drawTextureScaledAspect(picture, self.cx - size / 2, self.cy - size / 2, size, size, fade, 1, 1, 1)
    end
    if center then
        local font = self.bigFont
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
        self:drawTextCentre(hint, self.cx, self.cy + inner * 0.62 - small, c.accent.r, c.accent.g, c.accent.b, fade, self.font)
    end
    if self.searchBox and self.searchBox:getInternalText() == "" and not self.searchBox:isFocused() then
        self:drawTextCentre(getText("IGUI_RVFRadial_Search"), self.cx, self.cy + self.outer + self.searchGap + 4, c.dim.r, c.dim.g, c.dim.b, fade, self.font)
    end
    if self.toastText and now() < self.toastUntil then
        local tw = getTextManager():MeasureStringX(self.font, self.toastText)
        local th = getTextManager():getFontHeight(self.font)
        local ty = self.cy - outer - self.labelGap - th * 3
        self:drawRect(self.cx - tw / 2 - 8, ty - 3, tw + 16, th + 6, 0.9, c.accent.r, c.accent.g, c.accent.b)
        self:drawTextCentre(self.toastText, self.cx, ty, c.panel.r, c.panel.g, c.panel.b, 1, self.font)
    end
    self:showTip(hotEntry)
end

function Menu:back()
    if #self.stack > 1 then
        if table.remove(self.stack).search and self.searchBox then self.searchBox:setText("") end
    else
        self:close("nothing picked")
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
        self:nextPage(1)
        return
    end
    if entry.children then
        self.stack[#self.stack + 1] = { title = entry.name, items = entry.children, offset = 0 }
        self.clickMode = true
        return
    end
    if not entry.enabled then return end
    self:close("picked " .. tostring(entry.name))
    R.Learn.used(self.root.kind, entry.name)
    R.Gather.run(entry, self.root, self.player)
end

function Menu:nextPage(direction)
    local page = self:top()
    local per = PER_RING - 1
    if #page.items > PER_RING then
        local pages = math.ceil(#page.items / per)
        local index = page.offset / per + direction
        page.offset = (index - math.floor(index / pages) * pages) * per
    end
end

function Menu:mark(index, mark)
    local entry = self:ring()[index]
    if not entry or entry.more or entry.children or entry.listing then return false end
    local state = R.Learn.toggle(self.root.kind, entry.name, mark)
    local word = (state == "pin" and "IGUI_RVFRadial_Pinned") or (state == "hide" and "IGUI_RVFRadial_HiddenNow")
        or (mark == "pin" and "IGUI_RVFRadial_Unpinned") or "IGUI_RVFRadial_Shown"
    self:toast(getText(word))
    R.Learn.arrange(self.root)
    self.stack = { self.stack[1] }
    self.stack[1].items = self.root.items
    if self.searchBox then self.searchBox:setText("") end
    return true
end

function Menu:walkedAway()
    if not R.options.closeWhenMoving or self.player:getVehicle() then return false end
    local dx, dy = self.player:getX() - self.startX, self.player:getY() - self.startY
    if dx * dx + dy * dy > WALK_AWAY * WALK_AWAY then return true end
    return self.player:isSprinting()
end

function Menu:keyHeld()
    local key = self.holdKey
    if not key or key == 0 then return false end
    if key >= 10000 then
        return Mouse.isButtonDown(key - 10000)
    end
    return isKeyDown(key)
end

-- The pointer may rest on a slice, or still jump, when the ring opens. Letting go of the key picks a slice only once the player has pointed.
function Menu:watchPointer()
    local x, y = self:getMouseX(), self:getMouseY()
    local centre = self:inDeadZone()
    self.centred = self.centred or centre
    if self.heldMs <= SETTLE_MS then
        self.restX, self.restY = x, y
    elseif not centre then
        local dx, dy = x - self.restX, y - self.restY
        self.pointed = self.pointed or self.centred or dx * dx + dy * dy > (self.inner * 0.2) ^ 2
    end
end

function Menu:letGo()
    self.clickMode = true
    local rawRoot = self.root.raw and #self.stack == 1
    if self.heldMs >= R.options.holdMs and self.pointed and not rawRoot then
        self:activate(self:hovered(self:ring()))
    end
end

-- Runs every game tick: the game calls an element's update only ten times a second, too rarely to tell a tap from a hold.
-- A slow frame counts for LONGEST_FRAME_MS at most, or a stutter would turn a tap into a hold.
function Menu:watchKey()
    if not self:keyHeld() then
        self.keyLetGo = true
        if not self.clickMode then self:letGo() end
        return
    end
    if self.clickMode then return end
    local t = now()
    self.heldMs = self.heldMs + math.min(t - self.watchedAt, LONGEST_FRAME_MS)
    self.watchedAt = t
    self:watchPointer()
end

function Menu:update()
    ISPanelJoypad.update(self)
    if self.player:isDead() then return self:close("player died") end
    if self:walkedAway() then return self:close("walked away or sprinting") end
    local hotbar = getPlayerHotbar and getPlayerHotbar(self.playerNum)
    if hotbar then hotbar.radialWasVisible = true end
    self:steer(true)
end

function Menu:overSearch(margin)
    local box = self.searchBox
    if not box then return false end
    margin = margin or 0
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= box:getX() - margin and mx <= box:getX() + box:getWidth() + margin
        and my >= box:getY() - margin and my <= box:getY() + box:getHeight() + margin
end

function Menu:withinReach()
    local dx, dy = self:getMouseX() - self.cx, self:getMouseY() - self.cy
    local reach = self.outer + self.labelGap + self.labelWidth * 0.6
    return dx * dx + dy * dy <= reach * reach and not self:overSearch(math.floor(16 * self.scale))
end

local function isNumberKey(key)
    return key >= Keyboard.KEY_1 and key <= Keyboard.KEY_0
end

function Menu:isKeyConsumed(key)
    if self.searchBox and self.searchBox:isFocused() then return key == Keyboard.KEY_ESCAPE end
    return key == Keyboard.KEY_ESCAPE or key == R.options.key or isNumberKey(key)
end

function Menu:numberKey(key)
    if self.searchBox and self.searchBox:isFocused() then return end
    local last = self.lastNumber
    if last and last.key == key and now() - last.at < 150 then return end
    self.lastNumber = { key = key, at = now() }
    local slice = key - Keyboard.KEY_1 + 1
    if slice >= 9 then
        self:nextPage(1)
    elseif slice <= #self:ring() then
        self.clickMode = true
        self:activate(slice)
    end
end

function Menu:onKeyPress(key)
    if self.searchBox and self.searchBox:isFocused() then return end
    if isNumberKey(key) then
        self:numberKey(key)
    elseif key == R.options.key and self.keyLetGo then
        self:close("key pressed again")
    end
end

function Menu:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then
        if self.searchBox and self.searchBox:isFocused() and self.searchBox:getInternalText() ~= "" then
            self.searchBox:setText("")
            self:search("")
        else
            self:close("Esc")
        end
    end
end

function Menu:onMouseDown()
    self.clickMode = true
    if self:overSearch() then
        self.searchBox:focus()
        return true
    end
    if self.searchBox and self.searchBox:isFocused() then self.searchBox:unfocus() end
    if not self:withinReach() then return true end
    if isShiftKeyDown() and self.hot and self:mark(self.hot, "pin") then return true end
    self:activate(self.hot)
    return true
end

function Menu:onMouseUp() return true end
function Menu:onMouseDownOutside() return true end
function Menu:onRightMouseDown()
    if isShiftKeyDown() and self.hot and self:mark(self.hot, "hide") then return true end
    self:back()
    return true
end
function Menu:onRightMouseUp() return true end
function Menu:onMouseWheel(del)
    self:nextPage(del > 0 and 1 or -1)
    return true
end

function Menu:close(why)
    R.closedAt = now()
    R.log("closed after " .. (R.closedAt - self.openedAt) .. " ms: " .. (why or "by other code"))
    self:steer(false)
    if self.searchBox and self.searchBox:isFocused() then self.searchBox:unfocus() end
    self:showTip(nil)
    self:setVisible(false)
    self:removeFromUIManager()
    if R.current == self then R.current = nil end
end

function R.isOpen()
    return R.current ~= nil and R.current:isVisible()
end

function R.close(why)
    if R.current then R.current:close(why) end
end

Events.OnTick.Add(function()
    if R.isOpen() then R.current:watchKey() end
end)

function R.show(player, page, cx, cy, holdKey)
    R.close("replaced by a new one")
    local menu = Menu:new(player, page, cx, cy, holdKey)
    menu:initialise()
    menu:instantiate()
    menu:addSearch()
    menu:setWantKeyEvents(true)
    menu:addToUIManager()
    menu:setAlwaysOnTop(true)
    R.current = menu
    R.log("opened: " .. tostring(page.title) .. ", " .. #page.items .. " entries, " .. (holdKey and holdKey < 10000 and "by key" or "by right click"))
    if page.suggest then menu:toast(getText("IGUI_RVFRadial_Suggest", page.suggest.name)) end
    return menu
end
