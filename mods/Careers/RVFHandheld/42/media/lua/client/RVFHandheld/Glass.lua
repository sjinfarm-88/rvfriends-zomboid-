require "RVFHandheld/Draw"
require "RVFHandheld/Rack"
require "RVFHandheld/Letters"

local H = RVFHandheld
local Draw, Rack, Letters = H.Draw, H.Rack, H.Letters
if H.Glass then return end

local Glass = {}
H.Glass = Glass

local function color(hex)
    local part = function(from) return tonumber(hex:sub(from, from + 1), 16) / 255 end
    return { r = part(1), g = part(3), b = part(5) }
end

Glass.color = { back = color("14150f"), panel = color("23261a"), line = color("4d5236"), ink = color("f3ecd2"), sub = color("bdb893"), dark = color("8a8768"), high = color("f0c04a"),
    good = color("93c46c"), bad = color("e5633d"), cool = color("7fb7b0"), paper = color("e9dfc0"), print = color("201a10"), pen = color("28324f"), shade = color("000000") }
local C = Glass.color

local WIDE = 1225
local TITLE_H, FOOT_H, EDGE = 42, 48, 8
local ROW_W, SIDE_W, GAP = 252, 232, 24
local ACTION_H, ACTION_GAP, MOST_ACTIONS = 58, 8, 4
local GRID = 22
local ARC_STEP = 6
local SMALLEST, SQUEEZE = 0.70, 0.05

Glass.EDGE, Glass.TITLE_H, Glass.FOOT_H = EDGE, TITLE_H, FOOT_H
Glass.LIST_W, Glass.HIGH = EDGE + ROW_W + GAP, 719
Glass.WIDE = WIDE

function Glass.on(panel, name)
    local x, y, w, h = Rack.glass(panel, name)
    local _, _, wide = Rack.glass(panel, "main")
    local unit = wide / WIDE
    panel.glass = { x = x, y = y, unit = unit, name = name }
    return w / unit, h / unit
end

local function spot(panel, x, y)
    local at = panel.glass
    return at.x + x * at.unit, at.y + y * at.unit
end

function Glass.real(panel, x, y, w, h)
    local left, top = spot(panel, x, y)
    local right, bottom = spot(panel, x + w, y + h)
    left, top = math.floor(left + 0.5), math.floor(top + 0.5)
    return left, top, math.floor(right + 0.5) - left, math.floor(bottom + 0.5) - top
end

function Glass.rect(panel, x, y, w, h, fill, alpha)
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    Draw.rect(panel, left, top, wide, high, fill, alpha)
end

local PAPER, PAPER_SCALE, HOLE_STEP = "media/ui/RVFHandheld/paper.png", 1.4, 34
local pictures = {}

function Glass.picture(panel, path, x, y, w, h)
    pictures[path] = pictures[path] or getTexture(path)
    if not pictures[path] then return end
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    panel:drawTextureScaled(pictures[path], left, top, wide, high, 1, 1, 1, 1)
end

function Glass.paper(panel, x, y, w, h, isPrintout)
    pictures[PAPER] = pictures[PAPER] or getTexture(PAPER)
    if pictures[PAPER] then
        local left, top, wide, high = Glass.real(panel, x, y, w, h)
        panel:drawSubTexture(pictures[PAPER], 0, 0, w * PAPER_SCALE, h * PAPER_SCALE, left, top, wide, high, 1, 1, 1, 1)
    else
        Glass.rect(panel, x, y, w, h, C.paper)
    end
    if not isPrintout then return end
    for _, side in ipairs({ x + 13, x + w - 13 }) do
        for at = y + HOLE_STEP / 2, y + h - 8, HOLE_STEP do Glass.disc(panel, side, at, 6, C.back) end
    end
    for _, side in ipairs({ x + 27, x + w - 28 }) do
        for at = y + 3, y + h - 6, 12 do Glass.rect(panel, side, at, 1, 6, C.print, 0.35) end
    end
end

function Glass.frame(panel, x, y, w, h, thick, edge, alpha)
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    local t = math.max(1, math.floor(thick * panel.glass.unit + 0.5))
    Draw.rect(panel, left, top, wide, t, edge, alpha)
    Draw.rect(panel, left, top + high - t, wide, t, edge, alpha)
    Draw.rect(panel, left, top + t, t, high - t * 2, edge, alpha)
    Draw.rect(panel, left + wide - t, top + t, t, high - t * 2, edge, alpha)
end

