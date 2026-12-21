require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "ISUI/Maps/ISMiniMap"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/MapNotes"
require "RVFUI/Senses"
require "RVFUI/RouteMap"
require "RVFUI/Alarm"
require "RVFUI/ALife"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
if UI.MiniMap then return end

local Mini = {}
UI.MiniMap = Mini
local sz = Float.sizer(function() return Mini.settings end)

local FILE = "RVFUI_minimap.txt"
local NOTES_MS = 2000
local SHOWN_NOTES = 2
local BASE_SIDE = 220
local MIN_SIDE, MAX_SIDE = 120, 700
local BORDER = 3
local GRIP = 14
local BUTTON = 22
local DOTS_MS = 250
local ZOMBIE_RANGE = 70
local ZOOM_MIN, ZOOM_MAX = 12, 20
local SPEED_ZOOM_OUT = 2
local SPEED_FOR_FULL_ZOOM_OUT = 120
local CLICK_SLOP = 3
local TILT = 0.75
local AHEAD = 0.22
local TURN_EASE_MS = 100
local CIRCLE = "media/ui/circle.png"
local SAVE_DELAY_MS = 1000

Mini.ZOMBIE_MODES = { "visible", "all", "off" }
Mini.ZOMBIE_NAMES = { visible = "Only the ones you can see or hear", all = "All nearby", off = "Off" }
Mini.CHOICES = {
    view = { { "camera", "Turns with you" }, { "north", "North up" } },
    drive = { { "vehicle", "Follows the vehicle" }, { "camera", "Follows the camera" } },
    shape = { { "round", "Round" }, { "square", "Square" } },
    tilt = { { "driving", "While driving" }, { "off", "Never" }, { "always", "Always" } },
}
Mini.MENU_NAMES = { view = "Map view", drive = "In a vehicle", shape = "Shape", tilt = "Tilt when it turns" }

local function known(key, value)
    for _, c in ipairs(Mini.CHOICES[key]) do if c[1] == value then return true end end
    return false
end

function Mini.defaults()
    return Float.lookDefaults({ x = -1, y = -1, side = -1, zoom = 18, zombies = "visible", notes = true, locked = false,
        view = "camera", drive = "vehicle", shape = "round", tilt = "driving", ahead = true }, false)
end
Mini.settings = Mini.defaults()

function Mini.encode(s)
    return Float.encodeLook(s, {
        "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "side=" .. math.floor(s.side), "zoom=" .. s.zoom,
        "zombies=" .. s.zombies, "notes=" .. (s.notes and "1" or "0"), "locked=" .. (s.locked and "1" or "0"),
        "view=" .. (s.view or "camera"), "drive=" .. (s.drive or "vehicle"), "shape=" .. (s.shape or "round"),
        "tilt=" .. (s.tilt or "driving"), "ahead=" .. (s.ahead == false and "0" or "1"),
    })
end

function Mini.decode(lines)
    local kv = Float.pairsOf(lines)
    local s = Mini.defaults()
    s.x, s.y = tonumber(kv.x) or s.x, tonumber(kv.y) or s.y
    s.side = tonumber(kv.side) or s.side
    s.zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, tonumber(kv.zoom) or s.zoom))
    if Mini.ZOMBIE_NAMES[kv.zombies or ""] then s.zombies = kv.zombies end
    if kv.notes then s.notes = kv.notes == "1" end
    s.locked = kv.locked == "1"
    for key in pairs(Mini.CHOICES) do
        if known(key, kv[key]) then s[key] = kv[key] end
    end
    if kv.ahead then s.ahead = kv.ahead == "1" end
    return Float.decodeLook(kv, s)
end

function Mini.save() Float.writeLines(FILE, Mini.encode(Mini.settings)) end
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

