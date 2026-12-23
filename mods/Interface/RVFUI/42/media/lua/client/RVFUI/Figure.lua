require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
if UI.Figure then return end

local Figure = {}
UI.Figure = Figure

Figure.W, Figure.H = 123, 302
Figure.PARTS = 17
Figure.FILES = {
    [0] = "left-hand", "right-hand", "lower-left-arm", "lower-right-arm", "upper-left-arm", "upper-right-arm",
    "chest", "abdomen", "head", "neck", "groin", "left-thigh", "right-thigh", "left-calf", "right-calf",
    "left-foot", "right-foot",
}
Figure.TOP_DOWN = { 8, 9, 6, 7, 4, 5, 2, 3, 0, 1, 10, 11, 12, 13, 14, 15, 16 }
local PART_Z = { [6] = 30, [7] = 50, [10] = 100 }

local sets = {}
function Figure.art(female)
    local sex = female and "female" or "male"
    if sets[sex] then return sets[sex] end
    local t = { base = Theme.texture("media/ui/BodyParts/" .. sex .. "_base_white"),
        outline = Theme.texture("media/ui/BodyParts/bps_" .. sex .. "_outlines"), parts = {} }
    for i = 0, Figure.PARTS - 1 do t.parts[i] = Theme.texture("media/ui/BodyParts/bps_" .. sex .. "_" .. Figure.FILES[i]) end
    sets[sex] = t
    return t
end

function Figure.place(female, x, y, w, h)
    local scale = math.max(0.1, math.min(w / Figure.W, h / Figure.H))
    local fw, fh = Figure.W * scale, Figure.H * scale
    return { t = Figure.art(female), x = x + (w - fw) / 2, y = y, w = fw, h = fh, scale = scale }
end

function Figure.partAt(f, mx, my)
    if not f then return nil end
    local best, bestZ
    for i = 0, Figure.PARTS - 1 do
        local tex = f.t.parts[i]
        if tex then
            local x, y = f.x + tex:getOffsetX() * f.scale, f.y + tex:getOffsetY() * f.scale
            local z = PART_Z[i] or 0
            if mx >= x and mx <= x + tex:getWidth() * f.scale and my >= y and my <= y + tex:getHeight() * f.scale
                and (not bestZ or z > bestZ) then
                best, bestZ = i, z
            end
        end
    end
    return best
end

function Figure.draw(ui, f, colourOf, lit)
    if f.t.base then ui:drawTextureScaledUniform(f.t.base, f.x, f.y, f.scale, 0.25, 1, 1, 1) end
    for i = 0, Figure.PARTS - 1 do
        local tex = f.t.parts[i]
        if tex then
            local c, a = colourOf(i)
            if lit == i then a = 1 end
            ui:drawTextureScaledUniform(tex, f.x, f.y, f.scale, a, c.r, c.g, c.b)
        end
    end
    if f.t.outline then ui:drawTextureScaledUniform(f.t.outline, f.x, f.y, f.scale, 1, 1, 1, 1) end
end

function Figure.mix(a, b, t)
    t = math.max(0, math.min(1, t))
    return { r = a.r + (b.r - a.r) * t, g = a.g + (b.g - a.g) * t, b = a.b + (b.b - a.b) * t }
end

function Figure.partName(index)
    return BodyPartType.getDisplayName(BodyPartType.FromIndex(index))
end

local PAIR_NAME = { [0] = "hands", [2] = "forearms", [4] = "upper arms", [11] = "thighs", [13] = "shins", [15] = "feet" }
local PARTNER = { [0] = 1, [1] = 0, [2] = 3, [3] = 2, [4] = 5, [5] = 4, [11] = 12, [12] = 11, [13] = 14, [14] = 13, [15] = 16, [16] = 15 }
Figure.PARTNER = PARTNER

function Figure.partNames(indices, pairPrefix)
    local has, done, names = {}, {}, {}
    for _, i in ipairs(indices) do has[i] = true end
    for _, i in ipairs(indices) do
        local other = PARTNER[i]
        if other and has[other] then
            local first = math.min(i, other)
            if not done[first] then
                done[first] = true
                names[#names + 1] = (pairPrefix or "") .. PAIR_NAME[first]
            end
        else
            names[#names + 1] = Figure.partName(i):lower()
        end
    end
    return names
end

return Figure
