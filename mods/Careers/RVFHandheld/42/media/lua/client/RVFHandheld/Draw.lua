require "ISUI/ISPanel"
require "RVFUI/Theme"
require "RVFUI/Settings"
require "RVFHandheld/State"

local H = RVFHandheld
local UI = RVFUI
local Theme = UI.Theme
if H.Draw then return end

local Draw = {}
H.Draw = Draw

Draw.color = {
    shell = { r = 0.21, g = 0.22, b = 0.215 }, edge = { r = 0.34, g = 0.36, b = 0.35 }, glass = { r = 0.025, g = 0.070, b = 0.055 },
    panel = { r = 0.045, g = 0.125, b = 0.095 }, line = { r = 0.13, g = 0.33, b = 0.25 }, text = { r = 0.72, g = 1.00, b = 0.87 },
    dim = { r = 0.42, g = 0.68, b = 0.57 }, faint = { r = 0.24, g = 0.43, b = 0.35 }, bright = { r = 0.40, g = 1.00, b = 0.72 },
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

function Draw.disc(ui, x, y, radius, color, alpha)
    local texture = Theme.texture(Theme.tex.disc)
    if texture then
        ui:drawTextureScaled(texture, x - radius, y - radius, radius * 2, radius * 2, alpha or 1, color.r, color.g, color.b)
    else
        Draw.rect(ui, x - radius, y - radius, radius * 2, radius * 2, color, alpha)
    end
end

function Draw.diamond(ui, x, y, radius, color, alpha)
    ui:drawPolygon(nil, x, y - radius, x + radius, y, x, y + radius, x - radius, y, color.r, color.g, color.b, alpha or 1)
end

-- The game moves each corner of a line by its thickness, so a line comes out twice as wide as asked
function Draw.line(ui, x1, y1, x2, y2, width, color, alpha)
    ui:drawLine(nil, x1, y1, x2, y2, width / 2, alpha or 1, color.r, color.g, color.b)
end

function Draw.text(ui, text, x, y, color, font)
    Theme.text(ui, text, x, y, color or C.text, 1, font)
end

function Draw.right(ui, text, x, y, color, font)
    Theme.textRight(ui, text, x, y, color or C.text, 1, font)
end

function Draw.centered(ui, text, x, y, color, font)
    Theme.text(ui, text, x - Theme.textWidth(text, font) / 2, y, color or C.text, 1, font)
end

local wrapped, wrappedCount = {}, 0
local MOST_WRAPPED = 600

function Draw.wrap(text, width, font)
    width = math.floor(width)
    local key = tostring(font or Theme.font()) .. "|" .. width .. "|" .. text
    if not wrapped[key] then
        if wrappedCount >= MOST_WRAPPED then wrapped, wrappedCount = {}, 0 end
        wrapped[key] = UI.Settings.wrap(text, width, font)
        wrappedCount = wrappedCount + 1
    end
    return wrapped[key]
end

function Draw.paragraph(ui, text, x, y, width, color, font)
    local step = Theme.fontHeight(font) + 1
    for _, line in ipairs(Draw.wrap(text, width, font)) do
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

function Draw.Hits.add(panel, x, y, w, h, action, tip)
    panel.hits[#panel.hits + 1] = { x = x, y = y, w = w, h = h, action = action, tip = tip }
end

function Draw.Hits.at(panel, x, y)
    for i = #panel.hits, 1, -1 do
        local hit = panel.hits[i]
        if x >= hit.x and x < hit.x + hit.w and y >= hit.y and y < hit.y + hit.h then return hit end
    end
    return nil
end

function Draw.isOver(panel, x, y, w, h)
    local mx, my = panel:getMouseX(), panel:getMouseY()
    return panel:isMouseOver() and mx >= x and mx < x + w and my >= y and my < y + h
end

function Draw.buttonSize(text)
    return Theme.textWidth(text) + 24, Theme.fontHeight() + 12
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
