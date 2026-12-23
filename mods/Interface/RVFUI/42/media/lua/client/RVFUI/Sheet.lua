require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Mannequin"

local UI = RVFUI
local Theme, Mannequin = UI.Theme, UI.Mannequin
if UI.Sheet then return end

-- What the Health pages are drawn with: colours, text sizes, boxes, buttons
local Sheet = {}
UI.Sheet = Sheet

local ART = "media/ui/RVFUI/rvf_"
local DESIGN_FONT = 14.25
local TEXT, DIM, OFF = { r = 0.93, g = 0.92, b = 0.88 }, { r = 0.64, g = 0.64, b = 0.61 }, { r = 0.46, g = 0.46, b = 0.44 }
local RED, AMBER, GREEN, BLUE = { r = 0.92, g = 0.36, b = 0.30 }, { r = 0.94, g = 0.69, b = 0.30 }, { r = 0.52, g = 0.76, b = 0.46 }, { r = 0.42, g = 0.65, b = 0.92 }
local PANEL, BUTTON = { r = 0.085, g = 0.09, b = 0.098 }, { r = 0.24, g = 0.17, b = 0.08 }
local INK, LAMP = { r = 0.06, g = 0.05, b = 0.05 }, { r = 0.95, g = 0.82, b = 0.62 }
Sheet.TEXT, Sheet.DIM, Sheet.OFF, Sheet.PANEL, Sheet.BUTTON = TEXT, DIM, OFF, PANEL, BUTTON
Sheet.RED, Sheet.AMBER, Sheet.GREEN, Sheet.BLUE = RED, AMBER, GREEN, BLUE

local function unit() return math.max(getCore():getScreenHeight() / 1080, Theme.fontHeight(UIFont.Small) / DESIGN_FONT) end
function Sheet.back(ui) ui:drawRect(0, 0, ui.width, ui.height, 0.8, 0.03, 0.032, 0.036) end

local function px(n) return math.floor(n * unit() + 0.5) end
local function high(font) return Theme.fontHeight(font) end

-- The text sizes the page was drawn with, at 1080p. The game's own text can be a good deal smaller on a big screen.
local SIZES, LADDER = { body = 14.25, head = 21.75, name = 24.75 }, { "Small", "Medium", "Large" }
local NEAR = 0.88
local function sized(role)
    for _, name in ipairs(LADDER) do if high(UIFont[name]) >= SIZES[role] * unit() * NEAR then return UIFont[name] end end
    return UIFont.Large
end
local function body() return sized("body") end
local function head() return sized("head") end

-- Wound names are larger than any text the game has at that size, so they are drawn enlarged
local function nameZoom() return math.max(1, SIZES.name * unit() / high(UIFont.Large)) end
local function nameHigh() return math.floor(high(UIFont.Large) * nameZoom() + 0.5) end
local function putName(ui, value, x, y, c, w)
    local zoom = nameZoom()
    ui:drawTextZoomed(Theme.fit(value, w / zoom, UIFont.Large), x, y, zoom, c.r, c.g, c.b, 1, UIFont.Large)
end
local function wide(font, value) return Theme.textWidth(value, font) end
local function put(ui, value, x, y, c, font, a) Theme.text(ui, value, x, y, c, a, font or body()) end
local function putRight(ui, value, x, y, c, font) Theme.textRight(ui, value, x, y, c, 1, font or body()) end
local function fit(value, w, font) return Theme.fit(value, w, font or body()) end

local function art(ui, name, x, y, w, h, a, c)
    local tex = Theme.texture(ART .. name .. ".png")
    if tex then ui:drawTextureScaled(tex, x, y, w, h, a, c.r, c.g, c.b) end
end

local function box(ui, x, y, w, h, c)
    Theme.panel(ui, Theme.tex.inner, x, y, w, h, 0.92, c or PANEL)
    ui:drawRect(x + px(6), y, w - px(12), 1, 0.16, 1, 1, 1)
end

function Sheet.bar(ui, x, y, w, h, share, c)
    ui:drawRect(x, y, w, h, 0.14, 1, 1, 1)
    local filled = math.floor(w * math.max(0, math.min(1, share)))
    if filled > 0 then ui:drawRect(x, y, filled, h, 1, c.r, c.g, c.b) end
end

local function over(ui, x, y, w, h)
    local mx, my = ui:getMouseX(), ui:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end

local function button(ui, label, x, y, w, kind, data)
    local font = head()
    local h = high(font) + px(6)
    w = w or wide(font, label) + px(20)
    local hot = over(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, hot and 1 or 0.9, BUTTON.r, BUTTON.g, BUTTON.b)
    ui:drawRectBorder(x, y, w, h, hot and 1 or 0.7, AMBER.r, AMBER.g, AMBER.b)
    put(ui, label, x + (w - wide(font, label)) / 2, y + px(3), hot and TEXT or AMBER, font)
    ui:hit(kind, x, y, w, h, data)
    return w, h
