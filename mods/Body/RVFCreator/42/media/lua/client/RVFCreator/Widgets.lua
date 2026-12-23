require "RVFCreator/Core"
require "RVFCreator/Draw"

local C = RVFCreator
local D = C.Draw
local col = C.color
local W = {}
C.Widgets = W

local sz = D.px
local PAD, GAP = 10, 6

table.insert(D.measures, function() PAD, GAP = sz(10), sz(6) end)

function W.header(title, right)
    return { h = D.height(D.FONT_MEDIUM) + sz(16), draw = function(ui, x, y, w)
        D.text(ui, title, x, y + sz(9), col.accent, D.FONT_MEDIUM)
        if right then D.textRight(ui, right, x + w, y + sz(12), col.dim) end
    end }
end

function W.note(text, colour)
    local lines
    return { measure = function(w)
        lines = D.wrap(text, D.FONT_SMALL, w - sz(4))
        return #lines * D.height(D.FONT_SMALL) + sz(8)
    end, draw = function(ui, x, y)
        for i, line in ipairs(lines) do D.text(ui, line, x, y + (i - 1) * D.height(D.FONT_SMALL), colour or col.dim) end
    end }
end

function W.space(h)
    return { h = sz(h), draw = function() end }
end

local function chipWidth(label)
    return D.width(D.FONT_SMALL, label) + sz(20)
end

function W.chips(options)
    local placed
    local ch = D.height(D.FONT_SMALL) + sz(10)
    return {
        measure = function(w)
            placed = {}
            local cx, cy = 0, 0
            for _, o in ipairs(options) do
                local cw = chipWidth(o.label)
                if cx > 0 and cx + cw > w then cx, cy = 0, cy + ch + GAP end
                table.insert(placed, { o = o, x = cx, y = cy, w = cw })
                cx = cx + cw + GAP
            end
            return cy + ch + GAP + sz(2)
        end,
        draw = function(ui, x, y, _, _, hover)
            for _, p in ipairs(placed) do
                D.chip(ui, x + p.x, y + p.y, p.o.label, p.o.on, hover == p.o)
            end
        end,
        hit = function(rx, ry)
            for _, p in ipairs(placed) do
                if D.inside(rx, ry, p.x, p.y, p.w, ch) then return p.o end
            end
        end,
    }
end

function W.button(label, onClick, filled, card)
    local target = { key = "button:" .. label, click = onClick, card = card }
    return {
        h = sz(40),
        draw = function(ui, x, y, w, hh, hover) D.button(ui, x, y, w, hh - sz(8), label, hover == target, filled) end,
        hit = function() return target end,
    }
end

local function tileLines(label, font, width)
    local lines = D.wrap(label or "", font, width)
    if #lines > 2 then
        lines = { lines[1], D.fit(lines[2] .. " " .. lines[3], font, width) }
    end
    for i, l in ipairs(lines) do lines[i] = D.fit(l, font, width) end
    return lines
end

local function drawTile(ui, t, x, y, w, h, hot)
    local picked = t.picked
    local labelH = t.label and (D.height(D.FONT_SMALL) * (t.oneLine and 1 or 2) + sz(6)) or 0
    local ix, iy, iw, ih = x + sz(6), y + sz(6), w - sz(12), h - sz(12) - labelH
    if t.live and ui.liveTile then
        D.rect(ui, x, y + h - labelH - sz(6), w, labelH + sz(6), picked and col.select or (hot and col.rowHover or col.row))
        ui:liveTile(t, ix, iy, iw, ih)
    else
        D.rect(ui, x, y, w, h, picked and col.select or (hot and col.rowHover or col.row))
    end
    D.border(ui, x, y, w, h, picked and col.accent or (hot and col.dim or col.line))
    local alpha = t.dim and 0.35 or 1
    if t.colour then
        D.rect(ui, ix, iy, iw, ih, t.colour, alpha)
    end
    if t.face then
        if t.backing then
            local fx, fy, fw, fh = D.faceFit(t.face, ix, iy, iw, ih)
            D.rect(ui, fx, fy, fw, fh, t.backing, alpha)
        end
        if not D.face(ui, t.face, ix, iy, iw, ih, alpha) then D.texture(ui, t.face, ix, iy, iw, ih, alpha) end
        for _, layer in ipairs(t.layers or {}) do D.face(ui, layer.tex, ix, iy, iw, ih, alpha, layer.tint) end
    elseif t.tex then
        local s = math.min(iw, ih, sz(t.texSize or 48))
        D.texture(ui, t.tex, ix + (iw - s) / 2, iy + (ih - s) / 2, s, s, alpha)
    elseif t.big then
        D.textCentre(ui, t.big, x + w / 2, iy + (ih - D.height(D.FONT_LARGE)) / 2, t.dim and col.faint or col.text, D.FONT_LARGE)
    end
    if t.label then
        local lines = tileLines(t.label, D.FONT_SMALL, w - sz(8))
        if t.oneLine then lines = { lines[1] } end
        local ly = y + h - labelH + sz(2)
        for i, l in ipairs(lines) do
            D.textCentre(ui, l, x + w / 2, ly + (i - 1) * D.height(D.FONT_SMALL), t.dim and col.faint or col.text)
        end
    end
    if t.badge then
        local bw = D.width(D.FONT_SMALL, t.badge) + sz(8)
        D.rect(ui, x + w - bw - sz(2), y + sz(2), bw, D.height(D.FONT_SMALL) + sz(2), col.bg, 0.85)
        D.text(ui, t.badge, x + w - bw + sz(2), y + sz(3), t.badgeColour or col.dim)
    end
    if t.flag then
        D.rect(ui, x + sz(2), y + sz(2), sz(16), sz(16), col.bad)
        D.textCentre(ui, "!", x + sz(10), y + sz(3), col.ink)
    end
    if picked then
        D.rect(ui, x, y + h - sz(3), w, sz(3), col.accent)
    end
