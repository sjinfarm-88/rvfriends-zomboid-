require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "ISUI/Maps/ISMiniMap"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/MapNotes"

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

Mini.ZOMBIE_MODES = { "visible", "all", "off" }
Mini.ZOMBIE_NAMES = { visible = "Only the ones you can see", all = "All nearby", off = "Off" }

function Mini.defaults()
    return Float.lookDefaults({ x = -1, y = -1, side = -1, zoom = 18, zombies = "visible", notes = true, locked = false }, false)
end
Mini.settings = Mini.defaults()

function Mini.encode(s)
    return Float.encodeLook(s, {
        "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "side=" .. math.floor(s.side), "zoom=" .. s.zoom,
        "zombies=" .. s.zombies, "notes=" .. (s.notes and "1" or "0"), "locked=" .. (s.locked and "1" or "0"),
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

function Mini.zombiesNear(player, list, mode, range)
    local out = {}
    if mode == "off" or not list then return out end
    local px, py, pz = player:getX(), player:getY(), math.floor(player:getZ())
    local pn = player:getPlayerNum()
    local r2 = range * range
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z and not z:isDead() and math.floor(z:getZ()) == pz then
            local dx, dy = z:getX() - px, z:getY() - py
            if dx * dx + dy * dy <= r2 then
                local sq = mode == "visible" and z:getCurrentSquare() or nil
                if mode == "all" or (sq and sq:isCanSee(pn)) then out[#out + 1] = { x = z:getX(), y = z:getY() } end
            end
        end
    end
    return out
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
    api:centerOn(at:getX(), at:getY())
end

function Panel:tick(now)
    local player = getSpecificPlayer(self.pn)
    local wanted = player ~= nil and not player:isDead() and not (UI.screenCovered and UI.screenCovered())
    if wanted ~= self:getIsVisible() then self:setVisible(wanted) end
    if not wanted then return end
    if now >= self.nextDots then
        self.nextDots = now + DOTS_MS
        local cell = getCell()
        self.dots = Mini.zombiesNear(player, cell and cell:getZombieList(), Mini.settings.zombies, ZOMBIE_RANGE)
        Float.noteContent(self, #self.dots, now)
    end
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
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.94)
    local player = getSpecificPlayer(self.pn)
    if player then self:follow(player) end
end

function Panel:toPanel(wx, wy)
    local api = self.inner.mapAPI
    return api:worldToUIX(wx, wy) + self.inner:getX(), api:worldToUIY(wx, wy) + self.inner:getY()
end

function Panel:inMap(x, y)
    local ix, iy = self.inner:getX(), self.inner:getY()
    return x >= ix and y >= iy and x <= ix + self.inner:getWidth() and y <= iy + self.inner:getHeight()
end

function Panel:quad(x1, y1, x2, y2, x3, y3, x4, y4, c, a)
    self.javaObject:DrawTexture(nil, x1, y1, x2, y2, x3, y3, x4, y4, c.r, c.g, c.b, a * (self.fadeAlpha or 1))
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

function Panel:drawCompass()
    local ix, iy, w, h = self.inner:getX(), self.inner:getY(), self.inner:getWidth(), self.inner:getHeight()
    local font = self.rvfFont
    local letters = { { "N", ix + w / 2, iy + 4 }, { "S", ix + w / 2, iy + h - self.fontH - 4 },
        { "W", ix + 6, iy + (h - self.fontH) / 2 }, { "E", ix + w - 6, iy + (h - self.fontH) / 2 } }
    for i, l in ipairs(letters) do
        local tw = Theme.textWidth(l[1], font)
        local lx = l[2] - tw / 2
        if i == 3 then lx = l[2] elseif i == 4 then lx = l[2] - tw end
        self:drawRect(lx - 3, l[3] - 1, tw + 6, self.fontH + 2, 0.55, 0, 0, 0)
        Theme.text(self, l[1], lx, l[3], i == 1 and C.accent or C.text)
    end
end

function Panel:buttons()
    local b = sz(BUTTON)
    local ix, iy, w, h = self.inner:getX(), self.inner:getY(), self.inner:getWidth(), self.inner:getHeight()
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

function Panel:render()
    if not self.inner then return end
    local player = getSpecificPlayer(self.pn)
    self:drawDots()
    if player then self:drawPlayer(player) end
    self:drawCompass()
    self:drawButtons()
    self:drawRectBorder(0, 0, self.width, Mini.side() + BORDER * 2, 1, C.accent.r, C.accent.g, C.accent.b)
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
    Mini.save()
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

function Mini.fillMenu(menu)
    local s = Mini.settings
    local zombies = menu:getNew(menu)
    for _, id in ipairs(Mini.ZOMBIE_MODES) do
        zombies:addOption(Mini.ZOMBIE_NAMES[id] .. (s.zombies == id and "  (on)" or ""), nil, function() s.zombies = id; Mini.save() end)
    end
    menu:addSubMenu(menu:addOption("Zombie dots"), zombies)
    menu:addOption(Float.toggleLabel(s.notes, "Nearest map notes under the map"), nil, function() s.notes = not s.notes; Mini.save() end)
    Float.lookMenu(menu, s, Mini.save)
    Float.lockOption(menu, s, Mini.save)
    menu:addOption("Reset size and position", nil, function()
        s.x, s.y, s.side = -1, -1, -1
        Mini.save()
    end)
end

function Panel:onRightMouseUp()
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if menu then Mini.fillMenu(menu) end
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
        Mini.panel:removeFromUIManager()
        Mini.panel = nil
    end
end

function Mini.onTick()
    if not Mini.panel then return end
    Mini.hideGameMinimap()
    Mini.panel:tick(getTimestampMs())
end

Events.OnTick.Add(Mini.onTick)
table.insert(UI.onOptionsApplied, Mini.ensure)

return Mini
