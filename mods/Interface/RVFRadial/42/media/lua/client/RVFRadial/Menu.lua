require "ISUI/ISRadialMenu"
require "ISUI/ISTextEntryBox"
require "RVFRadial/Core"
require "RVFRadial/Topics"
require "RVFRadial/Gather"
require "RVFRadial/Learn"

local R = RVFRadial

local Menu = ISRadialMenu:derive("RVFRadialMenu")
R.MenuClass = Menu

-- Radii and letter heights for a screen 900 pixels high; they grow and shrink with it.
local SCREEN = 900
local CENTRE, RING_FROM, RING_TO, ARC_FROM, ARC_TO, REACH = 80, 86, 192, 198, 338, 356
local RING_PICTURE, ARC_PICTURE, CENTRE_PICTURE = 40, 48, 46
local RING_TEXT, ARC_TEXT, CENTRE_TEXT = 19, 23, 25
local DEFAULT_SIZE = 160

local PER_ARC = 10
local WIDEST, ARC_SPAN = math.rad(34), math.rad(320)
local GAP = math.rad(0.5)
local SECTOR = 2 * math.pi / #R.Topics.categories

local OPEN_MS = 120
local WALK_AWAY = 2
local LONGEST_FRAME_MS = 50
local SETTLE_MS = 60
local TOAST_MS = 2200
-- The pointer crosses other categories on its way out to an action; resting on one, or taking this long, opens it.
local REST_MS, CROSS_MS = 70, 250

local COLORS = {
    panel = { r = 0.085, g = 0.09, b = 0.098 },
    text = { r = 0.93, g = 0.92, b = 0.88 },
    quiet = { r = 0.64, g = 0.64, b = 0.61 },
    off = { r = 0.60, g = 0.60, b = 0.57 },
    empty = { r = 0.42, g = 0.42, b = 0.41 },
    accent = { r = 0.94, g = 0.69, b = 0.30 },
    danger = { r = 0.86, g = 0.31, b = 0.26 },
}
local WHITE = { r = 1, g = 1, b = 1 }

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
    local reach = math.max(REACH * self.scale, box and (box:getY() + box:getHeight() - self.cy + 10) or 0)
    pcall(setRadial, true, self:getAbsoluteX() + self.cx, self:getAbsoluteY() + self.cy, 0, reach)
end

-- The largest of the game's letters that is no higher than wanted.
local function fontFor(height)
    local best = UIFont.Small
    for _, font in ipairs({ UIFont.Medium, UIFont.Large }) do
        if getTextManager():getFontHeight(font) <= height then best = font end
    end
    return best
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
    o.holdKey = holdKey
    o.clickMode = holdKey == nil
    o.openedAt = now()
    o.watchedAt = o.openedAt
    o.followedAt = o.openedAt
    o.heldMs = 0
    o.centred = false
    o.pointed = false
    local searchHeight = getTextManager():getFontHeight(UIFont.Medium) + 8
    local wanted = h / SCREEN * (R.options.size or DEFAULT_SIZE) / DEFAULT_SIZE
    o.scale = math.min(wanted, (h / 2 - searchHeight - 12) / REACH, (w / 2 - 8) / REACH)
    o.ringFont = fontFor(RING_TEXT * o.scale)
    o.arcFont = fontFor(ARC_TEXT * o.scale)
    o.centreFont = fontFor(CENTRE_TEXT * o.scale)
    o.font = UIFont.Medium
    local reach = REACH * o.scale
    o.cx = math.max(reach, math.min(w - reach, (cx or (x + w / 2)) - x))
    -- Behind the wheel the search box goes above the rings, clear of the speedometer.
    o.searchAbove = player:getVehicle() ~= nil
    local above, below = o.searchAbove and searchHeight + 8 or 0, o.searchAbove and 0 or searchHeight + 8
    o.cy = math.max(reach + above, math.min(h - reach - below, (cy or (y + h / 2)) - y))
    o.startX, o.startY = player:getX(), player:getY()
    o:openCategory(page.context)
    return o
end

