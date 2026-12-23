require "RVFUI/Core"
require "RVFUI/Figure"
require "RVFUI/Protection"
require "RVFUI/Mannequin"
require "RVFUI/Sheet"

local UI = RVFUI
local Sheet, Protection, Figure, Mannequin = UI.Sheet, UI.Protection, UI.Figure, UI.Mannequin
if UI.ProtectionBoard then return end

local Board = {}
UI.ProtectionBoard = Board

local TEXT, DIM, OFF = Sheet.TEXT, Sheet.DIM, Sheet.OFF
local RED, AMBER, GREEN, BLUE = Sheet.RED, Sheet.AMBER, Sheet.GREEN, Sheet.BLUE
local px, high, wide, body, head = Sheet.px, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit = Sheet.put, Sheet.putRight, Sheet.fit

local GAP = 18
local WEAKEST, LAYERS = 5, 3
local CRAWLER_SHARE = 0.15
local HIT = { bite = "bites", scratch = "scratches", bullet = "bullets" }
local ONE = { bite = "bite", scratch = "scratch", bullet = "bullet" }

local function heat(stop)
    local v = (stop - 0.2) / 0.7
    return v < 0.5 and Figure.mix(RED, AMBER, v * 2) or Figure.mix(AMBER, GREEN, v * 2 - 1)
end

local percent = Protection.percent
local function capital(text) return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2) end

local STAT_NAMES = { "from the front", "from behind", "from a crawler" }

