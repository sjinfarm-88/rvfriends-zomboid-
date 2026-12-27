require "RVFHandheld/Glass"

local H = RVFHandheld
local State, Glass, Tree = H.State, H.Glass, H.Tree
local C = Glass.color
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
local SIDE, JUNCTION_OUT, SIGN_AWAY = 14, 0.94, 34
local RING, PICTURE = 0.82, 1.28
local NO_ROAD = 0.45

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

View.looks = {
    owned = { ring = C.high, fill = C.high, ink = C.back }, started = { ring = C.high, fill = C.line, ink = C.ink }, open = { ring = C.ink, fill = C.panel, ink = C.ink },
    locked = { ring = C.dark, fill = C.back, ink = C.sub }, later = { ring = C.line, fill = C.back, ink = C.dark }, found = { ring = C.cool, fill = C.cool, ink = C.back },
}

function View.lookOf(perk)
    local rank = Tree.rank(State.ranks, perk)
    if rank > 0 then return rank < perk.max and View.looks.started or View.looks.owned end
    if not Tree.works(perk) then return View.looks.later end
    return Tree.lock(State.ranks, perk) and View.looks.locked or View.looks.open
end

function View.drawStop(panel, perk, x, y, radius, look)
    local shape = perk.keystone and "diamond" or "disc"
    Glass.icon(panel, shape, x, y, radius * 2, look.ring)
    Glass.icon(panel, shape, x, y, radius * 2 * RING, look.fill)
    Glass.icon(panel, perk.id, x, y, radius * (perk.keystone and 1 or PICTURE), look.ink)
end

local function drawStop(panel, stop, x, y, scale, options)
    local perk = stop.perk
    local radius = RADIUS[perk.tier] * scale
    local reach = radius + 2
    local over = Glass.isOver(panel, x - reach, y - reach, reach * 2, reach * 2)
    if over then View.hover, View.hoverX, View.hoverY = perk, x, y end
    if over or options.selected == perk then Glass.icon(panel, perk.keystone and "diamond" or "disc", x, y, (radius + 3 * scale) * 2, C.bad) end
    local look = View.lookOf(perk)
    View.drawStop(panel, perk, x, y, radius, look)
    Glass.hit(panel, x - reach, y - reach, reach * 2, reach * 2, function() options.pick(perk) end)
end

local LOUPE = 25

local function drawLoupe(panel, left, top, right)
    local perk = View.hover
    if not perk then return end
    Glass.icon(panel, perk.keystone and "diamond" or "disc", View.hoverX, View.hoverY, (LOUPE + 4) * 2, C.high)
    View.drawStop(panel, perk, View.hoverX, View.hoverY, LOUPE, View.lookOf(perk))
    local name = H.perkName(perk)
    local w = Glass.width(panel, "body", 23, name) + 20
    local x, y = H.clamp(View.hoverX - w / 2, left, right - w), View.hoverY - LOUPE - 48
    if y < top then y = View.hoverY + LOUPE + 14 end
    Glass.rect(panel, x, y, w, 34, C.back)
    Glass.frame(panel, x, y, w, 34, 2, C.high)
    Glass.text(panel, "body", 23, name, x + 10, y + 3, C.ink)
end

local function drawRoad(panel, shape, cx, cy, scale, alpha)
    local used = Tree.pointsOn(State.ranks, shape.road.id)
    for i = 1, STEPS do
        local from, to = shape.points[i], shape.points[i + 1]
        Glass.line(panel, cx + from[1] * scale, cy + from[2] * scale, cx + to[1] * scale, cy + to[2] * scale, 3 * scale, i <= used and C.high or C.line, alpha)
    end
end

local function drawSign(panel, shape, cx, cy, scale, options)
    local x, y, size = cx + shape.ex * scale + (shape.right and SIGN_AWAY or -SIGN_AWAY) * scale, cy + shape.ey * scale, 34 * scale
    local isOn = options.road == shape.road
    local over = Glass.isOver(panel, x - size / 2, y - size / 2, size, size)
    Glass.icon(panel, "road-" .. shape.road.id, x, y, size, (isOn or over) and C.high or C.sub)
    Glass.hit(panel, x - size / 2, y - size / 2, size, size, function() options.pickRoad(shape.road) end)
end

local function drawHub(panel, cx, cy, scale)
    local _, into, need = H.levelFor(State.xp)
    Glass.disc(panel, cx, cy, HUB * scale, C.line)
    Glass.disc(panel, cx, cy, (HUB - 2) * scale, C.back)
    Glass.arc(panel, cx, cy, (HUB - 6) * scale, 0, 360 * math.min(1, into / need), 4 * scale, C.high)
    local points = State.points()
    Glass.text(panel, "head", 36 * scale, tostring(points), cx, cy - 32 * scale, points > 0 and C.high or C.ink, "middle")
    Glass.text(panel, "body", 16 * scale, H.text("ToSpend"):upper(), cx, cy + 9 * scale, C.sub, "middle", HUB * 1.5 * scale)
end

local function drawJunctionLine(panel, stop, cx, cy, scale)
    for _, shape in ipairs({ stop.one, stop.two }) do
        Glass.line(panel, cx + shape.ex * scale, cy + shape.ey * scale, cx + stop.x * scale, cy + stop.y * scale, 2 * scale, C.high, 0.8)
    end
end

function View.render(panel, x, y, w, h, options)
    build()
    local lastHover = View.hover
    View.hover = nil
    local scale = math.min(w / 2 / (END_X * math.cos(math.pi / #H.ROADS) + SIGN_AWAY + 18), h / ART_H)
    local cx, cy = x + w / 2, y + h / 2
    for _, shape in ipairs(shapes) do drawRoad(panel, shape, cx, cy, scale, options.road and options.road ~= shape.road and NO_ROAD or 1) end
    for _, stop in ipairs(junctions) do
        if stop.perk == options.selected or stop.perk == lastHover or Tree.rank(State.ranks, stop.perk) > 0 then drawJunctionLine(panel, stop, cx, cy, scale) end
    end
    drawHub(panel, cx, cy, scale)
    for _, shape in ipairs(shapes) do
        for _, stop in ipairs(shape.stops) do drawStop(panel, stop, cx + stop.x * scale, cy + stop.y * scale, scale, options) end
        drawSign(panel, shape, cx, cy, scale, options)
    end
    for _, stop in ipairs(junctions) do drawStop(panel, stop, cx + stop.x * scale, cy + stop.y * scale, scale, options) end
    drawLoupe(panel, x, y, x + w)
end
