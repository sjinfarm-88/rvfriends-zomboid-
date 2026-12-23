require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/MapNotes"
require "RVFUI/Senses"
require "RVFUI/Route"
require "RVFUI/RouteMap"
require "RVFUI/Alarm"
require "RVFUI/Settings"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
local Notes = UI.MapNotes
local Route = UI.Route
local Draw = UI.RouteMap
if UI.Strip then return end

local Strip = {}
UI.Strip = Strip
local sz = Float.sizer(function() return Strip.settings end)

local FILE = "RVFUI_strip.txt"
local SPAN = 90
local WIDTH_SHARE = 0.36
local MIN_W, MAX_W = 420, 900
local READ_MS = 250
local NOTE_COUNT = 3
local NOTE_RANGE = 600
local LETTERS = { [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }
local CARD_MOD = "ProjectRPGExpanded"
local CARD_GAP = 6
local DARK = { r = 0.04, g = 0.04, b = 0.04 }

Strip.WHEN = { { "always", "Always" }, { "route", "Only while a route is on" } }

function Strip.defaults()
    return Float.lookDefaults({ x = -1, y = -1, locked = false, when = "always", notes = true }, false)
end
Strip.settings = Strip.defaults()

function Strip.encode(s)
    return Float.encodeLook(s, { "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "locked=" .. (s.locked and "1" or "0"),
        "when=" .. s.when, "notes=" .. (s.notes and "1" or "0") })
end

function Strip.decode(lines)
    local kv = Float.pairsOf(lines)
    local s = Strip.defaults()
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    s.locked = kv.locked == "1"
    for _, choice in ipairs(Strip.WHEN) do if choice[1] == kv.when then s.when = kv.when end end
    if kv.notes then s.notes = kv.notes == "1" end
    return Float.decodeLook(kv, s)
end

function Strip.save() Float.writeLines(FILE, Strip.encode(Strip.settings)) end
function Strip.load()
    local lines = Float.readLines(FILE)
    if lines then Strip.settings = Strip.decode(lines) end
end

function Strip.bearing(dx, dy)
    return UI.floorMod(math.deg(math.atan2(dx, -dy)), 360)
end

function Strip.offset(bearing, heading)
    return UI.floorMod(bearing - heading + 180, 360) - 180
end

function Strip.heading(player)
    local yaw = UI.Senses.lookYaw(player)
    return Strip.bearing(math.cos(yaw), math.sin(yaw))
end

function Strip.ticks(heading, width)
    local out = {}
    for bearing = 0, 345, 15 do
        local off = Strip.offset(bearing, heading)
        if math.abs(off) <= SPAN then
            out[#out + 1] = { x = width / 2 + off / SPAN * width / 2, bearing = bearing, text = LETTERS[bearing] }
        end
    end
    return out
end

function Strip.place(mark, px, py, heading, width)
    local dx, dy = mark.x - px, mark.y - py
    local off = Strip.offset(Strip.bearing(dx, dy), heading)
    local beyond = off > SPAN and 1 or (off < -SPAN and -1 or 0)
    local shown = math.max(-SPAN, math.min(SPAN, off))
    return width / 2 + shown / SPAN * width / 2, beyond, math.sqrt(dx * dx + dy * dy), off
end

function Strip.marks(player, guide)
    local marks = {}
    local goal, pin = Route.goal, Route.pin
    if guide and goal then
        if guide.mode ~= "straight" then marks[#marks + 1] = { kind = "ahead", x = guide.aheadX, y = guide.aheadY, color = C.accent } end
        marks[#marks + 1] = { kind = "goal", x = goal.x, y = goal.y, color = C.accent }
    end
    if pin and not (goal and goal.kind == "vehicle") then marks[#marks + 1] = { kind = "pin", x = pin.x, y = pin.y, color = C.water } end
    if not Strip.settings.notes then return marks end
    local notes = Notes.filter(Route.notes(player), "all", "", "nearest")
    local added = 0
    for _, n in ipairs(notes) do
        local isGoal = goal ~= nil and math.abs(goal.x - n.x) < 1 and math.abs(goal.y - n.y) < 1
        if n.distance <= NOTE_RANGE and not isGoal and added < NOTE_COUNT then
            added = added + 1
            marks[#marks + 1] = { kind = "note", x = n.x, y = n.y, color = n.color, icon = n.icon }
        end
    end
    return marks
end

function Strip.arrow(ui, cx, cy, size, angle, c)
    local w = math.max(2, size * 0.14)
    local a = math.rad(math.max(-150, math.min(150, angle)))
    local jointY = cy + size * 0.12
    local ex, ey = cx + math.sin(a) * size * 0.5, jointY - math.cos(a) * size * 0.5
    Draw.line(ui, cx, cy + size / 2, cx, jointY, w, c, 1)
    Draw.line(ui, cx, jointY, ex, ey, w, c, 1)
    Draw.diamond(ui, cx, jointY, w * 0.7, c, 1)
    for _, side in ipairs({ -1, 1 }) do
        local b = a + math.pi + side * math.rad(38)
        Draw.line(ui, ex, ey, ex + math.sin(b) * size * 0.3, ey - math.cos(b) * size * 0.3, w, c, 1)
    end
    Draw.diamond(ui, ex, ey, w * 0.7, c, 1)
end

function Strip.turnBack(ui, cx, cy, size, c)
    local w = math.max(2, size * 0.14)
    local half, top = size * 0.22, cy - size * 0.35
    Draw.line(ui, cx + half, cy + size / 2, cx + half, top, w, c, 1)
    Draw.line(ui, cx + half, top, cx - half, top, w, c, 1)
    Draw.line(ui, cx - half, top, cx - half, cy + size * 0.2, w, c, 1)
    Draw.line(ui, cx - half, cy + size * 0.3, cx - half - size * 0.18, cy + size * 0.08, w, c, 1)
    Draw.line(ui, cx - half, cy + size * 0.3, cx - half + size * 0.18, cy + size * 0.08, w, c, 1)
end

function Strip.pdaCard()
    local mods = getActivatedMods()
    if not mods or not mods:contains(CARD_MOD) then return nil end
    local hud = require "PRPGE_PlayerCard"
    local card = type(hud) == "table" and hud.card or nil
    return card and card:getIsVisible() and card or nil
end

function Strip.handheldCard()
    local card = RVFHandheld and RVFHandheld.Card and RVFHandheld.Card.shown
    return card and card:getIsVisible() and card or nil
end

function Strip.widthBeside(card, x, y, full, height)
    if not card then return full end
    local left, top = card:getX(), card:getY()
    if top >= y + height or top + card:getHeight() <= y then return full end
    if left <= x + full / 2 + CARD_GAP or left >= x + full then return full end
    return left - CARD_GAP - x
end

local Panel = ISUIElement:derive("RVFUIStrip")
Strip.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, 400, 40)
    o.pn = pn
    o.full = o.width
    o.marks = {}
    o.nextRead = 0
    o.fontH = Theme.fontHeight()
    return o
end

function Panel:sizes()
    return self.fontH + sz(10), self.fontH + sz(8), self.fontH * 2 + sz(16)
end

function Panel:place()
    local core = getCore()
    local band, marks, card = self:sizes()
    self.full = math.max(sz(MIN_W), math.min(sz(MAX_W), math.floor(core:getScreenWidth() * WIDTH_SHARE)))
    self:setWidth(self.full)
    self:setHeight(band + marks + (self.line1 and card or 0))
    local s = Strip.settings
    local x = s.x >= 0 and s.x or math.floor((core:getScreenWidth() - self.width) / 2)
    local y = s.y >= 0 and s.y or sz(10)
    x, y = Float.clampToScreen(self, x, y)
    local besideTheirs = Strip.widthBeside(UI.guard("strip beside the PDA card", Strip.pdaCard), x, y, self.full, self.height)
    local besideOurs = Strip.widthBeside(UI.guard("strip beside our PDA's card", Strip.handheldCard), x, y, self.full, self.height)
    self:setWidth(math.min(besideTheirs, besideOurs))
    self:setX(x)
    self:setY(y)
end

function Panel:wanted(player)
    if not player or player:isDead() then return false end
    if UI.screenCovered and UI.screenCovered() then return false end
    return Strip.settings.when == "always" or Route.goal ~= nil or Route.arrived ~= nil or UI.Settings.showing("strip")
end

function Panel:read(player, now)
    local guide = Route.guidance()
    self.guide = guide
    self.marks = Strip.marks(player, guide)
    local arrived = Route.justArrived(now)
    if guide then
        self.line1, self.line2 = Route.lines(guide, player:getX(), player:getY())
    elseif arrived then
        self.line1, self.line2 = "Arrived", arrived.label
    else
        self.line1, self.line2 = nil, nil
    end
    Float.noteContent(self, (self.line1 or "") .. #self.marks, now)
end

function Panel:tick(now)
    local player = getSpecificPlayer(self.pn)
    local wanted = self:wanted(player)
    if wanted ~= self:getIsVisible() then self:setVisible(wanted) end
    if wanted and now >= self.nextRead then
        self.nextRead = now + READ_MS
        self:read(player, now)
    end
end

function Panel:gear()
    local band = self:sizes()
    local r = math.floor(band / 2) - 2
    return { cx = self.width - r - sz(4), cy = band / 2, r = r }
end

function Panel:prerender()
    self.gearShown = self:isMouseOver() == true
    Float.updateFade(self, Strip.settings, getTimestampMs())
    self.fontH = Theme.fontHeight(self.rvfFont)
    if not self.moving then self:place() end
    local band = self:sizes()
    self:drawRect(0, 0, self.width, band, 0.5, DARK.r, DARK.g, DARK.b)
    self:drawRect(0, band - 1, self.width, 1, 0.8, C.faint.r, C.faint.g, C.faint.b)
end

function Panel:drawTicks(heading, band)
    for _, tick in ipairs(Strip.ticks(heading, self.full)) do
        if tick.text and tick.x < self.width then
            local north = tick.bearing == 0
            local main = UI.floorMod(tick.bearing, 90) == 0
            local tw = Theme.textWidth(tick.text, self.rvfFont)
            if tick.x - tw / 2 >= 2 and tick.x + tw / 2 <= self.width - 2 then
                Theme.text(self, tick.text, tick.x - tw / 2, sz(3), north and C.warn or (main and C.text or C.dim))
            end
            self:drawRect(tick.x - 1, band - sz(5), 2, sz(5), 0.9, C.text.r, C.text.g, C.text.b)
        elseif tick.x < self.width then
            self:drawRect(tick.x, band - sz(4), 1, sz(4), 0.7, C.dim.r, C.dim.g, C.dim.b)
        end
    end
    local cx = self.full / 2
    Draw.quad(self, cx - sz(5), 0, cx + sz(5), 0, cx, sz(6), cx, sz(6), C.accent, 1)
end

function Panel:layoutMarks(px, py, heading)
    local placed, labels = {}, {}
    local function add(mark)
        local x, beyond, dist = Strip.place(mark, px, py, heading, self.full)
        if x > self.width then x, beyond = self.width, 1 end
        local p = { mark = mark, x = x, beyond = beyond }
        if mark.kind ~= "ahead" then
            local text = Notes.distanceText(dist)
            local tw = Theme.textWidth(text, self.rvfFont)
            local tx = math.max(2, math.min(self.width - tw - 2, x - tw / 2))
            local free = true
            for _, used in ipairs(labels) do
                if tx < used[2] + 6 and tx + tw > used[1] - 6 then free = false end
            end
            if free then
                labels[#labels + 1] = { tx, tx + tw }
                p.text, p.tx = text, tx
            end
        end
        placed[#placed + 1] = p
    end
    for _, mark in ipairs(self.marks) do if mark.kind ~= "note" then add(mark) end end
    for _, mark in ipairs(self.marks) do if mark.kind == "note" then add(mark) end end
    return placed
end

function Panel:drawMark(p, band)
    local mark, beyond = p.mark, p.beyond
    local r = sz(mark.kind == "note" and 5 or 6)
    local y = band
    local x = math.max(r + 2, math.min(self.width - r - 2, p.x))
    local alpha = beyond == 0 and 1 or 0.6
    if mark.kind == "ahead" and beyond == 0 then
        Draw.line(self, x - r, y + r * 0.4, x, y - r * 0.8, sz(3), mark.color, 1)
        Draw.line(self, x + r, y + r * 0.4, x, y - r * 0.8, sz(3), mark.color, 1)
        return
    end
    if beyond ~= 0 then
        local from = x + beyond * (r + 1)
        local tip = from + beyond * sz(6)
        Draw.quad(self, from, y - r * 0.8, tip, y, tip, y, from, y + r * 0.8, mark.color, mark.kind == "ahead" and 1 or alpha)
    end
    if mark.kind == "ahead" then return end
    if mark.icon and beyond == 0 then
        self:drawTextureScaledAspect(mark.icon, x - r * 1.4, y - r * 1.4, r * 2.8, r * 2.8, alpha, mark.color.r, mark.color.g, mark.color.b)
    else
        Draw.diamond(self, x, y, r + 2, DARK, 0.9 * alpha)
        Draw.diamond(self, x, y, r, mark.color, alpha)
    end
    if p.text then Theme.text(self, p.text, p.tx, y + r + sz(2), mark.kind == "note" and C.dim or mark.color, alpha) end
end

function Panel:drawCard(heading, px, py, top, height)
    Theme.panel(self, Theme.tex.inner, 0, top, self.width, height, 0.82)
    local size = height - sz(12)
    local cx, cy = sz(10) + size / 2, top + height / 2
    local guide = self.guide
    if not guide then
        Draw.diamond(self, cx, cy, size * 0.32, C.good, 1)
    elseif guide.mode == "road" and guide.step.kind == "turn" then
        if guide.step.turn == "uturn" then Strip.turnBack(self, cx, cy, size, C.accent) else Strip.arrow(self, cx, cy, size, guide.step.angle, C.accent) end
    elseif guide.mode == "road" and guide.step.kind == "arrive" then
        Draw.diamond(self, cx, cy, size * 0.32, C.accent, 1)
        Draw.diamond(self, cx, cy, size * 0.13, C.text, 1)
    else
        local tx, ty = guide.aheadX, guide.aheadY
        if guide.mode == "straight" then tx, ty = Route.goal.x, Route.goal.y end
        Strip.arrow(self, cx, cy, size, Strip.offset(Strip.bearing(tx - px, ty - py), heading), guide.mode == "road" and C.accent or C.text)
    end
    local tx = sz(20) + size
    local room = self.width - tx - sz(8)
    Theme.text(self, Theme.fit(self.line1 or "", room, self.rvfFont), tx, top + sz(7), C.text)
    Theme.text(self, Theme.fit(self.line2 or "", room, self.rvfFont), tx, top + sz(8) + self.fontH, C.dim)
end

function Panel:render()
    local player = getSpecificPlayer(self.pn)
    if not player then return end
    local heading = Strip.heading(player)
    local px, py = player:getX(), player:getY()
    local band, markRow, card = self:sizes()
    self:drawTicks(heading, band)
    local placed = self:layoutMarks(px, py, heading)
    for i = #placed, 1, -1 do self:drawMark(placed[i], band) end
    if self.line1 then self:drawCard(heading, px, py, band + markRow, card) end
    if self.gearShown then
        local g = self:gear()
        Float.drawGear(self, g, Float.inGear(g, self:getMouseX(), self:getMouseY()))
    end
end

function Panel:canMove() return self:getIsVisible() end

Float.movable(Panel, function(_, x, y)
    Strip.settings.x, Strip.settings.y = x, y
    Strip.save()
end, function() return Strip.settings end)

local drag = Panel.onMouseDown
function Panel:onMouseDown(x, y)
    if self.gearShown and Float.inGear(self:gear(), x, y) then
        UI.Settings.open("strip")
        return true
    end
    return drag(self, x, y)
end

Float.fadeable(Panel)

function Strip.changed(soon)
    if soon then Float.saveSoon(Strip.save) else Strip.save() end
    if Strip.panel then Strip.panel.nextRead = 0 end
end
local function changeSoon() Strip.changed(true) end

function Strip.fillMenu(menu)
    local s = Strip.settings
    menu:addOption("Settings...", nil, function() UI.Settings.open("strip") end)
    local player = UI.player()
    if player then Route.fillMenu(menu, player) end
    if UI.options.hudAlarm then UI.Alarm.addMenuOption(menu) end
    Float.lockOption(menu, s, Strip.changed)
    menu:addOption("Reset position", nil, function()
        s.x, s.y = -1, -1
        Strip.changed()
    end)
end

Strip.PAGE = { id = "strip", title = "Compass strip", order = 40, resetLabel = "Reset the compass strip",
    note = "The strip shows while this page is open.", why = "The RVF compass strip is off in Mod Options.",
    enabled = function() return Strip.panel ~= nil end,
    reset = function() Strip.settings = Strip.defaults(); Strip.changed() end, sections = {
    { title = "Compass", rows = {
        { kind = "choice", label = "Show", tip = "Set a route from the right-click menu on the world map, the minimap or this strip.",
            choices = Strip.WHEN, get = function() return Strip.settings.when end, set = function(v) Strip.settings.when = v; changeSoon() end },
        { kind = "tick", label = "Nearest map notes", tip = "Up to " .. NOTE_COUNT .. " of your notes within " .. NOTE_RANGE .. " m, with how far they are.",
            get = function() return Strip.settings.notes == true end, set = function(v) Strip.settings.notes = v; changeSoon() end },
    } },
    { title = "Look", rows = Float.lookRows(function() return Strip.settings end, changeSoon,
        "Fades to a third after 8 seconds with no new turn or note. Pointing at it brings it back.") },
} }
UI.Settings.addPage(Strip.PAGE)

function Panel:onRightMouseUp()
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if menu then Strip.fillMenu(menu) end
    return true
end

function Strip.ensure()
    if not getSpecificPlayer(0) then return end
    local wanted = UI.options.hudStrip == true
    if wanted and not Strip.panel then
        Strip.load()
        Strip.panel = Panel:new(0)
        Strip.panel:initialise()
        Strip.panel:instantiate()
        Strip.panel:addToUIManager()
    elseif not wanted and Strip.panel then
        Strip.panel:removeFromUIManager()
        Strip.panel = nil
    end
end

function Strip.onTick()
    if Strip.panel then Strip.panel:tick(getTimestampMs()) end
end

Events.OnTick.Add(Strip.onTick)
table.insert(UI.onOptionsApplied, Strip.ensure)

return Strip
