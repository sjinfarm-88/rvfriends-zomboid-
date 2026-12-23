require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/MannequinMap"

local UI = RVFUI
local Theme = UI.Theme
if UI.Mannequin then return end

local Mannequin = { W = 512, H = 1024 }
UI.Mannequin = Mannequin

local ART = "media/ui/RVFUI/rvf_fig_"
local LAST = 16
local SMALL_BELOW = 300
local REACH = 58
local SHADE_PAD, SHADE_W, SHADE_H = 80, 672, 1184
local UNDER_BONE = { r = 0.32, g = 0.24, b = 0.12 }
local WHITE = { r = 1, g = 1, b = 1 }

function Mannequin.place(female, x, y, w, h)
    local key = female and "f" or "m"
    local scale = math.min(w / Mannequin.W, h / Mannequin.H)
    local fw, fh = Mannequin.W * scale, Mannequin.H * scale
    return { x = x + (w - fw) / 2, y = y + (h - fh) / 2, w = fw, h = fh, scale = scale, map = UI.MannequinMap[key],
        art = ART .. key .. (fh < SMALL_BELOW and "s" or ""), big = ART .. key, small = fh < SMALL_BELOW }
end

local function fromLine(p, x, y)
    local dx, dy = p[7] - p[5], p[8] - p[6]
    local t = math.max(0, math.min(1, ((x - p[5]) * dx + (y - p[6]) * dy) / math.max(1, dx * dx + dy * dy)))
    local ex, ey = x - p[5] - t * dx, y - p[6] - t * dy
    return math.sqrt(ex * ex + ey * ey) * p[9]
end

function Mannequin.partAt(f, x, y)
    if not f then return nil end
    x, y = (x - f.x) / f.scale, (y - f.y) / f.scale
    local best, near = nil, REACH
    for i = 0, LAST do
        local d = fromLine(f.map[i], x, y)
        if d < near then best, near = i, d end
    end
    return best
end

function Mannequin.centre(f, i)
    local p = f.map[i]
    return f.x + (p[5] + p[7]) / 2 * f.scale, f.y + (p[6] + p[8]) / 2 * f.scale
end

local function piece(ui, f, path, i, c, a)
    local tex, p = Theme.texture(path .. ".png"), f.map[i]
    if tex then ui:drawTextureScaled(tex, f.x + p[1] * f.scale, f.y + p[2] * f.scale, p[3] * f.scale, p[4] * f.scale, a, c.r, c.g, c.b) end
end

function Mannequin.draw(ui, f, looks, lit, tint)
    local base, skin = Theme.texture(f.art .. ".png"), tint or WHITE
    if base then ui:drawTextureScaled(base, f.x, f.y, f.w, f.h, 1, skin.r, skin.g, skin.b) end
    for i = 0, LAST do
        local look = looks[i]
        if look and look.broken then
            piece(ui, f, f.art .. "_" .. i, i, UNDER_BONE, 0.9)
            piece(ui, f, f.big .. "_b" .. i, i, WHITE, 1)
            piece(ui, f, f.art .. "_" .. i, i, look.c, look.a * 0.25)
        elseif look then
            piece(ui, f, f.art .. "_" .. i, i, look.c, look.a)
        end
        if lit == i then piece(ui, f, f.art .. "_" .. i, i, WHITE, 0.25) end
    end
    local rim = f.small and Theme.texture(f.art .. "_rim.png")
    if rim then ui:drawTextureScaled(rim, f.x, f.y, f.w, f.h, 0.55, 0.88, 0.88, 0.85) end
end

function Mannequin.shade(ui, f, a)
    local tex, s = Theme.texture(f.big .. "s_shade.png"), f.scale
    if tex then ui:drawTextureScaled(tex, f.x - SHADE_PAD * s, f.y - SHADE_PAD * s, SHADE_W * s, SHADE_H * s, a, 1, 1, 1) end
end

return Mannequin
