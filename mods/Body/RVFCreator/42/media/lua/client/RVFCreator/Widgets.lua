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
    local medium, small = D.height(D.FONT_MEDIUM), D.height(D.FONT_SMALL)
    local below
    return { measure = function(w)
        local beside = not right or D.width(D.FONT_MEDIUM, title) + sz(16) + D.width(D.FONT_SMALL, right) <= w
        below = beside and {} or D.wrap(right, D.FONT_SMALL, w)
        return medium + sz(16) + #below * small
    end, draw = function(ui, x, y, w)
        D.text(ui, D.fit(title, D.FONT_MEDIUM, w), x, y + sz(9), col.text, D.FONT_MEDIUM)
        if right and #below == 0 then D.textRight(ui, right, x + w, y + sz(12), col.dim) end
        for i, line in ipairs(below) do D.text(ui, line, x, y + sz(9) + medium + (i - 1) * small, col.dim) end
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

function W.link(title, right, target)
    return { h = D.height(D.FONT_MEDIUM) + sz(16), draw = function(ui, x, y, w, _, hover)
        D.text(ui, title, x, y + sz(9), col.text, D.FONT_MEDIUM)
        local hot = hover == target
        local room = w - sz(32) - D.width(D.FONT_MEDIUM, title)
        D.textRight(ui, D.fit(right, D.FONT_SMALL, room), x + w - sz(16), y + sz(13), hot and col.accent or col.dim)
        D.art(ui, "right", x + w - sz(16), y + sz(13), sz(16), sz(16), hot and col.accent or col.dim)
    end, hit = function() return target end }
end

function W.back(title, target)
    return { h = D.height(D.FONT_MEDIUM) + sz(20), draw = function(ui, x, y, w, hh, hover)
        D.rect(ui, x, y, w, hh - sz(8), hover == target and col.rowHover or col.row)
        D.art(ui, "left", x + sz(4), y + (hh - sz(8) - sz(20)) / 2, sz(20), sz(20), col.accent)
        D.text(ui, title, x + sz(30), y + (hh - sz(8) - D.height(D.FONT_MEDIUM)) / 2, col.text, D.FONT_MEDIUM)
    end, hit = function() return target end }
end

function W.swatches(label, tiles)
    local size, gap, left = sz(34), sz(6), sz(84)
    local per = 1
    return {
        measure = function(w)
            per = math.max(1, math.floor((w - left + gap) / (size + gap)))
            return math.ceil(#tiles / per) * (size + gap) + sz(6)
        end,
        draw = function(ui, x, y, _, _, hover)
            D.text(ui, label, x, y + (size - D.height(D.FONT_SMALL)) / 2, col.dim)
            for i, t in ipairs(tiles) do
                local tx, ty = x + left + ((i - 1) % per) * (size + gap), y + math.floor((i - 1) / per) * (size + gap)
                D.rect(ui, tx, ty, size, size, t.colour)
                if t.picked or hover == t then D.border(ui, tx - 2, ty - 2, size + 4, size + 4, t.picked and col.accent or col.text) end
            end
        end,
        hit = function(rx, ry)
            local i, j = math.floor((rx - left) / (size + gap)), math.floor(ry / (size + gap))
            if i < 0 or i >= per or (rx - left) - i * (size + gap) > size or ry - j * (size + gap) > size then return nil end
            return tiles[j * per + i + 1]
        end,
    }
end

function W.options(list, per)
    local h, tw = sz(56), 0
    return {
        measure = function(w)
            tw = math.floor((w - (per - 1) * GAP) / per)
            return math.ceil(#list / per) * (h + GAP) + sz(4)
        end,
        draw = function(ui, x, y, _, _, hover)
            for i, o in ipairs(list) do
                local tx, ty = x + ((i - 1) % per) * (tw + GAP), y + math.floor((i - 1) / per) * (h + GAP)
                D.rect(ui, tx, ty, tw, h, hover == o and col.rowHover or col.row)
                D.text(ui, D.fit(o.label, D.FONT_SMALL, tw - sz(20)), tx + sz(10), ty + sz(7), col.dim)
                D.text(ui, D.fit(o.value or "", D.FONT_SMALL, tw - sz(34)), tx + sz(10), ty + sz(9) + D.height(D.FONT_SMALL), col.text)
                D.art(ui, "right", tx + tw - sz(22), ty + (h - sz(16)) / 2, sz(16), sz(16), hover == o and col.accent or col.dim)
            end
        end,
        hit = function(rx, ry)
            local i, j = math.floor(rx / (tw + GAP)), math.floor(ry / (h + GAP))
            if i >= per then return nil end
            return list[j * per + i + 1]
        end,
    }
end

local function drawName(ui, label, x, y, w, h, c)
    local font = D.FONT_SMALL
    local lines = { label }
    if D.width(font, label) > w then
        lines = D.wrap(label, font, w)
        if #lines > 2 then lines = { lines[1], lines[2] .. " " .. lines[3] } end
    end
    local lh = #lines > 1 and D.height(font) - sz(1) or D.height(font)
    for i, l in ipairs(lines) do D.text(ui, D.fit(l, font, w), x, y + (h - #lines * lh) / 2 + (i - 1) * lh, c) end
end

function W.strips(columns, per)
    local h, gap, between = sz(44), sz(5), sz(18)
    local cw, tw
    return {
        measure = function(w)
            cw = math.floor((w - (#columns - 1) * between) / #columns)
            tw = math.floor((cw - (per - 1) * gap) / per)
            local most = 0
            for _, c in ipairs(columns) do most = math.max(most, math.ceil(#c.tiles / per)) end
            return most * (h + gap)
        end,
        draw = function(ui, x, y, _, _, hover)
            local top, bottom = y, math.huge
            if ui.clip then top, bottom = ui.clip.y, ui.clip.y + ui.clip.h end
            local mid = (h - D.height(D.FONT_SMALL)) / 2
            for c, column in ipairs(columns) do
                for i, t in ipairs(column.tiles) do
                    local tx = x + (c - 1) * (cw + between) + ((i - 1) % per) * (tw + gap)
                    local ty = y + math.floor((i - 1) / per) * (h + gap)
                    if ty + h >= top and ty <= bottom then
                        local on = t.picked and not column.plain
                        D.rect(ui, tx, ty, tw, h, on and col.select or (hover == t and col.rowHover or col.row))
                        D.rect(ui, tx, ty, 3, h, column.colour, on and 1 or 0.45)
                        D.texture(ui, t.tex, tx + sz(9), ty + (h - sz(32)) / 2, sz(32), sz(32), t.dim and 0.4 or 1)
                        local bw = t.badge and not column.plain and D.width(D.FONT_SMALL, t.badge) + sz(12) or 0
                        local c2 = t.dim and col.faint or ((t.picked or hover == t) and col.text or col.dim)
                        drawName(ui, t.label, tx + sz(48), ty, tw - bw - sz(54), h, c2)
                        if bw > 0 then D.textRight(ui, t.badge, tx + tw - sz(8), ty + mid, t.badgeColour or col.dim) end
                        if on then D.border(ui, tx, ty, tw, h, col.accent) end
                    end
                end
            end
        end,
        hit = function(rx, ry)
            local c = math.floor(rx / (cw + between))
            local lx = rx - c * (cw + between)
            local i, j = math.floor(lx / (tw + gap)), math.floor(ry / (h + gap))
            if not columns[c + 1] or i >= per or lx - i * (tw + gap) > tw or ry - j * (h + gap) > h then return nil end
            return columns[c + 1].tiles[j * per + i + 1]
        end,
    }
end

function W.segments(ui, x, y, w, h, level, after)
    local step = w / 10
    local top = math.max(level, after or level)
    for q = 0, 9 do
        local c, a = col.white, 0.08
        if q < level and q < (after or level) then c, a = col.good, 0.95
        elseif q < top then c, a = (after or level) > level and col.accent or col.bad, 0.95 end
        D.rect(ui, x + q * step, y, step - sz(3), h, c, a)
    end
end

function W.skills(list, per, change)
    local lh = D.height(D.FONT_SMALL) + sz(9)
    local cw = 0
    return {
        measure = function(w)
            cw = math.floor((w - (per - 1) * sz(18)) / per)
            return math.ceil(#list / per) * lh
        end,
        draw = function(ui, x, y)
            for i, s in ipairs(list) do
                local sx, sy = x + ((i - 1) % per) * (cw + sz(18)), y + math.floor((i - 1) / per) * lh
                local after = change and change(s.name) or s.level
                local lit = s.level > 0 or after ~= s.level
                local nw = math.min(sz(130), cw * 0.4)
                D.text(ui, D.fit(s.name, D.FONT_SMALL, nw - sz(8)), sx, sy, lit and col.text or col.faint)
                W.segments(ui, sx + nw, sy + sz(3), cw - nw - sz(28), sz(13), s.level, after)
                D.textRight(ui, tostring(after), sx + cw, sy, after > s.level and col.accent or after < s.level and col.bad or lit and col.text or col.faint)
            end
        end,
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
    local lines = t.label and tileLines(t.label, D.FONT_SMALL, w - sz(8))
    local labelH = lines and (D.height(D.FONT_SMALL) * (t.oneLine and #lines or 2) + sz(6)) or 0
    local ix, iy, iw, ih = x + sz(6), y + sz(6), w - sz(12), h - sz(12) - labelH
    local live = ui.liveTile and (t.live or t.face and t.tryOn and { kind = "try", id = t.key, apply = t.tryOn }) or nil
    local back = picked and col.select or (hot and col.rowHover or col.row)
    if live and ui:liveTile(live, ix, iy, iw, ih) then
        D.rect(ui, x, y + h - labelH - sz(6), w, labelH + sz(6), back)
    else
        D.rect(ui, x, y, w, h, back)
    end
    D.border(ui, x, y, w, h, picked and col.accent or (hot and col.dim or col.line))
    local alpha = t.dim and 0.35 or 1
    if t.colour then
        D.rect(ui, ix, iy, iw, ih, t.colour, alpha)
    end
    if t.face and not live then
        if t.backing then
            local fx, fy, fw, fh = D.faceFit(t.face, ix, iy, iw, ih)
            D.rect(ui, fx, fy, fw, fh, t.backing, alpha)
        end
        if not D.face(ui, t.face, ix, iy, iw, ih, alpha) then D.texture(ui, t.face, ix, iy, iw, ih, alpha) end
        for _, layer in ipairs(t.layers or {}) do D.face(ui, layer.tex, ix, iy, iw, ih, alpha, layer.tint) end
    elseif t.tex and not live then
        local s = math.min(iw, ih, sz(t.texSize or 48))
        D.texture(ui, t.tex, ix + (iw - s) / 2, iy + (ih - s) / 2, s, s, alpha)
    elseif t.big and not live then
        D.textCentre(ui, t.big, x + w / 2, iy + (ih - D.height(D.FONT_LARGE)) / 2, t.dim and col.faint or col.text, D.FONT_LARGE)
    end
    if t.label then
        local ly = y + h - labelH + sz(2)
        if not (live or t.face or t.tex or t.big or t.colour) then ly = y + (h - #lines * D.height(D.FONT_SMALL)) / 2 end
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

function W.grid(tiles, size, height, across)
    local per, tw
    local th = sz(height or size)
    size = sz(size)
    return {
        measure = function(w)
            per = across or math.max(1, math.floor((w + GAP) / (size + GAP)))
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
