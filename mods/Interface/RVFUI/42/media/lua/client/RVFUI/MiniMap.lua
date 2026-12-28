require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "ISUI/Maps/ISMiniMap"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/MapNotes"
require "RVFUI/Senses"
require "RVFUI/Route"
require "RVFUI/RouteMap"
require "RVFUI/Alarm"
require "RVFUI/ALife"
require "RVFUI/Place"
require "RVFUI/Settings"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
local Draw = UI.RouteMap
if UI.MiniMap then return end

local Mini = {}
UI.MiniMap = Mini
local sz = Float.sizer(function() return Mini.settings end)

local FILE = "RVFUI_minimap.txt"
local LINES_MS = 1000
local SHOWN_NOTES = 2
local BASE_SIDE = 220
local MIN_SIDE, MAX_SIDE = 120, 700
local BORDER = 3
local BEZEL, BEZEL_PAD = 12.5, 6
local GRIP = 14
local BUTTON = 22
local DOTS_MS = 250
local PLACE_MS = 100
local ZOMBIE_RANGE = 70
local ZOOM_MIN, ZOOM_MAX = 12, 20
local SPEED_ZOOM_OUT = 2
local SPEED_FOR_FULL_ZOOM_OUT = 120
local CLICK_SLOP = 3
local TILT = 0.75
local AHEAD = 0.22
local LOOK_SPAN = 100
local PLATE_GAP, PLATE_LEAST = 4, 0.5
local TURN_EASE_MS = 100
local CIRCLE = "media/ui/circle.png"
local GEAR = Float.GEAR
local SAVE_DELAY_MS = 1000
local SHADOW = { { 1, 0.10 }, { 0.66, 0.12 }, { 0.33, 0.14 } }
local WHITE, BLACK = { r = 1, g = 1, b = 1 }, { r = 0, g = 0, b = 0 }
local NEEDS_JAVA = "Turning the map needs ZombieBuddy and RVF UI's Java part"