end

local function badge(ui, x, y, number, c)
    local r = px(12)
    art(ui, "disc", x - r - 2, y - r - 2, r * 2 + 4, r * 2 + 4, 1, INK)
    art(ui, "disc", x - r, y - r, r * 2, r * 2, 1, c)
    local font = head()
    put(ui, number, x - wide(font, tostring(number)) / 2, y - high(font) / 2, INK, font)
end

-- drawTextureAllPoint takes places on the screen, unlike the other draw calls; half the picture's width is the line, the rest fades
local function stroke(ui, x1, y1, x2, y2, c, a)
    local dx, dy = x2 - x1, y2 - y1
    local long = math.sqrt(dx * dx + dy * dy)
    if long < 1 then return end
    local left, top, thick = ui:getAbsoluteX(), ui:getAbsoluteY(), px(2)
    local nx, ny = -dy / long * thick, dx / long * thick
    x1, y1, x2, y2 = left + x1, top + y1, left + x2, top + y2
    ui:drawTextureAllPoint(Theme.texture(ART .. "line.png"), x1 - nx, y1 - ny, x2 - nx, y2 - ny, x2 + nx, y2 + ny, x1 + nx, y1 + ny, c.r, c.g, c.b, a or 0.9)
end
Sheet.stroke = stroke

local function join(ui, bx, by, x, y, c)
    local bend, thick = x - px(36), px(2)
    stroke(ui, bx, by, bend, y, c)
    ui:drawRect(bend, math.floor(y - thick / 2), x - bend, thick, 0.9, c.r, c.g, c.b)
end

-- The same line in right angles, for a place whose straight line would cross other marked places; it first goes down by drop
local function joinSquare(ui, bx, by, x, y, c, drop)
    local bend, thick = x - px(36), px(2)
    by, y = math.floor(by - thick / 2), math.floor(y - thick / 2)
    ui:drawRect(bx, by, thick, drop, 0.9, c.r, c.g, c.b)
    by = by + drop
    ui:drawRect(bx, by, bend - bx, thick, 0.9, c.r, c.g, c.b)
    ui:drawRect(bend, math.min(by, y), thick, math.abs(by - y) + thick, 0.9, c.r, c.g, c.b)
    ui:drawRect(bend + thick, y, x - bend - thick, thick, 0.9, c.r, c.g, c.b)
end

local function dot(ui, x, y, c)
    local r = px(6)
    art(ui, "disc", x - r - 1, y - r - 1, r * 2 + 2, r * 2 + 2, 1, INK)
    art(ui, "disc", x - r, y - r, r * 2, r * 2, 1, c)
end

local function stand(ui, x, y, w, h)
    local glow = math.floor(h * 1.1)
    art(ui, "glow", x + (w - glow) / 2, y + (h - glow) / 2, glow, glow, 0.28, LAMP)
    return Mannequin.place(ui.female, x, y, w, h)
end

function Sheet.vitals(ui, list, y)
    local small, medium = high(body()), head()
    local step = ui.width / #list
    for i, v in ipairs(list) do
        local x, w = math.floor((i - 1) * step), math.floor(step - px(18))
        put(ui, v[1], x, y, DIM)
        put(ui, v[2], x, y + small, v[6] and v[5] or TEXT, medium)
        local after = x + wide(medium, v[2]) + px(8)
        put(ui, fit(v[3], x + w - after), after, y + small + high(medium) - small - px(2), v[7] or v[5])
        Sheet.bar(ui, x, y + small + high(medium) + px(3), w, px(3), v[4], v[5])
    end
end

-- A box with its title, and a remark at the right. Returns where its content starts
function Sheet.titled(ui, x, y, w, h, title, remark)
    box(ui, x, y, w, h)
    put(ui, title, x + px(18), y + px(10), TEXT, head())
    local used = wide(head(), title) + px(54)
    if remark then putRight(ui, fit(remark, w - used), x + w - px(18), y + px(10) + high(head()) - high(body()) - px(2), DIM) end
    return y + px(10) + high(head()) + px(8)
end

function Sheet.titleHigh() return px(18) + high(head()) end

Sheet.px, Sheet.unit, Sheet.high, Sheet.wide, Sheet.body, Sheet.head = px, unit, high, wide, body, head
Sheet.put, Sheet.putRight, Sheet.fit, Sheet.putName, Sheet.nameHigh = put, putRight, fit, putName, nameHigh
Sheet.art, Sheet.box, Sheet.over, Sheet.button, Sheet.badge = art, box, over, button, badge
Sheet.join, Sheet.joinSquare, Sheet.dot, Sheet.stand = join, joinSquare, dot, stand

return Sheet