function Menu:addSearch()
    local fontH = getTextManager():getFontHeight(self.font)
    local width = math.floor(260 * self.scale)
    local reach = REACH * self.scale
    local y = self.searchAbove and self.cy - reach - fontH - 8 or self.cy + reach
    local box = ISTextEntryBox:new("", self.cx - width / 2, y, width, fontH + 8)
    box.font = self.font
    box:initialise()
    box:instantiate()
    box:setClearButton(false)
    box.menu = self
    box.backgroundColor = { r = COLORS.panel.r, g = COLORS.panel.g, b = COLORS.panel.b, a = 0.92 }
    box.borderColor = { r = COLORS.accent.r, g = COLORS.accent.g, b = COLORS.accent.b, a = 0.6 }
    box.onTextChange = function(b) b.menu:search(b:getInternalText()) end
    box.onCommandEntered = function(b)
        if b.menu.found and b.menu:arc()[1] then b.menu:activate(b.menu:arc()[1]) end
    end
    self:addChild(box)
    self.searchBox = box
end

function Menu:search(text)
    local found = R.Learn.search(self.root, text)
    self.found = found and { items = found, offset = 0 } or nil
    self.path = {}
    if found then self.clickMode = true end
end

function Menu:endSearch()
    self.found = nil
    if self.searchBox and self.searchBox:getInternalText() ~= "" then self.searchBox:setText("") end
end

function Menu:toast(text)
    self.toastText = text
    self.toastUntil = now() + TOAST_MS
end

function Menu:openCategory(id)
    if id ~= self.category or not self.path or #self.path > 0 then self.offset = 0 end
    self.category = id
    self.path = {}
end

function Menu:has(id)
    local entries = self.root.shown[id]
    return entries ~= nil and #entries > 0
end

