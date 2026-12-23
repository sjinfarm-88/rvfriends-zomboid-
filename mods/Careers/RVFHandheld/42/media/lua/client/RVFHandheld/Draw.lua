require "ISUI/ISPanel"
require "RVFHandheld/State"
require "RVFHandheld/IconList"

local H = RVFHandheld
local Look, State = H.Look, H.State
if H.Draw then return end

local Draw = {}
H.Draw = Draw

Draw.color = {
    shell = { r = 0.21, g = 0.22, b = 0.215 }, edge = { r = 0.34, g = 0.36, b = 0.35 }, glass = { r = 0.025, g = 0.070, b = 0.055 },
    panel = { r = 0.045, g = 0.125, b = 0.095 }, lit = { r = 0.09, g = 0.25, b = 0.19 },
    half = { r = 0.19, g = 0.55, b = 0.40 }, soft = { r = 0.40, g = 0.63, b = 0.53 }, shade = { r = 0.22, g = 0.38, b = 0.31 },
    line = { r = 0.13, g = 0.33, b = 0.25 }, text = { r = 0.72, g = 1.00, b = 0.87 },
    dim = { r = 0.49, g = 0.76, b = 0.65 }, faint = { r = 0.33, g = 0.54, b = 0.45 }, bright = { r = 0.40, g = 1.00, b = 0.72 },
    key = { r = 0.93, g = 0.47, b = 0.08 }, ink = { r = 0.03, g = 0.06, b = 0.05 }, warn = { r = 1.00, g = 0.55, b = 0.40 },
}
local C = Draw.color
local WHITE = { r = 1, g = 1, b = 1 }

function Draw.rect(ui, x, y, w, h, color, alpha)
    ui:drawRect(x, y, w, h, alpha or 1, color.r, color.g, color.b)
end

function Draw.frame(ui, x, y, w, h, color, alpha)
    ui:drawRectBorder(x, y, w, h, alpha or 1, color.r, color.g, color.b)
end

function Draw.box(ui, x, y, w, h)
    Draw.rect(ui, x, y, w, h, C.panel)
    Draw.frame(ui, x, y, w, h, C.line)
end

local disc

function Draw.disc(ui, x, y, radius, color, alpha)
    disc = disc or getTexture("media/ui/RVFHandheld/disc.png")
    if disc then
        ui:drawTextureScaled(disc, x - radius, y - radius, radius * 2, radius * 2, alpha or 1, color.r, color.g, color.b)
    else
        Draw.rect(ui, x - radius, y - radius, radius * 2, radius * 2, color, alpha)
    end
end

local SMALL_CELL, BIG_CELL = 32, 64
local place, sheets = {}, {}
for i, name in ipairs(H.ICONS) do place[name] = i - 1 end

-- The picture stands around x, y
function Draw.icon(ui, name, x, y, size, color)
    local cell = size <= SMALL_CELL and SMALL_CELL or BIG_CELL
    sheets[cell] = sheets[cell] or getTexture("media/ui/RVFHandheld/icons" .. cell .. ".png")
    if not sheets[cell] then return end
    local row = math.floor(place[name] / H.ICON_COLUMNS)
    local column = place[name] - row * H.ICON_COLUMNS
    ui:drawSubTexture(sheets[cell], column * cell, row * cell, cell, cell, x - size / 2, y - size / 2, size, size, 1, color.r, color.g, color.b)
end

Draw.looks = {
    owned = { ring = C.bright, fill = C.bright, ink = C.ink, name = C.bright, text = C.text },
    started = { ring = C.bright, fill = C.half, ink = C.ink, name = C.bright, text = C.text },
    open = { ring = C.text, fill = C.lit, ink = C.text, name = C.text, text = C.text },
    locked = { ring = C.shade, fill = C.panel, ink = C.dim, name = C.dim, text = C.dim, badge = "state-lock" },
    later = { ring = C.glass, fill = C.glass, ink = C.shade, name = C.soft, text = C.soft, badge = "state-later" },
    found = { ring = C.key, fill = C.lit, ink = C.key },
}

function Draw.lookOf(perk)
    local rank = H.Tree.rank(State.ranks, perk)
    if rank > 0 then return rank < perk.max and Draw.looks.started or Draw.looks.owned end
    if not H.Tree.works(perk) then return Draw.looks.later end
    return H.Tree.lock(State.ranks, perk) and Draw.looks.locked or Draw.looks.open