function Board.strip(d)
    local list, b, hit = {}, d.burden, capital(ONE[d.threat.id])
    for i, s in ipairs(d.stats) do
        local zombie = d.threat.zombie and STAT_NAMES[i]
        list[#list + 1] = { zombie and hit .. " " .. zombie or s.text, percent(s.value), "stopped", s.value, heat(s.value), s.value < 0.3 }
    end
    local function cost(name, value) list[#list + 1] = { name, "x " .. string.format("%.2f", value), value < 0.995 and "your gear" or "", value, value < 0.995 and AMBER or GREEN } end
    cost("Swing speed", b.swing)
    if #list < 6 then cost("Sight", b.sight) end
    if #list < 6 then cost("Hearing", b.hearing) end
    if #list < 6 then list[#list + 1] = { "Discomfort", math.floor(b.discomfort * 100 + 0.5) .. " / 100", "", b.discomfort, b.discomfort > 0.3 and AMBER or GREEN } end
    return list
end

local function oddsOf(d, i)
    if not d.front then return 1 / Figure.PARTS end
    return d.front[i] * (1 - CRAWLER_SHARE) + d.crawler[i] * CRAWLER_SHARE
end

-- Left and right together when they are as well covered, the most dangerous gap first
function Board.weakest(d)
    local groups, done = {}, {}
    for order, i in ipairs(Figure.TOP_DOWN) do
        local other = Figure.PARTNER[i]
        if not done[i] then
            local parts = { i }
            if other and d.parts[other].stop == d.parts[i].stop then parts[2], done[other] = other, true end
            local share = 0
            for _, k in ipairs(parts) do share = share + oddsOf(d, k) end
            local stop = d.parts[i].stop
            groups[#groups + 1] = { parts = parts, stop = stop, risk = share * (1 - stop), order = order, name = capital(Figure.partNames(parts, "both ")[1]), better = d.better and d.better[i] }
        end
    end
    table.sort(groups, function(a, b)
        if a.risk ~= b.risk then return a.risk > b.risk end
        return a.order < b.order
    end)
    return groups
end

local function holds(group, part)
    for _, i in ipairs(group.parts) do if i == part then return true end end
    return false
end

local function drawThreats(ui, d, right, y)
    local h, x = high(body()) + px(8), right
    local threats = Protection.THREATS
    for k = #threats, 1, -1 do
        local t = threats[k]
        local on, w = t.id == d.threat.id, wide(body(), t.title) + px(18)
        x = x - w
        local back = on and Sheet.BUTTON or Sheet.PANEL
        ui:drawRect(x, y, w, h, 1, back.r, back.g, back.b)
        ui:drawRectBorder(x, y, w, h, on and 0.9 or Sheet.over(ui, x, y, w, h) and 0.5 or 0.18, on and AMBER.r or 1, on and AMBER.g or 1, on and AMBER.b or 1)
        put(ui, t.title, x + px(9), y + px(4), on and AMBER or DIM)
        ui:hit("button", x, y, w, h, t.id)
        x = x - px(5)
    end
end

local function groupHeight() return px(8) + high(head()) + px(6) + px(5) + px(6) + high(head()) + px(6) + px(8) end

local function drawGroup(ui, d, g, x, y, w, chosen)
    local h, c, medium, small = groupHeight(), heat(g.stop), high(head()), high(body())
    local lit = holds(g, chosen)
    ui:drawRect(x, y, w, h, lit and 0.09 or 0.05, 1, 1, 1)
    ui:drawRect(x, y, px(3), h, 1, c.r, c.g, c.b)
    ui:hit("row", x, y, w, h, g.parts[1])
    local tx, right = x + px(16), x + w - px(12)
    put(ui, g.name, tx, y + px(8), TEXT, head())
    local share = d.share[g.parts[1]]
    if share then put(ui, share .. (#g.parts > 1 and " each" or ""), tx + wide(head(), g.name) + px(14), y + px(8) + medium - small - px(2), DIM) end
    putRight(ui, percent(g.stop), right, y + px(8), c, head())
    local by = y + px(8) + medium + px(6)
    Sheet.bar(ui, tx, by, right - tx, px(5), g.stop, c)
    by = by + px(11)
    local b = g.better
    if not b then
        put(ui, g.stop >= 1 and "As safe as it gets" or "Nothing better with you or near", tx, by + (medium + px(6) - small) / 2, OFF)
        return
    end
    local size = medium + px(8)
    ui:drawItemIcon(b.item, tx, by - px(1), 1, size, size)
    local bw = wide(head(), "Wear") + px(24)
    if UI.Health.busy(ui.player) then
        ui:drawRectBorder(right - bw, by, bw, medium + px(6), 0.25, OFF.r, OFF.g, OFF.b)
        put(ui, "Wear", right - bw + px(12), by + px(3), OFF, head())
    else
        Sheet.button(ui, "Wear", right - bw, by, bw, "act", { wear = b.item })
    end
    local gain = percent(g.stop) .. " to " .. percent(b.stop)
    local room = right - bw - px(10) - (tx + size + px(8))
    local ty = by + (medium + px(6) - small) / 2
    local name = fit((b.mine and "" or "Near you: ") .. b.name, room - wide(body(), gain) - px(10))
    put(ui, name, tx + size + px(8), ty, TEXT)
    put(ui, gain, tx + size + px(8) + wide(body(), name) + px(10), ty, GREEN)
end

local function drawWeakest(ui, d, groups, count, x, y, w, h, chosen)
    local top = Sheet.titled(ui, x, y, w, h, "Where you are weakest")
    drawThreats(ui, d, x + w - px(18), y + px(7))
    local tx, step = x + px(18), groupHeight() + px(8)
    for i = 1, count do
        local gy = top + (i - 1) * step
        drawGroup(ui, d, groups[i], tx, gy, w - px(36), chosen)
    end
    return top
end

local function marksOf(it)
    local marks = {}
    if it.hole then marks[#marks + 1] = "hole here" end
    if it.patched then marks[#marks + 1] = "patched" end
    if it.broken then marks[#marks + 1] = "broken" end
    if not it.canTear then marks[#marks + 1] = "can't tear" end
    return table.concat(marks, ", ")
end

local SQUARES, ACROSS = 100, 25

local function drawPart(ui, d, index, x, y, w, h)
    local p, zombie = d.parts[index], d.threat.zombie
    local top = Sheet.titled(ui, x, y, w, h, Figure.partName(index), d.share[index])
    local tx, right, small, medium = x + px(18), x + w - px(18), high(body()), high(head())
    local shown, more = {}, 0
    for _, it in ipairs(p.items) do
        if not it.hidden or it.value > 0 then
            if #shown < LAYERS then shown[#shown + 1] = it else more = more + 1 end
        end
    end
    local tall, ty = medium + small + px(10), top
    for i, it in ipairs(shown) do
        ui:drawRect(tx, ty, right - tx, tall, 0.05, 1, 1, 1)
        ui:drawItemIcon(it.item, tx + px(8), ty + px(4), 1, tall - px(8), tall - px(8))
        local ix = tx + tall + px(10)
        local value = math.floor(it.value + 0.5) .. "%"
        put(ui, fit(it.name, right - px(12) - wide(head(), value) - px(10) - ix, head()), ix, ty + px(5), TEXT, head())
        putRight(ui, value, right - px(12), ty + px(5), it.hole and RED or AMBER, head())
        local marks = marksOf(it)
        local layer = i == 1 and (#shown == 1 and "the only layer" or "outside") or i == #shown and more == 0 and "next to the skin" or "in between"
        put(ui, marks ~= "" and layer .. ", " .. marks or layer, ix, ty + px(5) + medium, it.hole and RED or DIM)
        ty = ty + tall + px(6)
    end
    if #shown == 0 then
        put(ui, "Nothing covers it", tx, ty, RED, head())
        ty = ty + medium + px(6)
    elseif more > 0 then
        put(ui, "and " .. more .. " more", tx, ty, DIM)
        ty = ty + small + px(4)
    end
    local rows, gap = SQUARES / ACROSS, px(4)
    local cell = math.floor((right - tx + gap) / ACROSS)
    local tallCell = math.min(cell - gap, math.floor((y + h - px(14) - ty - small * 2 - medium - px(14)) / rows) - gap)
    local stopped = math.floor(p.stop * SQUARES + 0.5)
    if tallCell >= px(6) then
        ty = ty + px(4)
        put(ui, "Of 100 " .. HIT[d.threat.id] .. " to this part", tx, ty, DIM)
        ty = ty + small + px(4)
        for i = 0, SQUARES - 1 do
            local c = i < stopped and GREEN or RED
            ui:drawRect(tx + UI.floorMod(i, ACROSS) * cell, ty + math.floor(i / ACROSS) * (tallCell + gap), cell - gap, tallCell, 0.9, c.r, c.g, c.b)
        end
        ty = ty + rows * (tallCell + gap) + px(2)
    end
    put(ui, stopped .. " stopped, " .. (SQUARES - stopped) .. " get through", tx, ty, TEXT, head())
    ty = ty + medium
    if zombie and #shown > 0 then
        local target, chance = Protection.tearTarget(p.items)
        local note = not target and "No whole layer left here to tear." or not target.canTear and target.name .. " can't tear, but it can wear down."
            or "A stopped " .. zombie .. " tears " .. target.name .. " " .. percent(chance) .. " of the time."
        put(ui, fit(note, right - tx), tx, ty, DIM)
    end
end

local COLUMNS = 3

local function drawEvery(ui, d, x, y, w, h, chosen)
    local top = Sheet.titled(ui, x, y, w, h, "Every part", w > px(700) and "how many of the hits it takes are stopped" or nil)
    local tx, tw, medium = x + px(18), w - px(36), high(head())
    local rows = math.ceil(#Figure.TOP_DOWN / COLUMNS)
    local cw, step = math.floor((tw - px(24) * (COLUMNS - 1)) / COLUMNS), math.min(px(52), math.floor((y + h - px(8) - top) / rows))
    for n, i in ipairs(Figure.TOP_DOWN) do
        local cx, cy = tx + math.floor((n - 1) / rows) * (cw + px(24)), top + UI.floorMod(n - 1, rows) * step
        local stop = d.parts[i].stop
        local c = heat(stop)
        if i == chosen or Sheet.over(ui, cx, cy, cw, step) then ui:drawRect(cx - px(6), cy - px(2), cw + px(12), step - px(2), 0.07, 1, 1, 1) end
        local value = percent(stop)
        put(ui, fit(Figure.partName(i), cw - wide(head(), value) - px(8), head()), cx, cy, TEXT, head())
        putRight(ui, value, cx + cw, cy, c, head())
        Sheet.bar(ui, cx, cy + medium + px(3), cw, px(5), stop, c)
        ui:hit("row", cx - px(6), cy - px(2), cw + px(12), step, i)
    end
end

local function drawCosts(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "What your gear costs you")
    local tx, tw, small, floor = x + px(18), w - px(36), high(body()), y + h - px(10)
    local list = {}
    for _, hole in ipairs(d.holes) do
        list[#list + 1] = { text = "Hole in " .. hole.name .. " at " .. Protection.listNames(Figure.partNames(hole.parts, "both ")) .. ": no protection or warmth there. Patch it.", c = RED }
    end
    for _, cost in ipairs(d.costs) do list[#list + 1] = { text = cost.text, c = cost.c == UI.Theme.color.good and GREEN or cost.c == UI.Theme.color.warn and RED or AMBER } end
    local ty = top
    for _, l in ipairs(list) do
        local lines = UI.PartPage.wrap(l.text, tw - px(12), body())
        if ty + #lines * small > floor then break end
        ui:drawRect(tx, ty + px(2), px(3), #lines * small - px(4), 1, l.c.r, l.c.g, l.c.b)
        for _, line in ipairs(lines) do
            put(ui, line, tx + px(12), ty, TEXT)
            ty = ty + small
        end
        ty = ty + px(8)
    end
end

local MIN_EVERY = 6

local function everyHeight(step) return Sheet.titleHigh() + MIN_EVERY * step + px(8) end

function Board.draw(ui, d)
    local gap, h = px(GAP), ui.height
    local figure = math.min(math.floor(ui.width * 0.3), math.floor(h * 0.56))
    local f = Sheet.stand(ui, 0, 0, figure, h)
    ui.mannequin = f
    local groups = Board.weakest(d)
    local under = Mannequin.partAt(f, ui:getMouseX(), ui:getMouseY())
    local over = ui:rowUnder(ui:getMouseX(), ui:getMouseY())
    local chosen = under or over or ui.state.part or groups[1].parts[1]
    local looks = {}
    for i = 0, Figure.PARTS - 1 do looks[i] = { c = heat(d.parts[i].stop), a = 0.8 } end
    Mannequin.draw(ui, f, looks, chosen)
    ui:hit("figure", f.x, f.y, f.w, f.h)
    local x = figure + px(30)
    local w = ui.width - x
    local count = WEAKEST
    local function firstHeight(n) return Sheet.titleHigh() + n * (groupHeight() + px(8)) + px(8) end
    while count > 1 and firstHeight(count) + gap + everyHeight(high(head()) + px(12)) > h do count = count - 1 end
    local first = firstHeight(count)
    local left = math.floor((w - gap) * 0.49)
    local top = Sheet.titleHigh()
    for i = math.min(count, 2), 1, -1 do
        local g = groups[i]
        local bx, by = Mannequin.centre(f, g.parts[1])
        Sheet.join(ui, bx, by, x, top + (i - 1) * (groupHeight() + px(8)) + px(8) + high(head()) / 2, heat(g.stop))
        Sheet.dot(ui, bx, by, heat(g.stop))
    end
    drawWeakest(ui, d, groups, count, x, 0, left, first, chosen)
    drawPart(ui, d, chosen, x + left + gap, 0, w - left - gap, first)
    local y = first + gap
    local tall = math.min(h - y, everyHeight(px(52)))
    local every = math.floor((w - gap) * 0.68)
    drawEvery(ui, d, x, y, every, tall, chosen)
    drawCosts(ui, d, x + every + gap, y, w - every - gap, tall)
end

function Board.act(ui, data)
    if data.wear and not UI.Health.busy(ui.player) then
        ISInventoryPaneContextMenu.onWearItems({ data.wear }, ui.player:getPlayerNum())
        ui.state.searchAt = 0
    end
end

return Board
