require "ISUI/ISContextMenu"
require "ISUI/Maps/ISWorldMap"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/MapNotes"
require "RVFUI/Route"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Route = UI.Route
local Notes = UI.MapNotes
if UI.RouteMap then return end

local Draw = {}
UI.RouteMap = Draw

local OUTLINE = { r = 0.04, g = 0.04, b = 0.04 }
local TRAIL_GAP = 7
local TRAIL_SAMPLE = 5
local DASH = 7
local MAX_DASHES = 160
Draw.WORLD_MAP = { width = 4, marker = 9, labels = true }
Draw.MINIMAP = { width = 3, marker = 6, labels = false }

function Draw.quad(ui, x1, y1, x2, y2, x3, y3, x4, y4, c, a)
    ui.javaObject:DrawPolygon(nil, x1, y1, x2, y2, x3, y3, x4, y4, c.r, c.g, c.b, a * (ui.fadeAlpha or 1))
end

function Draw.line(ui, x1, y1, x2, y2, w, c, a)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.01 then return end
    local nx, ny = -dy / len * w / 2, dx / len * w / 2
    Draw.quad(ui, x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, c, a)
end

function Draw.dashes(ui, x1, y1, x2, y2, w, c, a)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.01 then return end
    local dash = math.max(DASH, len / (MAX_DASHES * 2))
    local ux, uy = dx / len, dy / len
    local at = 0
    while at < len do
        local to = math.min(len, at + dash)
        Draw.line(ui, x1 + ux * at, y1 + uy * at, x1 + ux * to, y1 + uy * to, w, c, a)
        at = at + dash * 2
    end
end

function Draw.diamond(ui, x, y, r, c, a)
    Draw.quad(ui, x, y - r, x + r, y, x, y + r, x - r, y, c, a)
end

function Draw.clip(x1, y1, x2, y2, rect)
    local t0, t1 = 0, 1
    local dx, dy = x2 - x1, y2 - y1
    local edges = { { -dx, x1 - rect.x }, { dx, rect.x + rect.w - x1 }, { -dy, y1 - rect.y }, { dy, rect.y + rect.h - y1 } }
    for _, e in ipairs(edges) do
        local p, q = e[1], e[2]
        if p == 0 then
            if q < 0 then return nil end
        else
            local t = q / p
            if p < 0 then
                if t > t1 then return nil end
                if t > t0 then t0 = t end
            else
                if t < t0 then return nil end
                if t < t1 then t1 = t end
            end
        end
    end
    return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
end

function Draw.view(ui, api, ox, oy, rect, inside)
    local v = { ui = ui, api = api, ox = ox, oy = oy, rect = rect, inside = inside }
    local corners = { rect.x, rect.y, rect.x + rect.w, rect.y, rect.x, rect.y + rect.h, rect.x + rect.w, rect.y + rect.h }
    for i = 1, 7, 2 do
        local wx = api:uiToWorldX(corners[i] - ox, corners[i + 1] - oy)
        local wy = api:uiToWorldY(corners[i] - ox, corners[i + 1] - oy)
        v.minX, v.maxX = math.min(v.minX or wx, wx), math.max(v.maxX or wx, wx)
        v.minY, v.maxY = math.min(v.minY or wy, wy), math.max(v.maxY or wy, wy)
    end
    local cx, cy = (v.minX + v.maxX) / 2, (v.minY + v.maxY) / 2
    local dx = api:worldToUIX(cx + 10, cy) - api:worldToUIX(cx, cy)
    local dy = api:worldToUIY(cx + 10, cy) - api:worldToUIY(cx, cy)
    v.scale = math.sqrt(dx * dx + dy * dy) / 10
    return v
end

function Draw.toUI(v, wx, wy)
    return v.api:worldToUIX(wx, wy) + v.ox, v.api:worldToUIY(wx, wy) + v.oy
end

function Draw.sees(v, x1, y1, x2, y2)
    return not (math.max(x1, x2) < v.minX or math.min(x1, x2) > v.maxX or math.max(y1, y2) < v.minY or math.min(y1, y2) > v.maxY)
end

function Draw.shown(v, x, y)
    local r = v.rect
    if x < r.x or y < r.y or x > r.x + r.w or y > r.y + r.h then return false end
    return v.inside == nil or v.inside(x, y)
end