Mini.ZOMBIE_MODES = { "visible", "all", "off" }
Mini.ZOMBIE_NAMES = { visible = "Only the ones you can see or hear", all = "All nearby", off = "Off" }
Mini.CHOICES = {
    view = { { "camera", "Turns with you" }, { "north", "North up" } },
    drive = { { "vehicle", "Follows the vehicle" }, { "camera", "Follows the camera" } },
    shape = { { "round", "Round" }, { "square", "Square" } },
    tilt = { { "driving", "While driving" }, { "off", "Never" }, { "always", "Always" } },
    frame = { { "bezel", "Compass bezel" }, { "thin", "Thin line" }, { "none", "None" } },
    buttons = { { "hover", "While pointing" }, { "always", "Always" }, { "never", "Never" } },
    zombies = { { "visible", "Seen or heard" }, { "all", "All nearby" }, { "off", "Off" } },
    line1 = { { "place", "Street and town" }, { "off", "Off" } },
    line2 = { { "turn", "Next turn" }, { "note", "Nearest note" }, { "grid", "Grid reference" }, { "off", "Off" } },
}
Mini.FLAGS = { "ahead", "speedZoom", "alife", "symbols" }
Mini.POINTS = { { "N", 0, -1, 0 }, { "E", 1, 0, 90 }, { "S", 0, 1, 180 }, { "W", -1, 0, 270 } }
Mini.STUDS = { { "settings", 40 }, { "zoomIn", 112 }, { "zoomOut", 136 }, { "map", 224 }, { "lock", 320 } }
Mini.STUD_NAMES = { settings = "Settings", zoomIn = "Zoom in", zoomOut = "Zoom out", map = "World map", lock = "Lock in place" }
Mini.TICKS = {}
for bearing = 15, 345, 15 do
    if UI.floorMod(bearing, 90) ~= 0 then Mini.TICKS[#Mini.TICKS + 1] = { bearing = bearing, major = UI.floorMod(bearing, 45) == 0 } end
end

local function known(key, value)
    for _, c in ipairs(Mini.CHOICES[key]) do if c[1] == value then return true end end
    return false
end

function Mini.defaults()
    return Float.lookDefaults({ x = -1, y = -1, side = -1, zoom = 18, zombies = "visible", locked = false,
        view = "camera", drive = "vehicle", shape = "round", tilt = "driving", ahead = true, frame = "bezel", buttons = "hover",
        speedZoom = true, alife = true, symbols = true, line1 = "place", line2 = "turn" }, false)
end
Mini.settings = Mini.defaults()

local function flag(on) return on and "1" or "0" end

function Mini.encode(s)
    local lines = { "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "side=" .. math.floor(s.side), "zoom=" .. s.zoom, "locked=" .. flag(s.locked) }
    for _, key in ipairs({ "zombies", "view", "drive", "shape", "tilt", "frame", "buttons", "line1", "line2" }) do
        lines[#lines + 1] = key .. "=" .. tostring(s[key] or Mini.CHOICES[key][1][1])
    end
    for _, key in ipairs(Mini.FLAGS) do lines[#lines + 1] = key .. "=" .. flag(s[key] ~= false) end
    return Float.encodeLook(s, lines)
end

function Mini.decode(lines)
    local kv = Float.pairsOf(lines)
    local s = Mini.defaults()
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    s.side = tonumber(kv.side) or s.side
    s.zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, tonumber(kv.zoom) or s.zoom))
    s.locked = kv.locked == "1"
    if kv.notes == "0" then s.line2 = "off" end
    for key in pairs(Mini.CHOICES) do
        if known(key, kv[key]) then s[key] = kv[key] end
    end
    for _, key in ipairs(Mini.FLAGS) do
        if kv[key] then s[key] = kv[key] == "1" end
    end
    return Float.decodeLook(kv, s)
end

function Mini.save() Float.writeLines(FILE, Mini.encode(Mini.settings)) end
function Mini.saveSoon() Mini.saveAt = getTimestampMs() + SAVE_DELAY_MS end
function Mini.load()
    local lines = Float.readLines(FILE)
    if lines then Mini.settings = Mini.decode(lines) end
end

function Mini.allowed()
    if not (ISMiniMap and ISMiniMap.IsAllowed) then return false end
    local ok, yes = pcall(ISMiniMap.IsAllowed)
    return ok and yes == true
end

function Mini.side()
    local s = Mini.settings.side
    if s and s > 0 then return math.max(MIN_SIDE, math.min(MAX_SIDE, s)) end
    return math.floor(BASE_SIDE * Theme.scale())
end

function Mini.nearestLine(player, count)
    local ok, list = pcall(UI.MapNotes.collect, player)
    if not ok or #list == 0 then return nil end
    local sorted = UI.MapNotes.filter(list, "all", "", "nearest")
    local parts = {}
    for i = 1, math.min(count or SHOWN_NOTES, #sorted) do
        local n = sorted[i]
        local label = n.label ~= "" and n.label or "Note"
        table.insert(parts, label .. " " .. UI.MapNotes.distanceText(n.distance) .. " " .. n.heading)
    end
    return table.concat(parts, "    ")
end

local SCAN_SLICES, SCAN_MIN = 6, 64

function Mini.newScan(player, list, range)
    return { list = list, i = 0, out = {}, px = player:getX(), py = player:getY(), pz = player:getZ(), r2 = range * range }
end

function Mini.stepScan(scan)
    local list = scan.list
    local n = list and list:size() or 0
    local last = math.min(n, scan.i + math.max(SCAN_MIN, math.ceil(n / SCAN_SLICES))) - 1
    local out, px, py, pz, r2 = scan.out, scan.px, scan.py, scan.pz, scan.r2
    for i = scan.i, last do
        local z = list:get(i)
        if z then
            local zx, zy = z:getX(), z:getY()
            local dx, dy = zx - px, zy - py
            if dx * dx + dy * dy <= r2 and math.abs(z:getZ() - pz) < 1 and not z:isDead() and not UI.ALife.isPerson(z) then
                out[#out + 1] = { x = zx, y = zy }
            end
        end
    end
    scan.i = last + 1
    return scan.i >= n
end

function Mini.zombiesNear(player, list, mode, range)
    if mode == "off" or not list then return {} end
    if mode == "visible" then return UI.Senses.zombies(player, list, range) end
    if RVFUI_zombiesAround then
        local at = { x = player:getX(), y = player:getY() }
        return UI.Senses.places(RVFUI_zombiesAround(list, at.x, at.y, player:getZ(), range), at)
    end
    local scan = Mini.newScan(player, list, range)
    while not Mini.stepScan(scan) do end
    return scan.out
end

function Mini.canTurn()
    return type(RVFUI_setMapView) == "function" and type(RVFUI_clearMapView) == "function"
end

function Mini.wrap(angle)
    return UI.floorMod(angle + math.pi, 2 * math.pi) - math.pi
end

function Mini.ease(current, target, ms)
    if not current then return target end
    local k = 1 - math.exp(-math.max(0, ms) / TURN_EASE_MS)
    return Mini.wrap(current + Mini.wrap(target - current) * k)
end

function Mini.heading(player, s)
    if s.view == "north" then return nil end
    return Mini.facing(player, s)
end

function Mini.facing(player, s)
    local vehicle = player:getVehicle()
    if vehicle and s.drive == "vehicle" and RVFUI_vehicleYaw then
        local yaw = RVFUI_vehicleYaw(vehicle)
        if yaw then return yaw end
    end
    local yaw = RVFUI_cameraYaw and RVFUI_cameraYaw()
    if yaw then return yaw end
    if player.getDirectionAngleRadians then return player:getDirectionAngleRadians() end
    return nil
end

function Mini.tiltFor(mode, driving)
    if mode == "always" or (mode == "driving" and driving) then return TILT end
    return 0
end

function Mini.speedZoom(zoom, kmh)
    local out = math.min(1, math.abs(kmh or 0) / SPEED_FOR_FULL_ZOOM_OUT) * SPEED_ZOOM_OUT
    return math.max(ZOOM_MIN, zoom - out)
end

function Mini.loadMap(inner)
    local api = inner.mapAPI
    local dirs = getLotDirectories()
    for i = 1, dirs:size() do
        local dir = dirs:get(i - 1)
        local file = "media/maps/" .. dir .. "/worldmap.xml"
        if fileExists(file) then api:addData(file) end
        api:endDirectoryData()
        api:addImages("media/maps/" .. dir)
    end
    api:setBoundsFromWorld()
    api:setZoom(Mini.settings.zoom)
    api:setBoolean("Isometric", false)
    api:setBoolean("HideUnvisited", true)
    api:setBoolean("Players", false)
    if isClient() then
        api:setBoolean("RemotePlayers", true)
        api:setBoolean("PlayerNames", true)
    end
    api:setBoolean("Symbols", false)
    api:setBoolean("MiniMapSymbols", Mini.settings.symbols ~= false)
    api:setBoolean("ImagePyramid", false)
    MapUtils.initDefaultStyleV1(inner)
end

local Inner = ISMiniMapInner:derive("RVFUIMiniMapInner")
Mini.Inner = Inner

function Inner:onMouseDown(x, y) return self.parent:onMouseDown(x + self:getX(), y + self:getY()) end
function Inner:onMouseMove(dx, dy) return self.parent:onMouseMove(dx, dy) end
function Inner:onMouseMoveOutside(dx, dy) return self.parent:onMouseMove(dx, dy) end
function Inner:onMouseUp(x, y) return self.parent:onMouseUp(x + self:getX(), y + self:getY()) end
function Inner:onMouseUpOutside(x, y) return self.parent:onMouseUp(x + self:getX(), y + self:getY()) end
function Inner:onMouseWheel(del) return self.parent:onMouseWheel(del) end
function Inner:onRightMouseDown() return true end
function Inner:onRightMouseUp(x, y) return self.parent:onRightMouseUp(x + self:getX(), y + self:getY()) end

local Panel = ISUIElement:derive("RVFUIMiniMap")
Mini.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, 100, 100)
    o.pn = pn
    o.dots = {}
    o.nextDots = 0
    o.fontH = Theme.fontHeight()
    return o
end

function Panel:createChildren()
    self.inner = Inner:new(0, 0, Mini.side(), Mini.side(), self.pn)
    self:addChild(self.inner)
    Mini.loadMap(self.inner)
    self.discTex = Theme.texture(Theme.tex.disc) or Theme.texture(CIRCLE)
    self.gear = Theme.texture(GEAR)
end

function Panel:round()
    return Mini.settings.shape == "round" and self.discTex ~= nil
end

function Panel:measure()
    local s = Mini.settings
    local f = { kind = s.frame, side = Mini.side(), letters = Float.fontFor(s, -1) }
    if f.kind == "bezel" then
        f.band, f.pad = math.max(sz(BEZEL), Theme.fontHeight(f.letters) + 2), sz(BEZEL_PAD)
    elseif f.kind == "thin" then
        f.band, f.pad = BORDER, 0
    else
        f.band, f.pad = 0, 0
    end
    f.edge = f.band + f.pad
    f.box = f.side + f.edge * 2
    f.r = f.side / 2
    f.cx, f.cy = f.box / 2, f.box / 2
    self.f = f
    return f
end

function Panel:plateLines()
    local lines = {}
    if self.line1 then lines[#lines + 1] = { text = self.line1, color = C.text } end
    if self.line2 then lines[#lines + 1] = { text = self.line2, color = C.dim } end
    return lines
end

function Panel:plateHeight(count)
    count = count or #self:plateLines()
    if count == 0 then return 0 end
    return sz(4) + sz(4) * 2 + count * (self.fontH + 1)
end

function Panel:place()
    local f = self:measure()
    self:setWidth(f.box)
    self:setHeight(f.box + self:plateHeight())
    if self.inner then
        self.inner:setX(f.edge)
        self.inner:setY(f.edge)
        self.inner:setWidth(f.side)
        self.inner:setHeight(f.side)
    end
    local s = Mini.settings
    local tall = f.box + self:plateHeight(2)
    local x = s.x >= 0 and s.x or getCore():getScreenWidth() - f.box - 20
    local y = s.y >= 0 and s.y or getCore():getScreenHeight() - tall - sz(120)
    x, y = Float.clampToScreen({ width = f.box, height = tall }, x, y)
    self:setX(x)
    self:setY(y)
end

function Panel:turnView(player, vehicle, now)
    local s = Mini.settings
    local yaw = Mini.canTurn() and Mini.heading(player, s) or nil
    local map = self.inner.javaObject
    if not yaw then
        if self.yaw and Mini.canTurn() then RVFUI_clearMapView(map) end
        self.yaw = nil
        return nil
    end
    self.yaw = Mini.ease(self.yaw, yaw, now - (self.turnedAt or now))
    self.turnedAt = now
    RVFUI_setMapView(map, -math.pi / 2 - self.yaw, Mini.tiltFor(s.tilt, vehicle ~= nil))
    return self.yaw
end

function Panel:reach(player)
    local api = self.inner and self.inner.mapAPI
    if not api then return 0 end
    local w, h = self.inner:getWidth(), self.inner:getHeight()
    local px, py = player:getX(), player:getY()
    local far = 0
    for _, ux in ipairs({ 0, w }) do
        for _, uy in ipairs({ 0, h }) do
            local dx, dy = api:uiToWorldX(ux, uy) - px, api:uiToWorldY(ux, uy) - py
            far = math.max(far, dx * dx + dy * dy)
        end
    end
    return math.sqrt(far)
end

function Panel:aheadOf(x, y, yaw)
    local api = self.inner.mapAPI
    local fx, fy = math.cos(yaw), math.sin(yaw)
    local dx = api:worldToUIX(x + fx, y + fy) - api:worldToUIX(x, y)
    local dy = api:worldToUIY(x + fx, y + fy) - api:worldToUIY(x, y)
    local perSquare = math.sqrt(dx * dx + dy * dy)
    if perSquare < 0.001 then return x, y end
    local squares = Mini.side() * AHEAD / perSquare
    return x + fx * squares, y + fy * squares
end

function Panel:follow(player)
    local api = self.inner and self.inner.mapAPI
    if not api then return end
    local s = Mini.settings
    local vehicle = player:getVehicle()
    local target = s.zoom
    if vehicle and s.speedZoom ~= false then target = Mini.speedZoom(target, vehicle:getCurrentSpeedKmHour()) end
    if not self.zoomNow or math.abs(self.zoomNow - target) > 0.02 then
        self.zoomNow = self.zoomNow and self.zoomNow + (target - self.zoomNow) * 0.1 or target
        api:setZoom(self.zoomNow)
    end
    local at = vehicle or player
    local x, y = at:getX(), at:getY()
    local yaw = self:turnView(player, vehicle, getTimestampMs())
    self.facing = yaw or Mini.facing(player, s)
    if yaw and s.ahead then x, y = self:aheadOf(x, y, yaw) end
    self.centreX, self.centreY = x, y
    api:centerOn(x, y)
end

function Mini.secondLine(player, mode, x, y)
    if mode == "grid" then return UI.MapNotes.gridShown() and UI.MapNotes.gridRef(x, y) or nil end
    if mode == "turn" then
        local guide = UI.Route.guidance()
        if guide then return (UI.Route.lines(guide, x, y)) end
    end
    if mode == "turn" or mode == "note" then return Mini.nearestLine(player, 1) end
    return nil
end

function Panel:readLines(player, now)
    local s = Mini.settings
    local vehicle = player:getVehicle()
    local at = vehicle or player
    local x, y = at:getX(), at:getY()
    self.line1 = s.line1 == "place" and UI.Place.line(x, y, vehicle ~= nil, now) or nil
    self.line2 = Mini.secondLine(player, s.line2, x, y)
end

function Mini.freeSpan(f, pieces, x, y, height)
    local left, right = f.pad, f.box - f.pad
    for _, el in ipairs(pieces) do
        local from, top = el:getAbsoluteX() - x, el:getAbsoluteY() - y
        local to = from + el:getWidth()
        if el:isVisible() and to > left and from < right and top < height and top + el:getHeight() > f.box then
            if from + to < f.box then left = math.max(left, to + PLATE_GAP) else right = math.min(right, from - PLATE_GAP) end
        end
    end
    if right - left < f.box * PLATE_LEAST then return f.pad, f.box - f.pad end
    return left, right
end

function Panel:readSpan()
    self.plateLeft, self.plateRight = Mini.freeSpan(self.f or self:measure(), UI.HubClear.find(), self:getX(), self:getY(), self:getHeight())
end

function Panel:noteChange(now)
    Float.noteContent(self, #self.dots .. "|" .. tostring(self.line1) .. "|" .. tostring(self.line2), now)
end

function Panel:tick(now)
    local player = getSpecificPlayer(self.pn)
    local wanted = player ~= nil and not player:isDead() and not (UI.screenCovered and UI.screenCovered())
    if wanted ~= self:getIsVisible() then self:setVisible(wanted) end
    if not wanted then return end
    local mode = Mini.settings.zombies
    if self.dotScan and mode ~= "all" then self.dotScan = nil end
    if not self.dotScan and now >= self.nextDots then
        self.nextDots = now + DOTS_MS
        local cell = getCell()
        local list = cell and cell:getZombieList()
        if mode == "all" and list and not RVFUI_zombiesAround then
            self.dotScan = Mini.newScan(player, list, ZOMBIE_RANGE)
        else
            self.dots = Mini.zombiesNear(player, list, mode, ZOMBIE_RANGE)
            self:noteChange(now)
        end
    end
    if self.dotScan and Mini.stepScan(self.dotScan) then
        self.dots = self.dotScan.out
        self.dotScan = nil
        self:noteChange(now)
    end
    if Mini.settings.alife ~= false then
        UI.guard("A-Life NPCs on the minimap", UI.ALife.feedMap, player, now, Panel.reach, self)
    else
        UI.ALife.clearMap()
    end
    if not self.linesAt or now - self.linesAt >= LINES_MS then
        self.linesAt = now
        UI.guard("the lines under the minimap", self.readLines, self, player, now)
        UI.guard("room for the lines under the minimap", self.readSpan, self)
        self:noteChange(now)
    end
end

function Panel:disc(cx, cy, r, c, a)
    if r > 0 then self:drawTextureScaled(self.discTex, cx - r, cy - r, r * 2, r * 2, a, c.r, c.g, c.b) end
end

function Panel:ringUnder(f)
    local outer = f.r + f.band
    local drop = sz(2)
    for _, layer in ipairs(SHADOW) do self:disc(f.cx, f.cy + drop, outer + f.pad * layer[1], BLACK, layer[2]) end
    self:disc(f.cx, f.cy, outer, WHITE, 0.10)
    self:disc(f.cx, f.cy, outer - 1, C.glass, 0.86)
    self:disc(f.cx, f.cy, f.r + 1, WHITE, 0.22)
end

function Panel:applySymbols()
    local on = Mini.settings.symbols ~= false
    if self.symbolsOn ~= on and self.inner and self.inner.mapAPI then
        self.symbolsOn = on
        self.inner.mapAPI:setBoolean("MiniMapSymbols", on)
    end
end

function Panel:prerender()
    local now = getTimestampMs()
    Float.updateFade(self, Mini.settings, now)
    if not self.moving and not self.resizing and now >= (self.nextPlace or 0) then
        self.nextPlace = now + PLACE_MS
        self.fontH = Theme.fontHeight(self.rvfFont)
        self:place()
    end
    local player = getSpecificPlayer(self.pn)
    if player then self:follow(player) end
    self:applySymbols()
    local f, map = self.f, self.inner.javaObject
    if self:round() then
        if map.setDoStencil then map:setDoStencil(false) end
        if f.kind == "bezel" then
            self:ringUnder(f)
        elseif f.kind == "thin" then
            self:disc(f.cx, f.cy, f.r + BORDER + 1, C.accent, 1)
        end
        self:disc(f.cx, f.cy, f.r, C.panel, 1)
        self:setStencilCircle(f.edge, f.edge, f.side, f.side)
        self.stencilOn = true
    else
        if map.setDoStencil then map:setDoStencil(true) end
        if f.kind == "bezel" then
            Theme.panel(self, Theme.tex.inner, f.pad, f.pad, f.box - f.pad * 2, f.box - f.pad * 2, 0.86, C.glass)
        elseif f.kind == "thin" then
            Theme.panel(self, Theme.tex.inner, 0, 0, f.box, f.box, 0.94)
        end
    end
end

function Panel:readLook()
    local api, f = self.inner.mapAPI, self.f or self:measure()
    local wx, wy = self.centreX or 0, self.centreY or 0
    local x, y = api:worldToUIX(wx, wy), api:worldToUIY(wx, wy)
    local look = self.look or {}
    self.look = look
    look.wx, look.wy = wx, wy
    look.x, look.y = x + f.edge, y + f.edge
    look.ex, look.ey = (api:worldToUIX(wx + LOOK_SPAN, wy) - x) / LOOK_SPAN, (api:worldToUIY(wx + LOOK_SPAN, wy) - y) / LOOK_SPAN
    look.sx, look.sy = (api:worldToUIX(wx, wy + LOOK_SPAN) - x) / LOOK_SPAN, (api:worldToUIY(wx, wy + LOOK_SPAN) - y) / LOOK_SPAN
    look.left, look.top, look.side = f.edge, f.edge, f.side
    look.round = self:round()
    return look
end

function Mini.toPanel(look, wx, wy)
    local dx, dy = wx - look.wx, wy - look.wy
    return look.x + dx * look.ex + dy * look.sx, look.y + dx * look.ey + dy * look.sy
end

function Panel:inMap(x, y)
    local ix, iy, w, h = self.inner:getX(), self.inner:getY(), self.inner:getWidth(), self.inner:getHeight()
    if self:round() then
        local dx, dy = x - (ix + w / 2), y - (iy + h / 2)
        return dx * dx + dy * dy <= (w / 2) * (w / 2)
    end
    return x >= ix and y >= iy and x <= ix + w and y <= iy + h
end

function Panel:quad(x1, y1, x2, y2, x3, y3, x4, y4, c, a)
    self.javaObject:DrawPolygon(nil, x1, y1, x2, y2, x3, y3, x4, y4, c.r, c.g, c.b, a * (self.fadeAlpha or 1))
end

function Panel:drawDots(look)
    local d = math.max(2, math.floor(sz(3)))
    if RVFUI_mapDots then
        RVFUI_mapDots(self.javaObject, self.dots, look, d, C.warn, 0.95 * (self.fadeAlpha or 1))
        return
    end
    for _, z in ipairs(self.dots) do
        local x, y = Mini.toPanel(look, z.x, z.y)
        if self:inMap(x - d, y - d) and self:inMap(x + d, y + d) then
            self:quad(x - d, y - d, x + d, y - d, x + d, y + d, x - d, y + d, C.warn, 0.95)
        end
    end
end

function Panel:drawPlayer(player, look)
    local x, y = Mini.toPanel(look, player:getX(), player:getY())
    local f = player:getForwardDirection()
    local east, south = f:getX(), f:getY()
    local fx, fy = east * look.ex + south * look.sx, east * look.ey + south * look.sy
    local len = math.sqrt(fx * fx + fy * fy)
    if len < 0.0001 then fx, fy, len = 0, -1, 1 end
    fx, fy = fx / len, fy / len
    local rx, ry = -fy, fx
    local s = sz(8)
    if player:getVehicle() then
        local w, l = s * 0.7, s * 1.3
        self:quad(x + fx * l + rx * w, y + fy * l + ry * w, x + fx * l - rx * w, y + fy * l - ry * w,
            x - fx * l - rx * w, y - fy * l - ry * w, x - fx * l + rx * w, y - fy * l + ry * w, C.text, 1)
        return
    end
    local cone = s * 6
    self:quad(x, y, x + fx * cone + rx * cone * 0.6, y + fy * cone + ry * cone * 0.6,
        x + fx * cone - rx * cone * 0.6, y + fy * cone - ry * cone * 0.6, x, y, C.text, 0.12)
    self:quad(x + fx * s * 1.4, y + fy * s * 1.4, x - fx * s + rx * s, y - fy * s + ry * s,
        x - fx * s * 0.4, y - fy * s * 0.4, x - fx * s - rx * s, y - fy * s - ry * s, C.accent, 1)
end

function Mini.compassDirection(look, dx, dy)
    local sx, sy = dx * look.ex + dy * look.sx, dx * look.ey + dy * look.sy
    local len = math.sqrt(sx * sx + sy * sy)
    if len < 0.00001 then return dx, dy end
    return sx / len, sy / len
end

function Mini.screenTurn(look)
    if math.abs(look.ex) + math.abs(look.sx) < 0.00001 then return 0 end
    return math.atan2(-look.sx, look.ex)
end

function Panel:drawCompass(look)
    local ix, iy, w, h = self.inner:getX(), self.inner:getY(), self.inner:getWidth(), self.inner:getHeight()
    local cx, cy = ix + w / 2, iy + h / 2
    local font = self.rvfFont
    local margin = self.fontH * 0.75 + 2
    for i, p in ipairs(Mini.POINTS) do
        local vx, vy = Mini.compassDirection(look, p[2], p[3])
        local reach
        if self:round() then
            reach = w / 2 - margin
        else
            reach = math.min(math.abs(vx) > 0.001 and (w / 2 - margin) / math.abs(vx) or math.huge,
                math.abs(vy) > 0.001 and (h / 2 - margin) / math.abs(vy) or math.huge)
        end
        local tw = Theme.textWidth(p[1], font)
        local lx, ly = cx + vx * reach - tw / 2, cy + vy * reach - self.fontH / 2
        if i == 1 then
            self:drawRect(lx - 4, ly - 1, tw + 8, self.fontH + 2, 0.9, C.warn.r, C.warn.g, C.warn.b)
            Theme.text(self, p[1], lx, ly, C.text)
        else
            self:drawRect(lx - 3, ly - 1, tw + 6, self.fontH + 2, 0.55, 0, 0, 0)
            Theme.text(self, p[1], lx, ly, C.text)
        end
    end
end

function Panel:edgePoint(f, angle, dist)
    local ux, uy = math.cos(angle), math.sin(angle)
    if self:round() then return f.cx + ux * dist, f.cy + uy * dist, ux, uy end
    local m = math.max(math.abs(ux), math.abs(uy))
    local x, y = f.cx + ux * dist / m, f.cy + uy * dist / m
    if math.abs(uy) >= math.abs(ux) then return x, y, 0, uy < 0 and -1 or 1 end
    return x, y, ux < 0 and -1 or 1, 0
end

function Panel:drawTicks(f, turn)
    if RVFUI_mapTicks then
        RVFUI_mapTicks(self.javaObject, f.cx, f.r, f.band, turn, self:round(), C.text, self.fadeAlpha or 1)
        return
    end
    for _, t in ipairs(Mini.TICKS) do
        local from, to = f.r + f.band * (t.major and 0.17 or 0.31), f.r + f.band * (t.major and 0.78 or 0.64)
        local x, y, nx, ny = self:edgePoint(f, turn + math.rad(t.bearing) - math.pi / 2, (from + to) / 2)
        local half = (to - from) / 2
        local w = t.major and math.max(1.5, f.band * 0.11) or math.max(1, f.band * 0.067)
        Draw.line(self, x - nx * half, y - ny * half, x + nx * half, y + ny * half, w, C.text, t.major and 0.8 or 0.45)
    end
end

function Panel:drawBezel(f, look)
    local turn = Mini.screenTurn(look)
    if not self:round() then self:drawRectBorder(f.edge - 1, f.edge - 1, f.side + 2, f.side + 2, 0.22, 1, 1, 1) end
    self:drawTicks(f, turn)
    local letterH = Theme.fontHeight(f.letters)
    for i, p in ipairs(Mini.POINTS) do
        local x, y = self:edgePoint(f, turn + math.rad(p[4]) - math.pi / 2, f.r + f.band / 2)
        local tw = Theme.textWidth(p[1], f.letters)
        Theme.text(self, p[1], x - tw / 2, y - letterH / 2, i == 1 and C.amber or C.text, 1, f.letters)
    end
    local k = f.band / 18
    local heading = -math.pi / 2
    if not self.yaw and self.facing then heading = turn + self.facing end
    local x, y, nx, ny = self:edgePoint(f, heading, f.r + f.band)
    local bx, by = x + nx * 7 * k, y + ny * 7 * k
    local tx, ty = -ny * 6.5 * k, nx * 6.5 * k
    self:quad(x - nx * k, y - ny * k, bx + tx, by + ty, bx - tx, by - ty, x - nx * k, y - ny * k, C.amber, 1)
end

function Panel:buttonsShown()
    local mode = Mini.settings.buttons
    if mode == "never" then return false end
    return mode == "always" or self:isMouseOver()
end

function Panel:buttons()
    local f = self.f or self:measure()
    if f.kind == "bezel" then
        local out, r = {}, f.band * 0.7
        for _, stud in ipairs(Mini.STUDS) do
            local x, y = self:edgePoint(f, math.rad(stud[2]) - math.pi / 2, f.r + f.band * 0.95)
            out[#out + 1] = { id = stud[1], round = true, cx = x, cy = y, r = r, x = x - r, y = y - r, w = r * 2, h = r * 2 }
        end
        return out
    end
    local b = sz(BUTTON)
    local ix, iy, w, h = f.edge, f.edge, f.side, f.side
    if self:round() then
        local r = w / 2 - b * 0.75
        local step = (b + 4) / r
        local cx, cy = ix + w / 2, iy + h / 2
        local function at(id, text, angle)
            return { id = id, text = text, x = cx + math.cos(angle) * r - b / 2, y = cy + math.sin(angle) * r - b / 2, w = b, h = b }
        end
        local base = math.pi / 4
        return { at("zoomIn", "+", base - step / 2), at("zoomOut", "-", base + step / 2), at("map", "M", math.pi * 3 / 4), at("settings", "", -math.pi / 4) }
    end
    local y = iy + h - b - 6
    return {
        { id = "zoomIn", text = "+", x = ix + w - b * 2 - 10, y = y, w = b, h = b },
        { id = "zoomOut", text = "-", x = ix + w - b - 6, y = y, w = b, h = b },
        { id = "map", text = "M", x = ix + 6, y = y, w = b, h = b },
        { id = "settings", text = "", x = ix + w - b - 6, y = iy + 6, w = b, h = b },
    }
end

local function inside(b, x, y)
    if b.round then
        local dx, dy = x - b.cx, y - b.cy
        return dx * dx + dy * dy <= (b.r + 2) * (b.r + 2)
    end
    return x >= b.x and y >= b.y and x <= b.x + b.w and y <= b.y + b.h
end

function Panel:hit(x, y)
    if self:buttonsShown() then
        for _, b in ipairs(self:buttons()) do
            if inside(b, x, y) then return b.id end
        end
    end
    local f = self.f or self:measure()
    local g = sz(GRIP)
    if not Mini.settings.locked and x >= f.box - g and y >= f.box - g and x <= f.box and y <= f.box then return "grip" end
    return nil
end

function Panel:drawIcon(b)
    local x, y, s = b.cx, b.cy, b.r * 0.5
    local w = math.max(1.5, b.r * 0.16)
    if b.id == "zoomIn" or b.id == "zoomOut" then
        Draw.line(self, x - s, y, x + s, y, w, C.text, 1)
        if b.id == "zoomIn" then Draw.line(self, x, y - s, x, y + s, w, C.text, 1) end
    elseif b.id == "settings" then
        if self.gear then self:drawTextureScaled(self.gear, x - s * 1.3, y - s * 1.3, s * 2.6, s * 2.6, 1, 1, 1, 1) end
    elseif b.id == "map" then
        local p = { -1, -0.58, -0.33, -0.92, 0.33, -0.58, 1, -0.92, 1, 0.58, 0.33, 0.92, -0.33, 0.58, -1, 0.92 }
        for i = 1, 15, 2 do
            local j = i + 2 > 16 and 1 or i + 2
            Draw.line(self, x + p[i] * s, y + p[i + 1] * s, x + p[j] * s, y + p[j + 1] * s, w * 0.8, C.text, 1)
        end
        Draw.line(self, x - 0.33 * s, y - 0.92 * s, x - 0.33 * s, y + 0.58 * s, w * 0.6, C.text, 0.8)
        Draw.line(self, x + 0.33 * s, y - 0.58 * s, x + 0.33 * s, y + 0.92 * s, w * 0.6, C.text, 0.8)
    elseif b.id == "lock" then
        local c = Mini.settings.locked and C.amber or C.text
        self:quad(x - s * 0.8, y - s * 0.15, x + s * 0.8, y - s * 0.15, x + s * 0.8, y + s * 0.9, x - s * 0.8, y + s * 0.9, c, 1)
        local lift = Mini.settings.locked and 0 or s * 0.35
        Draw.line(self, x - s * 0.5, y - s * 0.15, x - s * 0.5, y - s * 0.75 - lift, w, c, 1)
        Draw.line(self, x + s * 0.5, y - s * 0.15 - lift, x + s * 0.5, y - s * 0.75 - lift, w, c, 1)
        Draw.line(self, x - s * 0.5 - w / 2, y - s * 0.75 - lift, x + s * 0.5 + w / 2, y - s * 0.75 - lift, w, c, 1)
    end
end

function Panel:drawStuds()
    local mx, my = self:getMouseX(), self:getMouseY()
    local hot
    for _, b in ipairs(self:buttons()) do
        local over = inside(b, mx, my)
        if over then hot = b end
        self:disc(b.cx, b.cy, b.r, WHITE, over and 0.55 or 0.3)
        self:disc(b.cx, b.cy, b.r - 1, C.glass, 0.95)
        self:drawIcon(b)
    end
    if not hot then return end
    local f = self.f
    local text = hot.id == "lock" and Mini.settings.locked and "Unlock" or Mini.STUD_NAMES[hot.id]
    local tw = Theme.textWidth(text, self.rvfFont)
    local dx, dy = f.cx - hot.cx, f.cy - hot.cy
    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
    local push = hot.r + 4 + tw / 2
    local lx, ly = hot.cx + dx / len * push - tw / 2, hot.cy + dy / len * (hot.r + 4 + self.fontH / 2) - self.fontH / 2
    self:drawRect(lx - 4, ly - 1, tw + 8, self.fontH + 2, 0.85, C.glass.r, C.glass.g, C.glass.b)
    Theme.text(self, text, lx, ly, C.text)
end

function Panel:drawGrip(f)
    if Mini.settings.locked then return end
    local g = sz(GRIP)
    local x, y = f.box - 2, f.box - 2
    for i = 1, 3 do
        local k = g * i / 3
        Draw.line(self, x - k, y, x, y - k, math.max(1, sz(1.5)), C.amber, 0.85)
    end
end

function Panel:drawSquares()
    local over = self:isMouseOver()
    for _, b in ipairs(self:buttons()) do
        self:drawRect(b.x, b.y, b.w, b.h, over and 0.85 or 0.45, C.panel.r, C.panel.g, C.panel.b)
        self:drawRectBorder(b.x, b.y, b.w, b.h, over and 0.9 or 0.4, C.accent.r, C.accent.g, C.accent.b)
        if b.id == "settings" then
            if self.gear then self:drawTextureScaled(self.gear, b.x + 3, b.y + 3, b.w - 6, b.h - 6, over and 1 or 0.6, 1, 1, 1) end
        else
            local tw = Theme.textWidth(b.text, self.rvfFont)
            Theme.text(self, b.text, b.x + (b.w - tw) / 2, b.y + (b.h - self.fontH) / 2, C.text, over and 1 or 0.6)
        end
    end
end

function Panel:drawButtons(f)
    if self:buttonsShown() then
        if f.kind == "bezel" then self:drawStuds() else self:drawSquares() end
    end
    if self:isMouseOver() then self:drawGrip(f) end
end

function Panel:drawRoute()
    local Draw = UI.RouteMap
    if not Draw.pending() then return end
    local inner = self.inner
    local rect = { x = inner:getX(), y = inner:getY(), w = inner:getWidth(), h = inner:getHeight() }
    local inside = self:round() and function(x, y) return self:inMap(x, y) end or nil
    Draw.all(Draw.view(self, inner.mapAPI, rect.x, rect.y, rect, inside), Draw.MINIMAP)
end

function Panel:drawGrid(player)
    if not (self:isMouseOver() and UI.MapNotes.gridShown()) then return end
    local at = player:getVehicle() or player
    local text = UI.MapNotes.gridRef(at:getX(), at:getY())
    local tw = Theme.textWidth(text, self.rvfFont)
    local x, y = self.inner:getX() + (self.inner:getWidth() - tw) / 2, self.inner:getY() + sz(6)
    self:drawRect(x - 4, y - 1, tw + 8, self.fontH + 2, 0.7, 0, 0, 0)
    Theme.text(self, text, x, y + 1, C.text)
end

function Panel:drawPlate(f)
    local lines = self:plateLines()
    if #lines == 0 then return end
    local padX, padY = sz(10), sz(4)
    local widest = 0
    for _, line in ipairs(lines) do widest = math.max(widest, Theme.textWidth(line.text, self.rvfFont)) end
    local left, right = self.plateLeft or f.pad, self.plateRight or f.box - f.pad
    local w = math.min(right - left, widest + padX * 2)
    local x, top = math.max(left, math.min(right - w, (f.box - w) / 2)), f.box + sz(4)
    Theme.panel(self, Theme.tex.inner, x, top, w, padY * 2 + #lines * (self.fontH + 1), 0.86, C.glass)
    for i, line in ipairs(lines) do
        local text = Theme.fit(line.text, w - padX * 2, self.rvfFont)
        local tw = Theme.textWidth(text, self.rvfFont)
        Theme.text(self, text, x + (w - tw) / 2, top + padY + (i - 1) * (self.fontH + 1), line.color)
    end
end

function Panel:render()
    if not self.inner then return end
    local player = getSpecificPlayer(self.pn)
    local f = self.f or self:measure()
    local look = self:readLook()
    self:drawRoute()
    self:drawDots(look)
    if player then self:drawPlayer(player, look) end
    if self.stencilOn then
        self:clearStencilRect()
        self.stencilOn = nil
    end
    if f.kind == "bezel" then
        self:drawBezel(f, look)
    else
        self:drawCompass(look)
        if f.kind == "thin" and not self:round() then
            self:drawRectBorder(0, 0, f.box, f.box, 1, C.accent.r, C.accent.g, C.accent.b)
        end
    end
    self:drawButtons(f)
    if player then self:drawGrid(player) end
    self:drawPlate(f)
end

function Panel:canMove() return self:getIsVisible() end

Float.movable(Panel, function(panel, x, y)
    local start = panel.clickStart
    panel.clickStart = nil
    if start and math.abs(x - start.x) + math.abs(y - start.y) < CLICK_SLOP then
        ISWorldMap.ToggleWorldMap(panel.pn)
        return
    end
    Mini.settings.x, Mini.settings.y = x, y
    Mini.save()
end, function() return Mini.settings end)

Float.fadeable(Panel)

function Mini.zoomBy(steps)
    local s = Mini.settings
    s.zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, s.zoom + steps))
    Mini.saveSoon()
end

function Mini.saveIfDue(now)
    if Mini.saveAt and (not now or now >= Mini.saveAt) then
        Mini.saveAt = nil
        Mini.save()
    end
end

function Mini.toggleLock()
    Mini.settings.locked = not Mini.settings.locked
    Mini.save()
end

function Mini.reset()
    Mini.settings = Mini.defaults()
    Mini.save()
end

local beginMove, moveTo, endMove = Panel.onMouseDown, Panel.onMouseMove, Panel.onMouseUp

function Panel:onMouseDown(x, y)
    local hit = self:hit(x, y)
    if hit == "zoomIn" then Mini.zoomBy(0.5) return true end
    if hit == "zoomOut" then Mini.zoomBy(-0.5) return true end
    if hit == "settings" then UI.Settings.open("minimap") return true end
    if hit == "lock" then Mini.toggleLock() return true end
    if hit == "map" or (Mini.settings.locked and hit == nil) then
        ISWorldMap.ToggleWorldMap(self.pn)
        return true
    end
    if hit == "grip" and not Mini.settings.locked then
        self.resizing = true
        if self.setCapture then self:setCapture(true) end
        return true
    end
    self.clickStart = { x = self:getX(), y = self:getY() }
    return beginMove(self, x, y)
end

function Panel:onMouseMove(dx, dy)
    if self.resizing then
        local f = self.f or self:measure()
        local side = math.max(getMouseX() - self:getAbsoluteX(), getMouseY() - self:getAbsoluteY()) - f.edge * 2
        Mini.settings.side = math.max(MIN_SIDE, math.min(MAX_SIDE, math.floor(side)))
        self:place()
        return true
    end
    return moveTo(self, dx, dy)
end
Panel.onMouseMoveOutside = Panel.onMouseMove

function Panel:onMouseUp(x, y)
    if self.resizing then
        self.resizing = nil
        if self.setCapture then self:setCapture(false) end
        Mini.save()
        return true
    end
    return endMove(self, x, y)
end
Panel.onMouseUpOutside = Panel.onMouseUp

function Panel:onMouseWheel(del)
    Mini.zoomBy(-del * 0.5)
    return true
end

function Mini.fillMenu(menu, wx, wy)
    local s = Mini.settings
    menu:addOption("Settings...", nil, function() UI.Settings.open("minimap") end)
    local player = UI.player()
    if player then
        local route = menu:getNew(menu)
        UI.Route.fillMenu(route, player, wx, wy)
        menu:addSubMenu(menu:addOption("Route"), route)
    end
    local zombies = menu:getNew(menu)
    for _, id in ipairs(Mini.ZOMBIE_MODES) do
        zombies:addOption(Mini.ZOMBIE_NAMES[id] .. (s.zombies == id and "  (on)" or ""), nil, function() s.zombies = id; Mini.save() end)
    end
    menu:addSubMenu(menu:addOption("Zombie dots"), zombies)
    if UI.options.hudAlarm then UI.Alarm.addMenuOption(menu) end
    local north = menu:addOption(Float.toggleLabel(s.view == "north" or not Mini.canTurn(), "North up"), nil, function()
        s.view = s.view == "north" and "camera" or "north"
        Mini.save()
    end)
    if not Mini.canTurn() then
        north.notAvailable = true
        north.toolTip = Float.tip(NEEDS_JAVA)
    end
    Float.lockOption(menu, s, Mini.save)
end

function Panel:onRightMouseUp(x, y)
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if not menu then return true end
    local inner = self.inner
    if inner and x and self:inMap(x, y) then
        local ux, uy = x - inner:getX(), y - inner:getY()
        Mini.fillMenu(menu, inner.mapAPI:uiToWorldX(ux, uy), inner.mapAPI:uiToWorldY(ux, uy))
    else
        Mini.fillMenu(menu)
    end
    return true
end

local function choiceRow(key, label, tip, extra)
    local row = { kind = "choice", label = label, tip = tip, choices = Mini.CHOICES[key],
        get = function() return Mini.settings[key] end,
        set = function(value) Mini.settings[key] = value; Mini.saveSoon() end }
    for k, v in pairs(extra or {}) do row[k] = v end
    return row
end

local function tickRow(key, label, tip, extra)
    local row = { kind = "tick", label = label, tip = tip,
        get = function() return Mini.settings[key] ~= false end,
        set = function(value) Mini.settings[key] = value == true; Mini.saveSoon() end }
    for k, v in pairs(extra or {}) do row[k] = v end
    return row
end

local turning = { enabled = function() return Mini.canTurn() end, why = NEEDS_JAVA .. ", so the map stays north up." }
local sizes = {}
for _, id in ipairs(Float.SIZE_ORDER) do sizes[#sizes + 1] = { id, Float.SIZE_NAMES[id] } end

Mini.PAGE = { id = "minimap", title = "Minimap", order = 10, resetLabel = "Reset the minimap",
    note = "Changes show on the map at once and are saved.", reset = function() Mini.reset() end,
    why = "The RVF minimap is off in Mod Options, or the sandbox settings turn the minimap off.",
    enabled = function() return Mini.panel ~= nil end, sections = {
    { title = "Frame", rows = {
        choiceRow("shape", "Shape", "Square gets the same frame, with the letters on its edge."),
        choiceRow("frame", "Frame", "Compass bezel: a ring with a mark every 15 degrees that turns with the map. Thin line is the old look."),
        choiceRow("buttons", "Buttons", "Settings, zoom, world map and lock. Never: scroll to zoom, click for the world map, right-click for the rest."),
        { kind = "slider", label = "Map size", tip = "Or drag the corner grip.", min = MIN_SIDE, max = MAX_SIDE, step = 2,
            get = function() return Mini.side() end, set = function(v) Mini.settings.side = v; Mini.saveSoon() end,
            show = function(v) return math.floor(v) .. " px" end },
        { kind = "choice", label = "Ring and text size", tip = "On top of the RVF UI text size in Mod Options.", choices = sizes,
            get = function() return Mini.settings.size end, set = function(v) Mini.settings.size = v; Mini.saveSoon() end },
        { kind = "slider", label = "Frame opacity", tip = "The ring, letters, buttons, dots and the lines under the map. The map itself stays solid.",
            min = 20, max = 100, step = 5, get = function() return Mini.settings.opacity end,
            set = function(v) Mini.settings.opacity = v; Mini.saveSoon() end, show = function(v) return math.floor(v) .. "%" end },
        tickRow("fade", "Fade when nothing changes", "Fades to a third after 8 seconds without new dots or lines. Pointing at it brings it back."),
        tickRow("locked", "Lock in place", "No dragging or resizing. A click still opens the world map."),
    } },
    { title = "Map", rows = {
        choiceRow("view", "View", "Turns with you: the top is always where you face.", turning),
        choiceRow("drive", "In a vehicle", "What the map turns with while you drive.", turning),
        choiceRow("tilt", "Tilt when it turns", "Leans the map back so you see further ahead.", turning),
        tickRow("ahead", "Show more ahead", "You sit below the centre while the map turns with you.", turning),
        tickRow("speedZoom", "Zoom out when driving fast", "Up to two steps out at 120 km/h."),
    } },
    { title = "On the map", rows = {
        choiceRow("zombies", "Zombie dots", "Seen or heard: only the zombies your character can see or hear, as the game decides."),
        tickRow("alife", "A-Life people", "Their dots, from A-Life NPCs on Map.",
            { enabled = function() return UI.ALife.mapMod() ~= nil end, why = "Needs the A-Life NPCs on Map mod." }),
        tickRow("symbols", "Your map notes", "The symbols and notes you put on the world map."),
    } },
    { title = "Under the map", rows = {
        choiceRow("line1", "Line 1", "The street you are on and the town around you. It hides between towns off the road."),
        choiceRow("line2", "Line 2", "Next turn: on a route, else your nearest map note. Grid reference needs the MGRS mod.",
            { choiceOk = function(id) return id ~= "grid" or UI.MapNotes.gridShown() end }),
    } },
} }
UI.Settings.addPage(Mini.PAGE)

function Mini.hideGameMinimap()
    local mm = getPlayerMiniMap and getPlayerMiniMap(0)
    if mm and mm:isReallyVisible() then mm:removeFromUIManager() end
end

function Mini.ensure()
    if not getSpecificPlayer(0) then return end
    local wanted = UI.options.hudMinimap and Mini.allowed()
    if wanted and not Mini.panel then
        Mini.load()
        Mini.panel = Panel:new(0)
        Mini.panel:initialise()
        Mini.panel:instantiate()
        Mini.panel:addToUIManager()
    elseif not wanted and Mini.panel then
        Mini.saveIfDue()
        Mini.panel:removeFromUIManager()
        Mini.panel = nil
    end
end

function Mini.onTick()
    local now = getTimestampMs()
    Mini.saveIfDue(now)
    if not Mini.panel then return end
    Mini.hideGameMinimap()
    Mini.panel:tick(now)
end

Events.OnTick.Add(Mini.onTick)
table.insert(UI.onOptionsApplied, Mini.ensure)

return Mini
