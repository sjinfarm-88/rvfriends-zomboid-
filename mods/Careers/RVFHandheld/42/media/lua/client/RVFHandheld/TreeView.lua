require "RVFHandheld/Draw"

local H = RVFHandheld
local State, Draw, Tree = H.State, H.Draw, H.Tree
local Theme = RVFUI.Theme
local C = Draw.color
if H.TreeView then return end

local View = {}
H.TreeView = View

local ART_W, ART_H = 850, 545
local HUB_X, HUB_Y, END_X, END_Y, BEND = 62, 46, 318, 246, 20
local STEPS = 26
local START = { a = 0.06, b = 0.33, k = 0.55, c = 0.70, m = 1 }
local GAP = { a = 0.062, b = 0.055, k = 0.05, c = 0.06, m = 0 }
local RADIUS = { a = 5, b = 5.5, k = 9, c = 6.5, m = 10, j = 8 }
local SIDE, JUNCTION_OUT = 12, 0.94

local function buildRoad(road)
    local angle = (road.index - 0.5) / #H.ROADS * math.pi * 2 - math.pi / 2
    local cos, sin = math.cos(angle), math.sin(angle)
    local sx, sy, ex, ey = cos * HUB_X, sin * HUB_Y, cos * END_X, sin * END_Y
    local bend = road.index / 2 == math.floor(road.index / 2) and BEND or -BEND
    local mx, my = (sx + ex) / 2 - sin * bend, (sy + ey) / 2 + cos * bend
    local function at(t)
        local u = 1 - t
        return u * u * sx + 2 * t * u * mx + t * t * ex, u * u * sy + 2 * t * u * my + t * t * ey
    end
    local shape = { road = road, points = {}, stops = {}, ex = ex, ey = ey, right = cos >= 0 }
    for i = 0, STEPS do
        local x, y = at(i / STEPS)
        shape.points[i + 1] = { x, y }
    end
    local seen = {}
    for _, perk in ipairs(road.perks) do
        local i = seen[perk.tier] or 0
        seen[perk.tier] = i + 1
        local x, y = at(math.min(1, START[perk.tier] + i * GAP[perk.tier]))
        local side = perk.tier == "m" and 0 or (i / 2 == math.floor(i / 2) and -SIDE or SIDE)
        shape.stops[#shape.stops + 1] = { perk = perk, x = x - sin * side, y = y + cos * side }
    end
    return shape
end

local function around(from, to)
    local away = math.abs(from - to)
    return math.min(away, #H.ROADS - away)
end

-- Between the twelve roads lie twelve gaps, one for each junction. Neighboring roads choose first, so theirs sits right between them
local function buildJunctions(roads)
    local byRoad, taken, stops = {}, {}, {}
    for _, shape in ipairs(roads) do byRoad[shape.road.id] = shape end
    for _, perk in ipairs(H.PERKS) do
        if perk.pair then stops[#stops + 1] = { perk = perk, one = byRoad[perk.pair[1]], two = byRoad[perk.pair[2]] } end
    end
    for _, stop in ipairs(stops) do stop.apart = around(stop.one.road.index, stop.two.road.index) end
    table.sort(stops, function(a, b)
        if a.apart ~= b.apart then return a.apart < b.apart end
        return a.perk.index < b.perk.index
    end)
    for _, stop in ipairs(stops) do
        local best, bestAway
        for gap = 1, #roads do
            local away = around(stop.one.road.index, gap + 0.5) + around(stop.two.road.index, gap + 0.5)
            if not taken[gap] and (not best or away < bestAway) then best, bestAway = gap, away end
        end
        taken[best] = true
        local angle = best / #roads * math.pi * 2 - math.pi / 2
        stop.x, stop.y = math.cos(angle) * END_X * JUNCTION_OUT, math.sin(angle) * END_Y * JUNCTION_OUT
    end
    return stops
end

local shapes, junctions

local function build()
    if shapes then return end
    shapes = {}
    for i, road in ipairs(H.ROADS) do shapes[i] = buildRoad(road) end
    junctions = buildJunctions(shapes)
end

local function stateColor(perk, matches)
    if matches then return matches[perk.id] and C.key or C.line end
    if Tree.rank(State.ranks, perk) > 0 then return C.bright end
    if Tree.lock(State.ranks, perk) == nil then return C.text end
    return perk.stage == 1 and C.dim or C.faint
end

local function drawStop(panel, stop, x, y, scale, selected, matches)
    local perk = stop.perk
    local radius = RADIUS[perk.tier] * scale
    local color, owned = stateColor(perk, matches), Tree.rank(State.ranks, perk)
    local draw = perk.keystone and Draw.diamond or Draw.disc
    if selected == perk then draw(panel, x, y, radius + 4 * scale, C.key) end
    draw(panel, x, y, radius, color)
    if owned < perk.max then draw(panel, x, y, radius * (owned > 0 and 0.45 or 0.7), C.glass) end
    local reach = radius + 4
    if Draw.isOver(panel, x - reach, y - reach, reach * 2, reach * 2) then View.hover = perk end
    Draw.Hits.add(panel, x - reach, y - reach, reach * 2, reach * 2, function() panel:pick(perk) end)
end

local function drawRoad(panel, shape, cx, cy, scale)
    local used = Tree.pointsOn(State.ranks, shape.road.id)
    for i = 1, STEPS do
        local from, to = shape.points[i], shape.points[i + 1]
        local lit = i <= used
        local color = lit and C.bright or C.line
        panel:drawLine(nil, cx + from[1] * scale, cy + from[2] * scale, cx + to[1] * scale, cy + to[2] * scale, (lit and 5 or 4) * scale, 1,
            color.r, color.g, color.b)
    end
end

local function drawSign(panel, shape, cx, cy, scale)
    local road = shape.road
    local name = H.text("road_" .. road.id)
    local count = H.text("RoadPoints", tostring(Tree.pointsOn(State.ranks, road.id)), tostring(H.ROAD_RANKS))
    local w = math.max(Theme.textWidth(name), Theme.textWidth(count)) + 20
    local h = Theme.fontHeight() * 2 + 10
    local x = cx + shape.ex * scale + (shape.right and 18 * scale or -18 * scale - w)
    local y = cy + shape.ey * scale - h / 2
    Draw.box(panel, x, y, w, h)
    if Draw.isOver(panel, x, y, w, h) then Draw.frame(panel, x, y, w, h, C.key) end
    Draw.centered(panel, name, x + w / 2, y + 4, C.text)
    Draw.centered(panel, count, x + w / 2, y + 5 + Theme.fontHeight(), C.dim)
    Draw.Hits.add(panel, x, y, w, h, function() panel:showRoad(road) end)
end

local function drawJunctionLine(panel, stop, cx, cy, scale)
    for _, shape in ipairs({ stop.one, stop.two }) do
        panel:drawLine(nil, cx + shape.ex * scale, cy + shape.ey * scale, cx + stop.x * scale, cy + stop.y * scale, 2 * scale, 0.8, C.key.r, C.key.g,
            C.key.b)
    end
end

function View.render(panel, x, y, w, h, selected, matches)
    build()
    local lastHover = View.hover
    View.hover = nil
    local scale = math.min(w / ART_W, h / ART_H)
    local cx, cy = x + w / 2, y + h / 2
    for _, shape in ipairs(shapes) do drawRoad(panel, shape, cx, cy, scale) end
    for _, stop in ipairs(junctions) do
        if stop.perk == selected or stop.perk == lastHover or Tree.rank(State.ranks, stop.perk) > 0 then drawJunctionLine(panel, stop, cx, cy, scale) end
    end
    Draw.disc(panel, cx, cy, 40 * scale, C.line)
    Draw.disc(panel, cx, cy, 37 * scale, C.panel)
    local points, big = State.points(), UIFont.Large
    Draw.centered(panel, tostring(points), cx, cy - Theme.fontHeight(big) + 2, points > 0 and C.key or C.text, big)
    Draw.centered(panel, H.text("ToSpend"), cx, cy + 2, C.dim)
    for _, shape in ipairs(shapes) do
        for _, stop in ipairs(shape.stops) do drawStop(panel, stop, cx + stop.x * scale, cy + stop.y * scale, scale, selected, matches) end
        drawSign(panel, shape, cx, cy, scale)
    end
    for _, stop in ipairs(junctions) do drawStop(panel, stop, cx + stop.x * scale, cy + stop.y * scale, scale, selected, matches) end
end