end

local RING, PICTURE = 0.84, 1.28

function Draw.stop(ui, perk, x, y, radius, look)
    local shape = perk.keystone and "diamond" or "disc"
    Draw.icon(ui, shape, x, y, radius * 2, look.ring)
    Draw.icon(ui, shape, x, y, radius * 2 * RING, look.fill)
    Draw.icon(ui, perk.id, x, y, radius * (perk.keystone and 1 or PICTURE), look.ink)
end

-- The game moves each corner of a line by its thickness, so a line comes out twice as wide as asked
function Draw.line(ui, x1, y1, x2, y2, width, color, alpha)
    ui:drawLine(nil, x1, y1, x2, y2, width / 2, alpha or 1, color.r, color.g, color.b)
end

function Draw.text(ui, text, x, y, color, font)
    color = color or C.text
    ui:drawText(tostring(text), x, y, color.r, color.g, color.b, 1, font or ui.textFont or Look.font())
end

function Draw.right(ui, text, x, y, color, font)
    color = color or C.text
    ui:drawTextRight(tostring(text), x, y, color.r, color.g, color.b, 1, font or ui.textFont or Look.font())
end

function Draw.centered(ui, text, x, y, color, font)
    Draw.text(ui, text, x - Look.textWidth(text, font) / 2, y, color, font)
end

function Draw.paragraph(ui, text, x, y, width, color, font)
    local step = Look.fontHeight(font) + 1
    for _, line in ipairs(Look.wrap(text, width, font)) do
        Draw.text(ui, line, x, y, color, font)
        y = y + step
    end
    return y
end

function Draw.bar(ui, x, y, w, h, fill, color)
    Draw.rect(ui, x, y, w, h, C.ink)
    Draw.rect(ui, x + 1, y + 1, math.floor((w - 2) * H.clamp(fill, 0, 1)), h - 2, color or C.bright)
    Draw.frame(ui, x, y, w, h, C.line)
end

function Draw.pips(ui, x, y, size, owned, most)
    for i = 1, most do
        local left = x + (i - 1) * (size + 3)
        if i <= owned then Draw.rect(ui, left, y, size, size, C.bright) end
        Draw.frame(ui, left, y, size, size, i <= owned and C.bright or C.faint)
    end
    return most * (size + 3)
end

Draw.Hits = {}

function Draw.Hits.clear(panel)
    panel.hits = {}
end

function Draw.Hits.add(panel, x, y, w, h, action, perk)
    panel.hits[#panel.hits + 1] = { x = x, y = y, w = w, h = h, action = action, perk = perk and perk.id }
end

function Draw.Hits.at(panel, x, y)
    for i = #panel.hits, 1, -1 do
        local hit = panel.hits[i]
        if x >= hit.x and x < hit.x + hit.w and y >= hit.y and y < hit.y + hit.h then return hit end
    end
    return nil
end

-- A mouse that has not moved since the page changed points at nothing
function Draw.isOver(panel, x, y, w, h)
    local mx, my = panel:getMouseX(), panel:getMouseY()
    if panel.restedAt == mx .. "," .. my then return false end
    panel.restedAt = nil
    return panel:isMouseOver() and mx >= x and mx < x + w and my >= y and my < y + h
end

function Draw.buttonSize(text)
    return Look.textWidth(text) + 24, Look.fontHeight() + 12
end

-- style: "key" is the orange main button, "on" a pressed page button; without an action the button is greyed out
function Draw.button(panel, text, x, y, action, style, width)
    local w, h = Draw.buttonSize(text)
    w = width or w
    local over = action and Draw.isOver(panel, x, y, w, h)
    local fill, ink = C.panel, C.text
    if not action then
        ink = C.faint
    elseif style == "key" then
        fill, ink = C.key, C.ink
    elseif style == "on" then
        fill, ink = C.bright, C.ink
    end
    Draw.rect(panel, x, y, w, h, fill)
    if over then Draw.rect(panel, x, y, w, h, WHITE, 0.15) end
    Draw.frame(panel, x, y, w, h, action and C.dim or C.line)
    Draw.centered(panel, text, x + w / 2, y + 6, ink)
    if action then Draw.Hits.add(panel, x, y, w, h, action) end
    return w, h
end