function Glass.width(panel, face, size, text)
    return Letters.width(face, size * panel.glass.unit, text) / panel.glass.unit
end

function Glass.lineHeight(panel, face, size)
    return Letters.height(face, size * panel.glass.unit) / panel.glass.unit
end

function Glass.text(panel, face, size, text, x, y, ink, align, room)
    local unit = panel.glass.unit
    if room then
        local full = size
        while size > full * SMALLEST and Letters.width(face, size * unit, text) > room * unit do size = size - full * SQUEEZE end
        y = y + (full - size) * 0.7
        text = Letters.fit(face, size * unit, text, room * unit)
    end
    local left, top = spot(panel, x, y)
    if align then
        local width = Letters.width(face, size * unit, text)
        left = left - (align == "right" and width or width / 2)
    end
    return Letters.draw(panel, face, size * unit, text, left, top, ink or C.ink) / unit
end

function Glass.lines(panel, face, size, text, width)
    return Letters.lines(face, size * panel.glass.unit, text, width * panel.glass.unit)
end

function Glass.paragraph(panel, face, size, text, x, y, width, ink, most)
    local unit, step = panel.glass.unit, Glass.lineHeight(panel, face, size)
    for i, line in ipairs(Letters.lines(face, size * unit, text, width * unit)) do
        if most and i > most then break end
        Glass.text(panel, face, size, line, x, y, ink)
        y = y + step
    end
    return y
end

local NARROWEST, NARROWER = 0.5, 0.04

local function evenLines(panel, face, size, text, width)
    local best = Glass.lines(panel, face, size, text, width)
    for share = 1 - NARROWER, NARROWEST, -NARROWER do
        local lines = Glass.lines(panel, face, size, text, width * share)
        if #lines > #best then break end
        best = lines
    end
    return best
end

function Glass.centered(panel, face, size, text, x, y, width, ink)
    local step = Glass.lineHeight(panel, face, size)
    for _, line in ipairs(evenLines(panel, face, size, text, width)) do
        Glass.text(panel, face, size, line, x, y, ink, "middle")
        y = y + step
    end
end

function Glass.icon(panel, name, x, y, size, ink)
    local cx, cy = spot(panel, x, y)
    Draw.icon(panel, name, math.floor(cx + 0.5), math.floor(cy + 0.5), math.floor(size * panel.glass.unit + 0.5), ink or C.ink)
end

function Glass.line(panel, x1, y1, x2, y2, thick, ink, alpha)
    local ax, ay = spot(panel, x1, y1)
    local bx, by = spot(panel, x2, y2)
    Draw.line(panel, ax, ay, bx, by, math.max(1, thick * panel.glass.unit), ink, alpha)
end

function Glass.arc(panel, x, y, radius, from, to, thick, ink, alpha)
    local steps = math.max(1, math.ceil(math.abs(to - from) / ARC_STEP))
    local px, py
    for i = 0, steps do
        local angle = math.rad(from + (to - from) * i / steps)
        local nx, ny = x + math.sin(angle) * radius, y - math.cos(angle) * radius
        if px then Glass.line(panel, px, py, nx, ny, thick, ink, alpha) end
        px, py = nx, ny
    end
end

function Glass.disc(panel, x, y, radius, fill, alpha)
    local cx, cy = spot(panel, x, y)
    Draw.disc(panel, cx, cy, radius * panel.glass.unit, fill, alpha)
end

function Glass.blocks(panel, x, y, w, h, count, share, fill)
    local step = w / count
    for i = 0, count - 1 do Glass.rect(panel, x + i * step, y, step - 2.5, h, i < math.floor(share * count + 0.5) and fill or C.line, i < share * count and 1 or 0.45) end
end

function Glass.bar(panel, x, y, w, h, share, fill)
    Glass.rect(panel, x, y, w, h, C.line, 0.5)
    Glass.rect(panel, x, y, w * H.clamp(share, 0, 1), h, fill)
end

function Glass.isOver(panel, x, y, w, h)
    return Draw.isOver(panel, Glass.real(panel, x, y, w, h))
end

function Glass.hit(panel, x, y, w, h, action)
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    Draw.Hits.add(panel, left, top, wide, high, action)
end

function Glass.clip(panel, x, y, w, h)
    panel:setStencilRect(Glass.real(panel, x, y, w, h))
end

function Glass.unclip(panel)
    panel:clearStencilRect()
end