-- What the outer arc shows now: found actions, the folder last opened, or the open category.
function Menu:level()
    local folder = self.path[#self.path]
    if folder then return folder end
    if self.found then return self.found end
    self.base = self.base or {}
    self.base.items, self.base.offset = self.root.shown[self.category] or {}, self.offset or 0
    return self.base
end

function Menu:arc()
    local level = self:level()
    local items = level.items
    if #items <= PER_ARC then return items end
    local shown = {}
    local per = PER_ARC - 1
    for i = level.offset + 1, math.min(#items, level.offset + per) do shown[#shown + 1] = items[i] end
    shown[#shown + 1] = { name = getText("IGUI_RVFRadial_More", #items - #shown), more = true, enabled = true, picture = "more" }
    return shown
end

local function directionOf(id)
    for i, category in ipairs(R.Topics.categories) do
        if category.id == id then return (i - 1) * SECTOR end
    end
    return 0
end

-- The middle of an action on the arc, clockwise from the top, and how wide it is. The first one lies straight out from its
-- category and the next ones beside it by turns, so none of them moves when others are added.
function Menu:arcAngle(i, count)
    local width = math.min(WIDEST, ARC_SPAN / count)
    local middle = self.found and 0 or directionOf(self.category)
    local away = math.floor(i / 2)
    return middle + (away * 2 == i and away or -away) * width, width
end

local function turn(angle)
    while angle > math.pi do angle = angle - 2 * math.pi end
    while angle < -math.pi do angle = angle + 2 * math.pi end
    return angle
end

function Menu:pointer()
    local dx, dy = self:getMouseX() - self.cx, self:getMouseY() - self.cy
    return math.sqrt(dx * dx + dy * dy) / self.scale, math.atan2(dx, -dy)
end

local function categoryAt(angle)
    for i, category in ipairs(R.Topics.categories) do
        if math.abs(turn(angle - (i - 1) * SECTOR)) <= SECTOR / 2 then return category.id end
    end
    return nil
end

function Menu:arcItemAt(angle)
    local arc = self:arc()
    for i, entry in ipairs(arc) do
        local middle, width = self:arcAngle(i, #arc)
        if math.abs(turn(angle - middle)) < width / 2 then return entry, i end
    end
    return nil
end

function Menu:inCentre()
    return self:pointer() < CENTRE
end

function Menu:rests(id, distance, angle, elapsed)
    if self.crossing ~= id then
        self.crossing, self.crossedMs, self.restedMs = id, 0, 0
    else
        self.crossedMs = self.crossedMs + elapsed
        local out = distance - self.lastDistance
        local aside = math.abs(turn(angle - self.lastAngle)) * distance
        if out > 0 and out > aside / 2 then self.restedMs = 0 else self.restedMs = self.restedMs + elapsed end
    end
    return self.restedMs >= REST_MS or self.crossedMs >= CROSS_MS
end

-- Opens the category the pointer rests on, and says what it points at: an action, a category or the centre.
function Menu:follow()
    local t = now()
    local elapsed = math.min(t - self.followedAt, LONGEST_FRAME_MS)
    self.followedAt = t
    local distance, angle = self:pointer()
    self.hot, self.hotIndex, self.hotCategory = nil, nil, nil
    local crossing
    if distance < CENTRE then
        self.onArc = false
    else
        if distance >= (RING_TO + ARC_FROM) / 2 then self.hot, self.hotIndex = self:arcItemAt(angle) end
        local id = categoryAt(angle)
        if self.hot then
            self.onArc = true
        elseif self:has(id) then
            if distance < ARC_FROM then
                self.onArc = false
                self.hotCategory = id
            end
            if not self.onArc and not self.found and id ~= self.category then crossing = id end
        end
    end
    if crossing then
        if self:rests(crossing, distance, angle, elapsed) then
            self:openCategory(crossing)
            crossing = nil
        end
    end
    if not crossing then self.crossing = nil end
    self.lastDistance, self.lastAngle = distance, angle
end

local function point(cx, cy, radius, angle)
    return cx + radius * math.sin(angle), cy - radius * math.cos(angle)
end

function Menu:wedge(a0, a1, r0, r1, c, alpha)
    local parts = math.max(2, math.ceil((a1 - a0) / 0.1))
    local step = (a1 - a0) / parts
    r0, r1 = r0 * self.scale, r1 * self.scale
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
    radius = radius * self.scale
    for k = 0, parts - 1 do
        local x2, y2 = point(self.cx, self.cy, radius, k * 2 * math.pi / parts)
        local x3, y3 = point(self.cx, self.cy, radius, (k + 1) * 2 * math.pi / parts)
        self.javaObject:DrawPolygon(nil, self.cx, self.cy, x2, y2, x3, y3, self.cx, self.cy, c.r, c.g, c.b, alpha)
    end
end

function Menu:arrow(angle, c, alpha)
    local half, from, tip = 10 * self.scale, ARC_TO * self.scale + 4, (ARC_TO + 12) * self.scale
    local x, y = point(self.cx, self.cy, from, angle)
    local sideX, sideY = half * math.cos(angle), half * math.sin(angle)
    local tipX, tipY = point(self.cx, self.cy, tip, angle)
    self.javaObject:DrawPolygon(nil, x - sideX, y - sideY, tipX, tipY, tipX, tipY, x + sideX, y + sideY, c.r, c.g, c.b, alpha)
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

-- Text rows, centred on x and starting at y.
function Menu:rows(rows, x, y, font, c, alpha)
    local height = getTextManager():getFontHeight(font)
    for i, row in ipairs(rows) do
        self:drawTextCentre(row, x, y + (i - 1) * height, c.r, c.g, c.b, alpha, font)
    end
end

function Menu:drawPicture(texture, x, y, size, c, alpha)
    self:drawTextureScaledAspect(texture, x - size / 2, y - size / 2, size, size, alpha, c.r, c.g, c.b)
end

local function givenIcon(entry)
    if entry.iconTried == nil then
        entry.iconTried = true
        entry.icon = entry.icon or R.Gather.iconFor(entry)
        if type(entry.icon) == "string" then entry.icon = getTexture(entry.icon) end
    end
    return entry.icon
end

-- An item shows itself, a known action its picture from our set, anything else what its mod gave it.
function Menu:picture(entry, x, y, size, ink, alpha, category)
    if entry.item and entry.item:getTex() then
        ISInventoryItem.renderItemIcon(self, entry.item, x - size / 2, y - size / 2, entry.enabled and alpha or alpha * 0.4, size, size)
        return
    end
    if not entry.pictured then
        entry.pictured = true
        entry.picture = R.Topics.of(entry)
    end
    local texture = R.Topics.texture(entry.picture)
    if texture then return self:drawPicture(texture, x, y, size, ink, alpha) end
    texture = givenIcon(entry)
    if texture then return self:drawPicture(texture, x, y, size, entry.tint or WHITE, entry.enabled and alpha or alpha * 0.4) end
    self:drawPicture(R.Topics.texture(category.unknown or category.picture), x, y, size, ink, alpha * 0.6)
end

function Menu:drawCategory(category, fade)
    local s = self.scale
    local angle = directionOf(category.id)
    local filled, open = self:has(category.id), category.id == self.category and not self.found
    self:wedge(angle - SECTOR / 2 + GAP, angle + SECTOR / 2 - GAP, RING_FROM, RING_TO,
        open and category.color or COLORS.panel, (open and 0.95 or filled and 0.92 or 0.75) * fade)
    if self.hotCategory == category.id and not open then
        self:wedge(angle - SECTOR / 2 + GAP, angle + SECTOR / 2 - GAP, RING_FROM, RING_TO, category.color, 0.25 * fade)
    end
    local x, y = point(self.cx, self.cy, (RING_FROM + RING_TO) / 2 * s, angle)
    local ink = open and COLORS.panel or filled and category.color or COLORS.empty
    self:drawPicture(R.Topics.texture(category.picture), x, y - 11 * s, RING_PICTURE * s, ink, fade)
    local word = open and COLORS.panel or filled and COLORS.text or COLORS.empty
    self:rows({ getText("IGUI_RVFRadial_Category_" .. category.id) }, x, y + 9 * s, self.ringFont, word, fade)
end

function Menu:drawAction(entry, i, count, category, fade)
    local s = self.scale
    local angle, width = self:arcAngle(i, count)
    local a0, a1 = angle - width / 2 + GAP, angle + width / 2 - GAP
    local hot = i == self.hotIndex
    if hot then
        self:wedge(a0, a1, ARC_FROM, ARC_TO, entry.enabled and category.color or COLORS.danger, (entry.enabled and 1 or 0.35) * fade)
    else
        self:wedge(a0, a1, ARC_FROM, ARC_TO, COLORS.panel, 0.90 * fade)
        self:wedge(a0, a1, ARC_TO - 5, ARC_TO, category.color, (entry.enabled and 0.85 or 0.3) * fade)
    end
    local ink = not entry.enabled and COLORS.off or hot and COLORS.panel or COLORS.text
    local radius = (ARC_FROM + ARC_TO) / 2
    local x, y = point(self.cx, self.cy, radius * s, angle)
    local font = self.arcFont
    local room = math.min(2 * radius * math.sin(width / 2) - 8, ARC_TO - ARC_FROM - 12) * s
    local rows = lines(R.Learn.nameOf(entry), room, font, 3)
    local size = ARC_PICTURE * s
    local top = y - (size + #rows * getTextManager():getFontHeight(font)) / 2
    self:picture(entry, x, top + size / 2, size, ink, fade, category)
    self:rows(rows, x, top + size, font, ink, fade)
    if entry.children or entry.more then self:arrow(angle, category.color, fade) end
end

local function reasonOf(entry)
    if entry.enabled then return nil end
    return tostring(entry.name):match("%((.+)%)$")
end

function Menu:drawCentre(category, fade)
    local s = self.scale
    self:disk(CENTRE, COLORS.panel, 0.96 * fade)
    local hot = self.hot
    local font, small = self.centreFont, self.ringFont
    local width = CENTRE * 1.75 * s
    if hot then
        self:picture(hot, self.cx, self.cy - 32 * s, CENTRE_PICTURE * s, hot.enabled and category.color or COLORS.off, fade, category)
        local reason = reasonOf(hot)
        if reason then
            self:rows(lines(reason, width, small, 3), self.cx, self.cy - 4 * s, small, COLORS.danger, fade)
        else
            self:rows(lines(R.Learn.nameOf(hot), width, font, 2), self.cx, self.cy - 4 * s, font, hot.enabled and COLORS.text or COLORS.quiet, fade)
        end
        return
    end
    local folder = self.path[#self.path]
    local title = folder and folder.title or self.found and '"' .. self.searchBox:getInternalText() .. '"' or self.root.title
    local picture = not folder and not self.found and self.root.picture
    if picture then
        self:drawPicture(picture, self.cx, self.cy - 34 * s, CENTRE_PICTURE * s, WHITE, fade)
    else
        self:drawPicture(R.Topics.texture(self.found and "search" or category.picture), self.cx, self.cy - 34 * s, CENTRE_PICTURE * s, category.color, fade)
    end
    if #self:arc() == 0 then title = getText(self.found and "IGUI_RVFRadial_NoMatch" or "IGUI_RVFRadial_Nothing") end
    local rows = lines(title, width, small, 2)
    self:rows(rows, self.cx, self.cy - 6 * s, small, COLORS.text, fade)
    local hint = getText((folder or self.found) and "IGUI_RVFRadial_Back" or "IGUI_RVFRadial_Close")
    self:rows({ hint }, self.cx, self.cy + 42 * s, small, COLORS.accent, fade)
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
        local x = self:getAbsoluteX() + self.cx + REACH * self.scale + 12
        if x + (tip:getWidth() or 300) > getCore():getScreenWidth() then
            x = self:getAbsoluteX() + self.cx - REACH * self.scale - 12 - (tip:getWidth() or 300)
        end
        tip:setDesiredPosition(math.max(0, x), self:getAbsoluteY() + self.cy - ARC_TO * self.scale)
    end
end

function Menu:drawToast()
    if not self.toastText or now() >= self.toastUntil then return end
    local width = getTextManager():MeasureStringX(self.font, self.toastText)
    local height = getTextManager():getFontHeight(self.font)
    local reach = REACH * self.scale
    local y = self.searchAbove and self.cy + reach + 6 or math.max(4, self.cy - reach - height - 6)
    local c = COLORS.accent
    self:drawRect(self.cx - width / 2 - 8, y - 3, width + 16, height + 6, 0.9, c.r, c.g, c.b)
    self:rows({ self.toastText }, self.cx, y, self.font, COLORS.panel, 1)
end

function Menu:prerender()
end

function Menu:render()
    self:follow()
    local fade = 0.35 + 0.65 * math.min(1, (now() - self.openedAt) / OPEN_MS)
    local category = R.Topics.category(self.category)
    local arc = self:arc()
    self:disk((RING_TO + ARC_FROM) / 2, COLORS.panel, 0.55 * fade)
    for i, entry in ipairs(arc) do self:drawAction(entry, i, #arc, self.found and R.Topics.category(entry.category) or category, fade) end
    for _, each in ipairs(R.Topics.categories) do self:drawCategory(each, fade) end
    self:drawCentre(self.found and self.hot and R.Topics.category(self.hot.category) or category, fade)
    local box = self.searchBox
    if box and box:getInternalText() == "" and not box:isFocused() then
        self:rows({ getText("IGUI_RVFRadial_Search") }, self.cx, box:getY() + 4, self.font, COLORS.quiet, fade)
    end
    self:drawToast()
    self:showTip(self.hot)
end

function Menu:back()
    if #self.path > 0 then
        table.remove(self.path)
    elseif self.found then
        self:endSearch()
    else
        self:close("nothing picked")
    end
end

function Menu:activate(entry)
    if not entry then return self:back() end
    if entry.more then return self:nextPage(1) end
    if entry.children then
        self.path[#self.path + 1] = { title = R.Learn.nameOf(entry), items = entry.children, offset = 0 }
        self.clickMode = true
        return
    end
    if not entry.enabled then return end
    self:close("picked " .. tostring(entry.name))
    R.Learn.used(self.root.kind, entry.name)
    R.Gather.run(entry, self.root, self.player)
end

function Menu:nextPage(direction)
    local level = self:level()
    if #level.items <= PER_ARC then return end
    local per = PER_ARC - 1
    local pages = math.ceil(#level.items / per)
    local index = level.offset / per + direction
    level.offset = (index - math.floor(index / pages) * pages) * per
    if level == self.base then self.offset = level.offset end
end

function Menu:mark(entry, mark)
    if entry.more or entry.children or entry.listing then return false end
    local state = R.Learn.toggle(self.root.kind, entry.name, mark)
    local word = (state == "pin" and "IGUI_RVFRadial_Pinned") or (state == "hide" and "IGUI_RVFRadial_HiddenNow")
        or (mark == "pin" and "IGUI_RVFRadial_Unpinned") or "IGUI_RVFRadial_Shown"
    self:toast(getText(word))
    R.Learn.arrange(self.root)
    self:endSearch()
    self:openCategory(self:has(self.category) and self.category or "more")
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

-- The pointer may rest on an action, or still jump, when the menu opens. Letting go of the key picks only once the player has pointed.
function Menu:watchPointer()
    local x, y = self:getMouseX(), self:getMouseY()
    local centre = self:inCentre()
    self.centred = self.centred or centre
    if self.heldMs <= SETTLE_MS then
        self.restX, self.restY = x, y
    elseif not centre then
        local dx, dy = x - self.restX, y - self.restY
        self.pointed = self.pointed or self.centred or dx * dx + dy * dy > (CENTRE * self.scale * 0.2) ^ 2
    end
end

-- Letting go over an action picks it, over a category opens it, and back in the centre closes the menu.
function Menu:letGo()
    self.clickMode = true
    if self.heldMs < R.options.holdMs or not self.pointed then return end
    self:follow()
    if self.hot or self:inCentre() then return self:activate(self.hot) end
    local _, angle = self:pointer()
    local id = categoryAt(angle)
    if self:has(id) then self:openCategory(id) end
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
    return self:pointer() <= REACH and not self:overSearch(math.floor(16 * self.scale))
end

local function isNumberKey(key)
    return key >= Keyboard.KEY_1 and key <= Keyboard.KEY_0
end

function Menu:isKeyConsumed(key)
    if self.searchBox and self.searchBox:isFocused() then return key == Keyboard.KEY_ESCAPE end
    return key == Keyboard.KEY_ESCAPE or key == R.options.key or isNumberKey(key)
end

-- 1 to 9 pick from the arc as it is shown, 0 turns its page.
function Menu:numberKey(key)
    if self.searchBox and self.searchBox:isFocused() then return end
    local last = self.lastNumber
    if last and last.key == key and now() - last.at < 150 then return end
    self.lastNumber = { key = key, at = now() }
    local number = key - Keyboard.KEY_1 + 1
    if number > 9 then return self:nextPage(1) end
    local entry = self:arc()[number]
    if entry then
        self.clickMode = true
        self:activate(entry)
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
    if key ~= Keyboard.KEY_ESCAPE then return end
    if self.found then self:endSearch() else self:close("Esc") end
end

function Menu:onMouseDown()
    self.clickMode = true
    if self:overSearch() then
        self.searchBox:focus()
        return true
    end
    if self.searchBox and self.searchBox:isFocused() then self.searchBox:unfocus() end
    if not self:withinReach() then return true end
    self:follow()
    if self.hot then
        if not (isShiftKeyDown() and self:mark(self.hot, "pin")) then self:activate(self.hot) end
    elseif self.hotCategory then
        self:endSearch()
        self:openCategory(self.hotCategory)
    elseif self:inCentre() then
        self:back()
    end
    return true
end

function Menu:onMouseUp() return true end
function Menu:onMouseDownOutside() return true end
function Menu:onRightMouseDown()
    self:follow()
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
    R.log("opened: " .. tostring(page.title) .. ", " .. #page.flat .. " entries, " .. tostring(page.context) .. " first, " .. (holdKey and holdKey < 10000 and "by key" or "by right click"))
    return menu
end
