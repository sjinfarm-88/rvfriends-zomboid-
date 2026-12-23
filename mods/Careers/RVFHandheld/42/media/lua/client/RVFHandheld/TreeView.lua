require "RVFHandheld/Draw"

local H = RVFHandheld
local State, Draw, Tree = H.State, H.Draw, H.Tree
local Look = H.Look
local C = Draw.color
if H.TreeView then return end

local View = {}
H.TreeView = View

local ART_H = 596
local HUB, HUB_X, HUB_Y, END_X, END_Y, BEND = 50, 78, 66, 335, 290, 14
local STEPS = 26
local FIRST_ROW, ROW = 0.15, 0.122
local ROW_OF = { a = 0, b = 2, k = 4, c = 5 }
local LAST_C = 0.87
local RADIUS = { a = 11, b = 11, k = 14, c = 11, m = 14, j = 12 }
local SIDE, JUNCTION_OUT, SIGN_AWAY = 14, 0.94, 19
local PICTURE_SIGNS_FROM = 1000

local function stopPlace(tier, number)
    if tier == "m" then return 1, 0 end
    if tier == "c" and number == 2 then return LAST_C, 0 end
    local row = math.floor(number / 2)
    return FIRST_ROW + (ROW_OF[tier] + row) * ROW, number == row * 2 and -SIDE or SIDE
end

local function buildRoad(road)
    local angle = (road.index - 0.5) / #H.ROADS * math.pi * 2 - math.pi / 2
    local cos, sin = math.cos(angle), math.sin(angle)
    local sx, sy, ex, ey = cos * HUB_X, sin * HUB_Y, cos * END_X, sin * END_Y
    local mx, my = (sx + ex) / 2 - sin * BEND, (sy + ey) / 2 + cos * BEND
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
        local number = seen[perk.tier] or 0
        seen[perk.tier] = number + 1
        local t, side = stopPlace(perk.tier, number)
        local x, y = at(t)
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

local function drawStop(panel, stop, x, y, scale, selected, matches)
    local perk = stop.perk
    local radius = RADIUS[perk.tier] * scale
    local reach = radius + 2
    local over = Draw.isOver(panel, x - reach, y - reach, reach * 2, reach * 2)
    if over then View.hover, View.hoverX, View.hoverY = perk, x, y - radius end
    if over or selected == perk then Draw.icon(panel, perk.keystone and "diamond" or "disc", x, y, (radius + 3 * scale) * 2, C.key) end
    Draw.stop(panel, perk, x, y, radius, matches and Draw.looks[matches[perk.id] and "found" or "later"] or Draw.lookOf(perk))
    Draw.Hits.add(panel, x - reach, y - reach, reach * 2, reach * 2, function() panel:pick(perk) end, perk)
end

local function drawName(panel, left, top, right)
    if not View.hover then return end
    local name = H.perkName(View.hover)
    local w, h = Look.textWidth(name) + 20, Look.fontHeight() + 8
    local x = H.clamp(View.hoverX - w / 2, left, right - w)
    local y = math.max(top, View.hoverY - h - 10)
    Draw.rect(panel, x, y, w, h, C.ink)
    Draw.frame(panel, x, y, w, h, C.key)
    Draw.text(panel, name, x + 10, y + 4, C.text)
end

local function drawRoad(panel, shape, cx, cy, scale)
    local used = Tree.pointsOn(State.ranks, shape.road.id)
    for i = 1, STEPS do
        local from, to = shape.points[i], shape.points[i + 1]
        local lit = i <= used
        local color = lit and C.bright or C.line
        Draw.line(panel, cx + from[1] * scale, cy + from[2] * scale, cx + to[1] * scale, cy + to[2] * scale, 3 * scale, color)
    end
end

local function signCount(road)
    return H.text("RoadPoints", tostring(Tree.pointsOn(State.ranks, road.id)), tostring(H.ROAD_RANKS))
end