function Glass.drawBack(panel, w, h)
    Glass.rect(panel, 0, 0, w, h, C.back)
    for x = GRID, w, GRID do Glass.rect(panel, x, 0, 1, h, C.line, 0.16) end
    for y = GRID, h, GRID do Glass.rect(panel, 0, y, w, 1, C.line, 0.16) end
end

function Glass.drawTitle(panel, page, title, note, w)
    Glass.rect(panel, 0, 0, w, TITLE_H, C.high)
    Glass.icon(panel, page.icon, 36, TITLE_H / 2, 30, C.back)
    local width = Glass.text(panel, "head", 29, title, 62, 0, C.back)
    if note then Glass.text(panel, "body", 23, note, w - 16, 7, C.back, "right", w - width - 100) end
end

local SOFT_FROM, SOFT_STEP = 1.2 / 18.4, 16 / 7 / 18.4

function Glass.softX(i, w)
    return (SOFT_FROM + (i - 1) * SOFT_STEP) * w
end

local LAMP = 12

function Glass.drawSoft(panel, labels, isOn, isLater, isSwitch, w, h)
    local top, room = h - 45, SOFT_STEP * w - 10
    for i, label in ipairs(labels) do
        local x, lit, switch = Glass.softX(i, w), isOn(i), isSwitch(i)
        local ink = lit and not switch and C.high or isLater(i) and C.dark or C.ink
        local width = Glass.text(panel, "head", 21, label, switch and x + LAMP * 0.75 or x, top + 1, ink, "middle", room - (switch and LAMP * 2 or 0))
        if switch then
            Glass.rect(panel, x - width / 2 - LAMP * 0.75, top + 12, LAMP, LAMP, C.line)
            Glass.rect(panel, x - width / 2 - LAMP * 0.75 + 2, top + 14, LAMP - 4, LAMP - 4, lit and C.good or C.back)
        elseif lit then
            Glass.rect(panel, x - width / 2, top, width, 3, C.high)
        end
        Glass.icon(panel, "key-below", x, top + 38, 30, ink)
    end
end

local function drawIconBox(panel, name, x, y, size, ink)
    Glass.rect(panel, x, y, size, size, C.line, 0.4)
    Glass.icon(panel, name, x + size / 2, y + size / 2, size * 0.68, ink)
end

local function drawItemBox(panel, item, x, y, size)
    Glass.rect(panel, x, y, size, size, C.line, 0.4)
    local left, top, wide, high = Glass.real(panel, x + 6, y + 6, size - 12, size - 12)
    panel:drawItemIcon(item, left, top, 1, wide, high)
end