function Draw.path(v, path, progress, style)
    local solid, dashed = {}, {}
    local from = progress and progress.seg or 1
    local startX, startY = Route.pointAt(path, progress and progress.s or 0)
    for i = from, #path - 1 do
        local a, b = path[i], path[i + 1]
        local ax, ay = a.x, a.y
        if i == from then ax, ay = startX, startY end
        if Draw.sees(v, ax, ay, b.x, b.y) then
            local x1, y1 = Draw.toUI(v, ax, ay)
            local x2, y2 = Draw.toUI(v, b.x, b.y)
            x1, y1, x2, y2 = Draw.clip(x1, y1, x2, y2, v.rect)
            if x1 then
                local list = (a.leg and a.leg.offRoad) and dashed or solid
                list[#list + 1] = { x1, y1, x2, y2 }
            end
        end
    end
    local w = style.width
    for _, s in ipairs(solid) do Draw.line(v.ui, s[1], s[2], s[3], s[4], w + 2, OUTLINE, 0.8) end
    for _, s in ipairs(solid) do Draw.line(v.ui, s[1], s[2], s[3], s[4], w, C.accent, 0.95) end
    for _, s in ipairs(dashed) do Draw.dashes(v.ui, s[1], s[2], s[3], s[4], w, C.text, 0.85) end
end

function Draw.trail(v, trail, style)
    local every = math.max(1, math.floor(TRAIL_GAP / math.max(0.01, v.scale * TRAIL_SAMPLE)))
    local r = math.max(1.5, style.width / 2)
    for i = #trail, 1, -every do
        local p = trail[i]
        if Draw.sees(v, p.x, p.y, p.x, p.y) then
            local x, y = Draw.toUI(v, p.x, p.y)
            if Draw.shown(v, x, y) then Draw.diamond(v.ui, x, y, r, C.water, 0.85) end
        end
    end
end

function Draw.marker(v, wx, wy, style, c, label)
    if not Draw.sees(v, wx, wy, wx, wy) then return end
    local x, y = Draw.toUI(v, wx, wy)
    if not Draw.shown(v, x, y) then return end
    local r = style.marker
    Draw.diamond(v.ui, x, y, r + 2, OUTLINE, 0.9)
    Draw.diamond(v.ui, x, y, r, c, 1)
    Draw.diamond(v.ui, x, y, r * 0.4, C.text, 1)
    if not (style.labels and label and label ~= "") then return end
    local font = Theme.font()
    local w, h = Theme.textWidth(label, font) + 12, Theme.fontHeight(font) + 6
    v.ui:drawRect(x + r + 6, y - h / 2, w, h, 0.85, OUTLINE.r, OUTLINE.g, OUTLINE.b)
    v.ui:drawRectBorder(x + r + 6, y - h / 2, w, h, 0.9, c.r, c.g, c.b)
    v.ui:drawText(label, x + r + 12, y - h / 2 + 3, C.text.r, C.text.g, C.text.b, 1, font)
end

function Draw.goalLabel()
    local goal = Route.goal
    local g = Route.guidance()
    if not g then return goal.label end
    local eta = Route.minutesText(g.minutes)
    local head = goal.label ~= "" and (goal.label .. ", ") or ""
    return head .. Notes.distanceText(g.remaining) .. " to go" .. (eta and (", " .. eta) or "")
end

function Draw.pending()
    return Route.goal ~= nil or Route.pin ~= nil or (Route.settings.trail and Route.mode ~= "trail" and #Route.trail > 1)
end

function Draw.all(v, style)
    if Route.settings.trail and Route.mode ~= "trail" and #Route.trail > 1 then Draw.trail(v, Route.trail, style) end
    if Route.goal and Route.path then Draw.path(v, Route.path, Route.progress, style) end
    local pin = Route.pin
    if pin then Draw.marker(v, pin.x, pin.y, style, C.water, "Your vehicle: " .. pin.name) end
    local goal = Route.goal
    if goal then Draw.marker(v, goal.x, goal.y, style, C.accent, style.labels and Draw.goalLabel() or nil) end
end

function Draw.onWorldMap(map)
    Route.pump(getTimestampMs())
    if not map.mapAPI or not Draw.pending() then return end
    local v = Draw.view(map, map.mapAPI, 0, 0, { x = 0, y = 0, w = map:getWidth(), h = map:getHeight() })
    Draw.all(v, Draw.WORLD_MAP)
end

function Draw.mapMenu(map, x, y, handled)
    local player = getSpecificPlayer(0)
    if not player or not map.mapAPI then return false end
    local ax, ay = x + map:getAbsoluteX(), y + map:getAbsoluteY()
    local menu = getPlayerContextMenu(0)
    local open = menu ~= nil and menu:getIsVisible() and menu.requestX == ax and menu.requestY == ay
    if handled and not open then return false end
    if not open then menu = ISContextMenu.get(0, ax, ay) end
    if not menu then return false end
    Route.fillMenu(menu, player, map.mapAPI:uiToWorldX(x, y), map.mapAPI:uiToWorldY(x, y))
    return true
end

function Draw.hook()
    if not ISWorldMap or ISWorldMap.rvfRoute then return end
    ISWorldMap.rvfRoute = true
    local prerender, rightUp = ISWorldMap.prerender, ISWorldMap.onRightMouseUp
    function ISWorldMap:prerender()
        prerender(self)
        UI.guard("the route line on the world map", Draw.onWorldMap, self)
    end
    function ISWorldMap:onRightMouseUp(x, y)
        local handled = rightUp(self, x, y)
        return UI.guard("the route menu on the world map", Draw.mapMenu, self, x, y, handled) or handled
    end
end

Draw.hook()

return Draw
