require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/OrganMap"

local UI = RVFUI
local Theme = UI.Theme
if UI.Organs then return end

local Organs = { BACK_TO_FRONT = { "kidneys", "stomach", "lungs", "liver", "heart", "brain" } }
UI.Organs = Organs

local ART = "media/ui/RVFUI/rvf_org_"
local WHITE = { r = 1, g = 1, b = 1 }
local HIT_EDGE = 0.12

local function art(key, id, plain) return Theme.texture(ART .. key .. "_" .. id .. (plain and "_g" or "") .. ".png") end

local function picture(ui, key, id, x, y, w, h, look)
    look = look or {}
    local tex, grey = art(key, id), look.c and art(key, id, true)
    if tex then ui:drawTextureScaled(tex, x, y, w, h, look.dim or 1, 1, 1, 1) end
    if grey then ui:drawTextureScaled(grey, x, y, w, h, look.a or 1, look.c.r, look.c.g, look.c.b) end
    if look.lit and tex then ui:drawTextureScaled(art(key, id, true) or tex, x, y, w, h, 0.35, WHITE.r, WHITE.g, WHITE.b) end
end

function Organs.box(f, key, id)
    local b = UI.OrganMap[key][id]
    return f.x + b[1] * f.scale, f.y + b[2] * f.scale, b[3] * f.scale, b[4] * f.scale
end

-- All organs in their places in a figure. looks by id: c, a = a colour over it and how strong, lit
function Organs.draw(ui, f, key, looks)
    for _, id in ipairs(Organs.BACK_TO_FRONT) do
        local x, y, w, h = Organs.box(f, key, id)
        picture(ui, key, id, x, y, w, h, looks[id])
    end
end

-- One organ as large as it fits in a box
function Organs.one(ui, key, id, x, y, w, h, look)
    local b = UI.OrganMap[key][id]
    local scale = math.min(w / b[3], h / b[4])
    local iw, ih = b[3] * scale, b[4] * scale
    picture(ui, key, id, x + (w - iw) / 2, y + (h - ih) / 2, iw, ih, look)
end

function Organs.centre(f, key, id)
    local x, y, w, h = Organs.box(f, key, id)
    if id == "kidneys" then return x + w * 0.13, y + h * 0.13 end
    if id == "stomach" then return x + w * 0.62, y + h * 0.82 end
    if id == "lungs" then return x + w * 0.18, y + h * 0.5 end
    return x + w / 2, y + h / 2
end

function Organs.at(f, key, mx, my)
    for k = #Organs.BACK_TO_FRONT, 1, -1 do
        local id = Organs.BACK_TO_FRONT[k]
        local x, y, w, h = Organs.box(f, key, id)
        local ex, ey = w * HIT_EDGE, h * HIT_EDGE
        if mx >= x + ex and mx < x + w - ex and my >= y + ey and my < y + h - ey then return id end
    end
    return nil
end

return Organs