local function drawRowText(panel, row, left, y, high, wide)
    local unit = panel.glass.unit
    if row.longName then
        local names = Letters.lines("head", 21 * unit, row.longName, wide * unit)
        if #names > 2 then names[2] = names[2] .. " " .. table.concat(names, " ", 3) end
        local shown = math.min(2, #names)
        local text = y + (high - 25 * shown - 24) / 2 - 4
        for line = 1, shown do Glass.text(panel, "head", 21, names[line], left, text + 25 * (line - 1), C.ink, nil, wide) end
        Glass.text(panel, "head", 20, row.state, left, text + 25 * shown + 1, row.stateInk, nil, wide)
        return
    end
    local notes = row.note and not row.state and Letters.lines("body", 20 * unit, row.note, wide * unit) or { row.note }
    local text = y + (high - (row.state and 78 or 34 + 21 * math.min(2, #notes))) / 2
    Glass.text(panel, "head", 25, row.name, left, text - 5, C.ink, nil, wide)
    if #notes > 2 then notes[2] = Letters.fit("body", 20 * unit, notes[2] .. " " .. notes[3], wide * unit) end
    for line = 1, math.min(2, #notes) do Glass.text(panel, "body", 20, notes[line], left, text + 7 + 21 * line, C.sub, nil, wide) end
    if row.state then Glass.text(panel, "head", 20, row.state, left, text + 49, row.stateInk or C.high, nil, wide) end
end

local ROW_MOST, ROW_LEAST = 150, 100

function Glass.rowsThatFit(h)
    return math.floor((h - TITLE_H - 10 - FOOT_H) / ROW_LEAST)
end

function Glass.drawRows(panel, rows, h)
    local top, room = TITLE_H + 10, h - TITLE_H - 10 - FOOT_H
    local fits = math.floor(room / ROW_LEAST)
    local first = H.clamp(panel.rowFrom or 1, 1, math.max(1, #rows - fits + 1))
    panel.rowFrom = first
    local count = math.min(fits, #rows)
    local step = math.min(ROW_MOST, room / math.max(1, count))
    for i = 1, count do
        local row, y = rows[first + i - 1], top + (i - 1) * step
        local high = step - 8
        local size = math.min(high - 6, 66)
        local over = row.action and Glass.isOver(panel, EDGE, y, ROW_W, high)
        Glass.rect(panel, EDGE, y, ROW_W, high, C.panel, over and 1 or 0.75)
        if row.isOn or over then Glass.frame(panel, EDGE, y, ROW_W, high, 2, C.high, row.isOn and 1 or 0.6) end
        Glass.rect(panel, EDGE, y, 7, high, row.isOn and C.high or C.line)
        local boxAt = y + (high - size) / 2
        if row.item then drawItemBox(panel, row.item, EDGE + 11, boxAt, size) else drawIconBox(panel, row.icon, EDGE + 11, boxAt, size, row.iconInk) end
        drawRowText(panel, row, EDGE + 22 + size, y, high, ROW_W - size - 28)
        if row.action then Glass.hit(panel, EDGE, y, ROW_W, high, row.action) end
    end
    if #rows > fits then
        local track = count * step - 8
        Glass.rect(panel, EDGE + ROW_W + 6, top, 4, track, C.line, 0.6)
        Glass.rect(panel, EDGE + ROW_W + 6, top + track * (first - 1) / #rows, 4, track * fits / #rows, C.high)
    end
end

function Glass.side(w, h, actionCount)
    return w - SIDE_W - EDGE, TITLE_H + 10, SIDE_W, h - FOOT_H - actionCount * (ACTION_H + ACTION_GAP) - TITLE_H - 20
end

function Glass.drawSide(panel, title, items, w, h, actionCount)
    local x, top, _, room = Glass.side(w, h, actionCount)
    local bottom = top + room
    if title then Glass.text(panel, "head", 23, title, x, top - 3, C.high, nil, SIDE_W) end
    top = top + 32
    local step = math.min(74, (bottom - top) / math.max(1, #items))
    for i, item in ipairs(items) do
        local y, size = top + (i - 1) * step, math.min(step - 8, 58)
        if size < 24 then break end
        drawIconBox(panel, item.icon, x, y, size, item.ink)
        local wide, middle = SIDE_W - size - 10, y + size / 2
        Glass.text(panel, "head", 21, item.name, x + size + 10, middle - (item.note and 28 or 15), C.ink, nil, wide)
        if item.note then Glass.text(panel, "body", 20, item.note, x + size + 10, middle, C.sub, nil, wide) end
    end
end

function Glass.drawActions(panel, actions, w, h)
    local x, count = w - SIDE_W - EDGE, math.min(MOST_ACTIONS, #actions)
    local top = h - FOOT_H - count * (ACTION_H + ACTION_GAP) + ACTION_GAP
    for i = 1, count do
        local action, y = actions[i], top + (i - 1) * (ACTION_H + ACTION_GAP)
        local isMain, over = i == 1 and action.run, action.run and Glass.isOver(panel, x, y, SIDE_W, ACTION_H)
        Glass.rect(panel, x, y, SIDE_W, ACTION_H, isMain and C.high or C.panel, action.run and 1 or 0.5)
        if over then Glass.rect(panel, x, y, SIDE_W, ACTION_H, C.ink, 0.15) end
        if not isMain then Glass.frame(panel, x, y, SIDE_W, ACTION_H, 2, over and C.high or C.line) end
        Glass.text(panel, "head", 25, action.text, x + SIDE_W / 2, y + 10, isMain and C.back or action.run and C.ink or C.line, "middle", SIDE_W - 16)
        if action.run then Glass.hit(panel, x, y, SIDE_W, ACTION_H, action.run) end
    end
    return count
end

function Glass.middle(w, h)
    return EDGE + ROW_W + GAP, TITLE_H + 10, w - ROW_W - SIDE_W - EDGE * 2 - GAP * 2, h - TITLE_H - 10 - FOOT_H
end

function Glass.button(panel, x, y, w, h, text, isOn, action)
    local over = action and Glass.isOver(panel, x, y, w, h)
    Glass.rect(panel, x, y, w, h, isOn and (action and C.high or C.line) or C.panel)
    if not isOn then Glass.frame(panel, x, y, w, h, 2, over and C.high or C.line) end
    Glass.text(panel, "head", 22, text, x + w / 2, y + h / 2 - 16, not action and C.dark or isOn and C.back or C.ink, "middle", w - 12)
    if action then Glass.hit(panel, x, y, w, h, action) end
end
