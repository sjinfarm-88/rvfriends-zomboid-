require "RVFCreator/Core"
require "RVFCreator/Draw"
require "RVFCreator/Widgets"

local C = RVFCreator
local D = C.Draw
local W = C.Widgets
local col = C.color
local sz = D.px
local Ch = {}
C.Chart = Ch

Ch.W, Ch.H = 123, 302
Ch.LAST = 16
Ch.FILES = { [0] = "left-hand", "right-hand", "lower-left-arm", "lower-right-arm", "upper-left-arm", "upper-right-arm", "chest", "abdomen", "head",
    "neck", "groin", "left-thigh", "right-thigh", "left-calf", "right-calf", "left-foot", "right-foot" }
local OVER = { [6] = 30, [7] = 50, [10] = 100 }

local sets = {}

function Ch.art(female)
    local sex = female and "female" or "male"
    if not sets[sex] then
        local path = "media/ui/BodyParts/"
        local set = { base = getTexture(path .. sex .. "_base_white.png"), outline = getTexture(path .. "bps_" .. sex .. "_outlines.png"), parts = {} }
        for i = 0, Ch.LAST do set.parts[i] = getTexture(path .. "bps_" .. sex .. "_" .. Ch.FILES[i] .. ".png") end
        sets[sex] = set
    end
    return sets[sex]
end

local function partAt(art, scale, rx, ry)
    local best, top
    for i = 0, Ch.LAST do
        local tex = art.parts[i]
        local z = OVER[i] or 0
        if tex and D.inside(rx, ry, tex:getOffsetX() * scale, tex:getOffsetY() * scale, tex:getWidth() * scale, tex:getHeight() * scale)
            and (not top or z > top) then
            best, top = i, z
        end
    end
    return best
end

local function drawSlot(ui, s, x, y, k, hot)
    D.rect(ui, x, y, k, k, col.white, s.tex and 0.07 or 0.03)
    local pic = math.min(k - 4, sz(64))
    D.texture(ui, s.tex or s.ghost, x + (k - pic) / 2, y + (k - pic) / 2, pic, pic, s.tex and 1 or 0.2)
    D.border(ui, x, y, k, k, (s.picked or hot) and (s.picked and col.accent or col.text) or col.line)
    if s.picked then D.border(ui, x + 1, y + 1, k - 2, k - 2, col.accent) end
    if s.count and s.count > 1 then D.textRight(ui, tostring(s.count), x + k - 4, y + k - D.height(D.FONT_SMALL), col.dim) end
end

-- def: female, height, slot, left, right, shade(part) -> colour, alpha, part(part) -> target
function W.chart(def)
    local art = Ch.art(def.female)
    local g = {}
    local function column(list, x, side, ui, y, hover)
        for i, s in ipairs(list) do
            local sy = y + (i - 1) * g.step
            local hot = hover == s
            drawSlot(ui, s, x, sy, g.k, hot)
            if g.labels or hot or s.picked then
                local ly = sy + (g.k - D.height(D.FONT_SMALL)) / 2
                local c = (s.picked or hot) and col.text or col.dim
                if side == 0 then D.text(ui, s.label, x + g.k + sz(8), ly, c) else D.textRight(ui, s.label, x - sz(8), ly, c) end
            end
        end
    end
    return {
        measure = function(w)
            g.w, g.h = w, def.height
            g.step = def.height / math.max(#def.left, #def.right)
            g.k = math.floor(math.min(sz(def.slot), g.step - sz(6)))
            local room = 0
            for _, list in ipairs({ def.left, def.right }) do
                for _, s in ipairs(list) do room = math.max(room, D.width(D.FONT_SMALL, s.label)) end
            end
            local full = math.min(def.height / Ch.H, (w - 2 * g.k - sz(20)) / Ch.W)
            local beside = (w - 2 * (g.k + sz(12) + room)) / Ch.W
            g.labels = beside >= full * 0.55
            g.scale = g.labels and math.min(full, beside) or full
            g.x, g.y = (w - Ch.W * g.scale) / 2, (def.height - Ch.H * g.scale) / 2
            return def.height
        end,
        draw = function(ui, x, y, w, _, hover)
            local bx, by = x + g.x, y + g.y
            if art.base then ui:drawTextureScaledUniform(art.base, bx, by, g.scale, 0.28, 1, 1, 1) end
            for i = 0, Ch.LAST do
                local c, a = def.shade(i)
                if art.parts[i] and c then
                    if hover and hover.part == i then a = math.min(1, a + 0.35) end
                    ui:drawTextureScaledUniform(art.parts[i], bx, by, g.scale, a, c.r, c.g, c.b)
                end
            end
            if art.outline then ui:drawTextureScaledUniform(art.outline, bx, by, g.scale, 0.55, 1, 1, 1) end
            column(def.left, x, 0, ui, y, hover)
            column(def.right, x + w - g.k, 1, ui, y, hover)
        end,
        hit = function(rx, ry)
            local list = rx < g.k and def.left or rx >= g.w - g.k and def.right or nil
            if list then
                local i = math.floor(ry / g.step)
                if ry - i * g.step <= g.k then return list[i + 1] end
                return nil
            end
            local part = partAt(art, g.scale, rx - g.x, ry - g.y)
            return part and def.part(part) or nil
        end,
    }
end

return Ch