function Mini.nearestLine(player)
    local ok, list = pcall(UI.MapNotes.collect, player)
    if not ok or #list == 0 then return nil end
    local sorted = UI.MapNotes.filter(list, "all", "", "nearest")
    local parts = {}
    for i = 1, math.min(SHOWN_NOTES, #sorted) do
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
    api:setBoolean("MiniMapSymbols", true)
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
    self.inner = Inner:new(BORDER, BORDER, Mini.side(), Mini.side(), self.pn)
    self:addChild(self.inner)
    Mini.loadMap(self.inner)
    self.circle = getTexture(CIRCLE)
end

function Panel:round()
    return Mini.settings.shape == "round" and self.circle ~= nil
end

function Panel:notesHeight()
    return (Mini.settings.notes and self.notesText) and (self.fontH + 6) or 0
end

function Panel:place()
    local side = Mini.side()
    self:setWidth(side + BORDER * 2)
    self:setHeight(side + BORDER * 2 + self:notesHeight())
    if self.inner then
        self.inner:setWidth(side)
        self.inner:setHeight(side)
    end
    local s = Mini.settings
    local x = s.x >= 0 and s.x or getCore():getScreenWidth() - self.width - 20
    local y = s.y >= 0 and s.y or getCore():getScreenHeight() - self.height - sz(120)
    x, y = Float.clampToScreen(self, x, y)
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
    local vehicle = player:getVehicle()
    local target = Mini.settings.zoom
    if vehicle then target = Mini.speedZoom(target, vehicle:getCurrentSpeedKmHour()) end
    if not self.zoomNow or math.abs(self.zoomNow - target) > 0.02 then
        self.zoomNow = self.zoomNow and self.zoomNow + (target - self.zoomNow) * 0.1 or target
        api:setZoom(self.zoomNow)
    end
    local at = vehicle or player
    local x, y = at:getX(), at:getY()
    local yaw = self:turnView(player, vehicle, getTimestampMs())
    if yaw and Mini.settings.ahead then x, y = self:aheadOf(x, y, yaw) end
    self.centreX, self.centreY = x, y
    api:centerOn(x, y)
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
        if mode == "all" and list then
            self.dotScan = Mini.newScan(player, list, ZOMBIE_RANGE)
        else
            self.dots = Mini.zombiesNear(player, list, mode, ZOMBIE_RANGE)
            Float.noteContent(self, #self.dots, now)
        end
    end
    if self.dotScan and Mini.stepScan(self.dotScan) then
        self.dots = self.dotScan.out
        self.dotScan = nil
        Float.noteContent(self, #self.dots, now)
    end
    UI.guard("A-Life NPCs on the minimap", UI.ALife.feedMap, player, now, Panel.reach, self)
    if not self.notesAt or now - self.notesAt > NOTES_MS then
        self.notesAt = now
        self.notesText = Mini.settings.notes and Mini.nearestLine(player) or nil
    end
end

function Panel:prerender()
    local now = getTimestampMs()
    Float.updateFade(self, Mini.settings, now)
    self.fontH = Theme.fontHeight(self.rvfFont)
    if not self.moving and not self.resizing then self:place() end
    local player = getSpecificPlayer(self.pn)
    if player then self:follow(player) end
    local ix, iy, side = self.inner:getX(), self.inner:getY(), self.inner:getWidth()
    if self:round() then
        if self.inner.javaObject.setDoStencil then self.inner.javaObject:setDoStencil(false) end
        local rim = BORDER + 1
        self:drawTextureScaled(self.circle, ix - rim, iy - rim, side + rim * 2, side + rim * 2, 1, C.accent.r, C.accent.g, C.accent.b)
        self:drawTextureScaled(self.circle, ix, iy, side, side, 1, C.panel.r, C.panel.g, C.panel.b)
        local notesH = self:notesHeight()
        if notesH > 0 then Theme.panel(self, Theme.tex.inner, 0, self.height - notesH, self.width, notesH, 0.94) end
        self:setStencilCircle(ix, iy, side, side)
        self.stencilOn = true
    else
        if self.inner.javaObject.setDoStencil then self.inner.javaObject:setDoStencil(true) end
        Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.94)
    end
end

function Panel:toPanel(wx, wy)
    local api = self.inner.mapAPI
    return api:worldToUIX(wx, wy) + self.inner:getX(), api:worldToUIY(wx, wy) + self.inner:getY()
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

function Panel:drawDots()
    local d = math.max(2, math.floor(sz(3)))
    for _, z in ipairs(self.dots) do
        local x, y = self:toPanel(z.x, z.y)
        if self:inMap(x - d, y - d) and self:inMap(x + d, y + d) then
            self:quad(x - d, y - d, x + d, y - d, x + d, y + d, x - d, y + d, C.warn, 0.95)
        end
    end
end

function Panel:drawPlayer(player)
    local x, y = self:toPanel(player:getX(), player:getY())
    local f = player:getForwardDirection()
    local ax, ay = self:toPanel(player:getX() + f:getX(), player:getY() + f:getY())
    local fx, fy = ax - x, ay - y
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

Mini.POINTS = { { "N", 0, -1 }, { "E", 1, 0 }, { "S", 0, 1 }, { "W", -1, 0 } }

function Panel:compassDirection(dx, dy)
    local wx, wy = self.centreX, self.centreY
    if not wx then return dx, dy end
    local api = self.inner.mapAPI
    local sx = api:worldToUIX(wx + dx * 10, wy + dy * 10) - api:worldToUIX(wx, wy)
    local sy = api:worldToUIY(wx + dx * 10, wy + dy * 10) - api:worldToUIY(wx, wy)
    local len = math.sqrt(sx * sx + sy * sy)
    if len < 0.0001 then return dx, dy end
    return sx / len, sy / len
end

function Panel:drawCompass()
    local ix, iy, w, h = self.inner:getX(), self.inner:getY(), self.inner:getWidth(), self.inner:getHeight()
    local cx, cy = ix + w / 2, iy + h / 2
    local font = self.rvfFont
    local margin = self.fontH * 0.75 + 2
    for i, p in ipairs(Mini.POINTS) do
        local vx, vy = self:compassDirection(p[2], p[3])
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

function Panel:buttons()
    local b = sz(BUTTON)
    local ix, iy, w, h = self.inner:getX(), self.inner:getY(), self.inner:getWidth(), self.inner:getHeight()
    if self:round() then
        local r = w / 2 - b * 0.75
        local step = (b + 4) / r
        local cx, cy = ix + w / 2, iy + h / 2
        local function at(id, text, angle)
            return { id = id, text = text, x = cx + math.cos(angle) * r - b / 2, y = cy + math.sin(angle) * r - b / 2, w = b, h = b }
        end
        local base = math.pi / 4
        return { at("zoomIn", "+", base - step / 2), at("zoomOut", "-", base + step / 2), at("map", "M", math.pi * 3 / 4) }
    end
    local y = iy + h - b - 6
    return {
        { id = "zoomIn", text = "+", x = ix + w - b * 2 - 10, y = y, w = b, h = b },
        { id = "zoomOut", text = "-", x = ix + w - b - 6, y = y, w = b, h = b },
        { id = "map", text = "M", x = ix + 6, y = y, w = b, h = b },
    }
end

function Panel:hit(x, y)
    for _, b in ipairs(self:buttons()) do
        if x >= b.x and y >= b.y and x <= b.x + b.w and y <= b.y + b.h then return b.id end
    end
    local ix, iy = self.inner:getX() + self.inner:getWidth(), self.inner:getY() + self.inner:getHeight()
    if x >= ix - GRIP and y >= iy - GRIP and x <= ix + BORDER and y <= iy + BORDER then return "grip" end
    return nil
end

function Panel:drawButtons()
    local over = self:isMouseOver()
    for _, b in ipairs(self:buttons()) do
        self:drawRect(b.x, b.y, b.w, b.h, over and 0.85 or 0.45, C.panel.r, C.panel.g, C.panel.b)
        self:drawRectBorder(b.x, b.y, b.w, b.h, over and 0.9 or 0.4, C.accent.r, C.accent.g, C.accent.b)
        local tw = Theme.textWidth(b.text, self.rvfFont)
        Theme.text(self, b.text, b.x + (b.w - tw) / 2, b.y + (b.h - self.fontH) / 2, C.text, over and 1 or 0.6)
    end
    if over and not Mini.settings.locked then
        local gx, gy = self.inner:getX() + self.inner:getWidth(), self.inner:getY() + self.inner:getHeight()
        for i = 1, 3 do self:drawRect(gx - i * 4, gy - 2, 2, 2, 0.9, C.accent.r, C.accent.g, C.accent.b) end
        for i = 1, 3 do self:drawRect(gx - 2, gy - i * 4, 2, 2, 0.9, C.accent.r, C.accent.g, C.accent.b) end
    end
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
    local x, y = self.inner:getX(), self.inner:getY()
    self:drawRect(x, y, Theme.textWidth(text, self.rvfFont) + 8, self.fontH + 2, 0.7, 0, 0, 0)
    Theme.text(self, text, x + 4, y + 1, C.text)
end

function Panel:render()
    if not self.inner then return end
    local player = getSpecificPlayer(self.pn)
    self:drawRoute()
    self:drawDots()
    if player then self:drawPlayer(player) end
    if self.stencilOn then
        self:clearStencilRect()
        self.stencilOn = nil
    end
    self:drawCompass()
    self:drawButtons()
    if player then self:drawGrid(player) end
    if not self:round() then
        self:drawRectBorder(0, 0, self.width, Mini.side() + BORDER * 2, 1, C.accent.r, C.accent.g, C.accent.b)
    end
    if Mini.settings.notes and self.notesText then
        local y = Mini.side() + BORDER * 2 + 3
        Theme.text(self, Theme.fit(self.notesText, self.width - 12, self.rvfFont), 6, y, C.dim)
    end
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
    Mini.saveAt = getTimestampMs() + SAVE_DELAY_MS
end

function Mini.saveIfDue(now)
    if Mini.saveAt and (not now or now >= Mini.saveAt) then
        Mini.saveAt = nil
        Mini.save()
    end
end

local beginMove, moveTo, endMove = Panel.onMouseDown, Panel.onMouseMove, Panel.onMouseUp

function Panel:onMouseDown(x, y)
    local hit = self:hit(x, y)
    if hit == "zoomIn" then Mini.zoomBy(0.5) return true end
    if hit == "zoomOut" then Mini.zoomBy(-0.5) return true end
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
        local side = math.max(getMouseX() - self:getAbsoluteX(), getMouseY() - self:getAbsoluteY()) - BORDER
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
    if UI.options.hudAlarm then
        local alarm = menu:getNew(menu)
        UI.Alarm.fillMenu(alarm)
        menu:addSubMenu(menu:addOption("Zombie warning arcs"), alarm)
    end
    menu:addOption(Float.toggleLabel(s.notes, "Nearest map notes under the map"), nil, function() s.notes = not s.notes; Mini.save() end)
    for _, key in ipairs({ "view", "drive", "shape", "tilt" }) do
        local sub = menu:getNew(menu)
        for _, c in ipairs(Mini.CHOICES[key]) do
            sub:addOption(c[2] .. (s[key] == c[1] and "  (on)" or ""), nil, function() s[key] = c[1]; Mini.save() end)
        end
        local option = menu:addOption(Mini.MENU_NAMES[key])
        menu:addSubMenu(option, sub)
        if key ~= "shape" and not Mini.canTurn() then
            option.notAvailable = true
            option.toolTip = Float.tip("Turning the map needs ZombieBuddy and RVF UI's Java part")
        end
    end
    menu:addOption(Float.toggleLabel(s.ahead, "Show more ahead (you sit below the centre)"), nil, function() s.ahead = not s.ahead; Mini.save() end)
    Float.lookMenu(menu, s, Mini.save)
    Float.lockOption(menu, s, Mini.save)
    menu:addOption("Reset size and position", nil, function()
        s.x, s.y, s.side = -1, -1, -1
        Mini.save()
    end)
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
    if not Mini.panel then return end
    local now = getTimestampMs()
    Mini.saveIfDue(now)
    Mini.hideGameMinimap()
    Mini.panel:tick(now)
end

Events.OnTick.Add(Mini.onTick)
table.insert(UI.onOptionsApplied, Mini.ensure)

return Mini