end

function W.grid(tiles, size, height)
    local per, tw
    local th = sz(height or size)
    size = sz(size)
    return {
        measure = function(w)
            per = math.max(1, math.floor((w + GAP) / (size + GAP)))
            tw = math.floor((w - (per - 1) * GAP) / per)
            return math.ceil(#tiles / per) * (th + GAP) + sz(2)
        end,
        draw = function(ui, x, y, _, _, hover)
            for i, t in ipairs(tiles) do
                local cx = x + ((i - 1) % per) * (tw + GAP)
                local cy = y + math.floor((i - 1) / per) * (th + GAP)
                drawTile(ui, t, cx, cy, tw, th, hover == t)
            end
        end,
        hit = function(rx, ry)
            local cx = math.floor(rx / (tw + GAP))
            local cy = math.floor(ry / (th + GAP))
            if rx - cx * (tw + GAP) > tw or ry - cy * (th + GAP) > th then return nil end
            if cx >= per then return nil end
            return tiles[cy * per + cx + 1]
        end,
    }
end

function W.stepper(label, value, onStep, step)
    step = step or 1
    local minus = { key = "minus:" .. label, click = function() onStep(-step) end }
    local plus = { key = "plus:" .. label, click = function() onStep(step) end }
    return {
        h = sz(38),
        draw = function(ui, x, y, w, hh, hover)
            D.text(ui, label, x, y + (hh - sz(8) - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - sz(130), y, sz(36), hh - sz(8), "-", hover == minus)
            D.textCentre(ui, tostring(value), x + w - sz(65), y + (hh - sz(8) - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - sz(36), y, sz(36), hh - sz(8), "+", hover == plus)
        end,
        hit = function(rx, _, w)
            if rx >= w - sz(130) and rx < w - sz(94) then return minus end
            if rx >= w - sz(36) then return plus end
        end,
    }
end

function W.card(target, measureLines, drawBody)
    return {
        measure = function(w) return measureLines(w) end,
        draw = function(ui, x, y, w, hh, hover)
            local picked = target.picked
            D.rect(ui, x, y, w, hh - sz(8), picked and target.pickedColour or (hover == target and col.rowHover or col.row))
            D.border(ui, x, y, w, hh - sz(8), picked and (target.border or col.accent) or col.line)
            drawBody(ui, x, y, w, hh - sz(8))
        end,
        hit = function() return target end,
    }
end

function W.picker(hue, current, hsv, onHue, onColour, tryColour)
    local cols, rowsN, cell = 14, 10, sz(15)
    local function sv(i, j) return hsv(hue, (i + 0.5) / cols, 1 - j / rowsN * 0.9) end
    local targets = {}
    local function target(key, make)
        if not targets[key] then targets[key] = make() end
        return targets[key]
    end
    return {
        h = rowsN * cell + sz(14),
        draw = function(ui, x, y, _, _, hover)
            for i = 0, cols - 1 do
                for j = 0, rowsN - 1 do
                    D.rect(ui, x + i * cell, y + j * cell, cell, cell, sv(i, j))
                end
            end
            local hx = x + cols * cell + sz(12)
            for j = 0, rowsN - 1 do
                D.rect(ui, hx, y + j * cell, sz(24), cell, hsv(j / rowsN, 0.8, 0.9))
            end
            D.border(ui, hx - 1, y + math.floor(hue * rowsN) * cell - 1, sz(26), cell + 2, col.text)
            if hover and hover.cell then D.border(ui, x + hover.cell[1] * cell, y + hover.cell[2] * cell, cell, cell, col.text) end
            if current then
                D.rect(ui, hx + sz(40), y, sz(60), sz(40), current)
                D.border(ui, hx + sz(40), y, sz(60), sz(40), col.line)
                D.text(ui, string.format("#%02X%02X%02X", math.floor(current.r * 255 + 0.5), math.floor(current.g * 255 + 0.5), math.floor(current.b * 255 + 0.5)), hx + sz(40), y + sz(46), col.dim)
            end
        end,
        hit = function(rx, ry)
            local i, j = math.floor(rx / cell), math.floor(ry / cell)
            if j < 0 or j >= rowsN then return nil end
            if i >= 0 and i < cols then
                return target("pick:" .. i .. ":" .. j, function()
                    local c = sv(i, j)
                    return { key = "pick:" .. hue .. ":" .. i .. ":" .. j, cell = { i, j }, tryOn = tryColour and tryColour(c), click = function() onColour(c) end }
                end)
            end
            local hx = cols * cell + sz(12)
            if rx >= hx and rx < hx + sz(24) then
                return target("hue:" .. j, function() return { key = "hue:" .. j, click = function() onHue(j / rowsN) end } end)
            end
        end,
    }
end

function W.slider(lo, hi, value, default, labelOf, onPick, tryPick)
    local step, trackH = sz(34), sz(8)
    local n = hi - lo
    local targets = {}
    return {
        h = sz(64),
        draw = function(ui, x, y, _, _, hover)
            local ty = y + sz(30)
            D.rect(ui, x + sz(12), ty, n * step, trackH, col.row)
            D.rect(ui, x + sz(12), ty, (value - lo) * step, trackH, col.accent)
            for v = lo, hi do
                local tx = x + sz(12) + (v - lo) * step
                D.rect(ui, tx - 1, ty - (v == default and sz(6) or sz(3)), 2, trackH + (v == default and sz(12) or sz(6)), v == default and col.text or col.line)
            end
            local shown = hover and hover.value or value
            local kx = x + sz(12) + (shown - lo) * step
            D.rect(ui, kx - sz(7), ty - sz(8), sz(14), trackH + sz(16), hover and hover.value and col.text or col.accent)
            D.textCentre(ui, labelOf(shown), kx, y + sz(4), col.text)
            D.text(ui, labelOf(lo), x + sz(4), y + sz(46), col.dim)
            D.textCentre(ui, labelOf(hi), x + sz(12) + n * step, y + sz(46), col.dim)
        end,
        hit = function(rx, ry)
            if ry < sz(14) or ry > sz(56) then return nil end
            local v = lo + math.floor((rx - sz(12)) / step + 0.5)
            if v < lo or v > hi then return nil end
            if not targets[v] then
                targets[v] = { key = "slide:" .. v, value = v, tryOn = tryPick and tryPick(v), click = function() onPick(v) end }
            end
            return targets[v]
        end,
    }
end

function W.bars(list, max)
    local lh = D.height(D.FONT_SMALL) + sz(8)
    return {
        measure = function() return #list * lh + sz(4) end,
        draw = function(ui, x, y, w)
            for i, s in ipairs(list) do
                local ry = y + (i - 1) * lh
                D.text(ui, s.name, x, ry + sz(2), col.text)
                local bx = x + math.floor(w * 0.45)
                local bw = w - (bx - x) - sz(30)
                D.bar(ui, bx, ry + sz(5), bw, lh - sz(10), s.level, max or 10, s.colour)
                if s.after and s.after ~= s.level then
                    local mx = bx + bw * math.max(0, math.min(1, s.after / (max or 10)))
                    D.rect(ui, mx - 1, ry + 2, 3, lh - 4, s.after > s.level and col.good or col.bad)
                end
                D.textRight(ui, tostring(s.after or s.level), x + w, ry + sz(2), s.after and s.after ~= s.level and (s.after > s.level and col.good or col.bad) or col.dim)
            end
        end,
    }
end

function W.facts(list)
    local rows
    local lh = D.height(D.FONT_SMALL)
    return {
        measure = function(w)
            rows = {}
            local total = 0
            for _, f in ipairs(list) do
                local lines = D.wrap(f[2] or "", D.FONT_SMALL, math.floor(w * 0.68))
                table.insert(rows, { label = f[1], lines = lines, colour = f[3] })
                total = total + #lines * lh + sz(8)
            end
            return total + sz(4)
        end,
        draw = function(ui, x, y, w)
            local ry = y
            for _, r in ipairs(rows) do
                D.rect(ui, x, ry, w, #r.lines * lh + sz(6), col.row)
                D.text(ui, r.label, x + sz(8), ry + sz(3), col.dim)
                for i, l in ipairs(r.lines) do D.text(ui, l, x + math.floor(w * 0.30), ry + sz(3) + (i - 1) * lh, r.colour or col.text) end
                ry = ry + #r.lines * lh + sz(8)
            end
        end,
    }
end

W.PAD = PAD
W.GAP = GAP

return W