local function signWidth(road, picture)
    return picture + 28 + math.max(Look.textWidth(H.text("road_" .. road.id)), Look.textWidth(signCount(road)))
end

local function widestSign(picture)
    local widest = 0
    for _, road in ipairs(H.ROADS) do widest = math.max(widest, signWidth(road, picture)) end
    return widest
end

local function drawSign(panel, shape, cx, cy, scale, picture)
    local road = shape.road
    local w, h = signWidth(road, picture), Look.fontHeight() * 2 + 10
    local x = cx + shape.ex * scale + (shape.right and SIGN_AWAY * scale or -SIGN_AWAY * scale - w)
    local y = cy + shape.ey * scale - h / 2
    local over = Draw.isOver(panel, x, y, w, h)
    Draw.box(panel, x, y, w, h)
    if over then Draw.frame(panel, x, y, w, h, C.key) end
    if picture > 0 then Draw.icon(panel, "road-" .. road.id, x + 8 + picture / 2, y + h / 2, picture, over and C.key or C.bright) end
    Draw.text(panel, H.text("road_" .. road.id), x + picture + 18, y + 4, C.text)
    Draw.text(panel, signCount(road), x + picture + 18, y + 5 + Look.fontHeight(), C.dim)
    Draw.Hits.add(panel, x, y, w, h, function() panel:showRoad(road) end)
end

local ARC = 60

local function drawHub(panel, cx, cy, scale)
    local _, into, need = H.levelFor(State.xp)
    Draw.disc(panel, cx, cy, HUB * scale, C.line)
    Draw.disc(panel, cx, cy, (HUB - 2) * scale, C.panel)
    local radius, step = (HUB - 6) * scale, math.pi * 2 / ARC
    for i = 0, ARC - 1 do
        local from, to = i * step - math.pi / 2, (i + 1) * step - math.pi / 2
        Draw.line(panel, cx + math.cos(from) * radius, cy + math.sin(from) * radius, cx + math.cos(to) * radius, cy + math.sin(to) * radius,
            3 * scale, (i + 0.5) / ARC <= into / need and C.bright or C.line)
    end
    local points, big = State.points(), UIFont.Large
    Draw.centered(panel, tostring(points), cx, cy - Look.fontHeight(big) + 2, points > 0 and C.key or C.text, big)
    Draw.centered(panel, H.text("ToSpend"), cx, cy + 2, C.dim)
end

local function drawJunctionLine(panel, stop, cx, cy, scale)
    for _, shape in ipairs({ stop.one, stop.two }) do
        Draw.line(panel, cx + shape.ex * scale, cy + shape.ey * scale, cx + stop.x * scale, cy + stop.y * scale, 2 * scale, C.key, 0.8)
    end
end

function View.render(panel, x, y, w, h, selected, matches)
    build()
    local lastHover = View.hover
    View.hover = nil
    local picture = w >= PICTURE_SIGNS_FROM and Look.fontHeight() * 1.5 or 0
    local scale = math.min((w / 2 - widestSign(picture)) / (END_X * math.cos(math.pi / #H.ROADS) + SIGN_AWAY), h / ART_H)
    local cx, cy = x + w / 2, y + h / 2
    for _, shape in ipairs(shapes) do drawRoad(panel, shape, cx, cy, scale) end
    for _, stop in ipairs(junctions) do
        if stop.perk == selected or stop.perk == lastHover or Tree.rank(State.ranks, stop.perk) > 0 then drawJunctionLine(panel, stop, cx, cy, scale) end
    end
    drawHub(panel, cx, cy, scale)
    for _, shape in ipairs(shapes) do
        for _, stop in ipairs(shape.stops) do drawStop(panel, stop, cx + stop.x * scale, cy + stop.y * scale, scale, selected, matches) end
        drawSign(panel, shape, cx, cy, scale, picture)
    end
    for _, stop in ipairs(junctions) do drawStop(panel, stop, cx + stop.x * scale, cy + stop.y * scale, scale, selected, matches) end
    drawName(panel, x, y, x + w)
end
