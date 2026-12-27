require "RVFUI/Core"
require "RVFUI/Figure"
require "RVFUI/Protection"
require "RVFUI/Mannequin"
require "RVFUI/Sheet"
require "RVFUI/PartSheet"

local UI = RVFUI
local Sheet, PartSheet, Protection, Figure, Mannequin = UI.Sheet, UI.PartSheet, UI.Protection, UI.Figure, UI.Mannequin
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

local function drawThreats(ui, d, right, y, room)
    local h, x, threats, all = high(body()) + px(8), right, Protection.THREATS, 0
    for _, t in ipairs(threats) do all = all + wide(body(), t.title) + px(23) end
    local name = all <= room and "title" or "short"
    for k = #threats, 1, -1 do
        local t = threats[k]
        local on, w = t.id == d.threat.id, wide(body(), t[name]) + px(18)
        x = x - w
        local back = on and Sheet.BUTTON or Sheet.PANEL
        ui:drawRect(x, y, w, h, 1, back.r, back.g, back.b)
        ui:drawRectBorder(x, y, w, h, on and 0.9 or Sheet.over(ui, x, y, w, h) and 0.5 or 0.18, on and AMBER.r or 1, on and AMBER.g or 1, on and AMBER.b or 1)
        put(ui, t[name], x + px(9), y + px(4), on and AMBER or DIM)
        ui:hit("button", x, y, w, h, t.id)
        x = x - px(5)
    end
    return x
end

local function rowOf(d, g, chosen)
    local share, b = d.share[g.parts[1]], g.better
    return { part = g.parts[1], name = g.name, note = share and share .. (#g.parts > 1 and " each" or ""), right = percent(g.stop), share = g.stop, c = heat(g.stop), lit = holds(g, chosen),
        none = g.stop >= 1 and "As safe as it gets" or "Nothing better with you or near",
        offer = b and { item = b.item, text = (b.mine and "" or "Near you: ") .. b.name, gain = percent(g.stop) .. " to " .. percent(b.stop), label = "Wear", act = { wear = b.item } } }
end

local function drawWeakest(ui, d, groups, count, x, y, w, h, chosen)
    local top = Sheet.titled(ui, x, y, w, h, "")
    local room = drawThreats(ui, d, x + w - px(18), y + px(7), w - px(44) - wide(head(), "Weakest")) - x - px(26)
    put(ui, fit({ "Where you are weakest", "Weakest" }, room, head()), x + px(18), y + px(10), TEXT, head())
    local tx, step = x + px(18), PartSheet.offerHigh() + px(8)
    for i = 1, count do
        local gy = top + (i - 1) * step
        PartSheet.offer(ui, rowOf(d, groups[i], chosen), tx, gy, w - px(36))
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

-- The order in which the game lets a hit wear and tear them, which is not always how they sit on the body
local function place(count, i)
    if count == 1 then return "the only layer" end
    return i == 1 and "hit first" or i == count and "hit last" or "hit in between"
end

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
    local list = {}
    for i, it in ipairs(shown) do
        local marks, layer = marksOf(it), place(#shown + more, i)
        list[i] = { item = it.item, name = it.name, right = math.floor(it.value + 0.5) .. "%", c = it.hole and RED or AMBER, note = marks ~= "" and layer .. ", " .. marks or layer, noteColour = it.hole and RED or DIM }
    end
    local ty = PartSheet.layers(ui, list, more, tx, top, right, y + h - px(8) - medium - small)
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

local function drawCosts(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "What your gear costs you")
    local list = {}
    for _, hole in ipairs(d.holes) do
        list[#list + 1] = { text = "Hole in " .. hole.name .. " at " .. Protection.listNames(Figure.partNames(hole.parts, "both ")) .. ": no protection or warmth there. Patch it.", c = RED }
    end
    for _, cost in ipairs(d.costs) do list[#list + 1] = { text = cost.text, c = cost.c == UI.Theme.color.good and GREEN or cost.c == UI.Theme.color.warn and RED or AMBER } end
    PartSheet.notes(ui, list, x + px(18), top, w - px(36), y + h - px(10))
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
    local function firstHeight(n) return Sheet.titleHigh() + n * (PartSheet.offerHigh() + px(8)) + px(8) end
    while count > 1 and firstHeight(count) + gap + everyHeight(high(head()) + px(12)) > h do count = count - 1 end
    local first = firstHeight(count)
    local left = math.floor((w - gap) * 0.49)
    local top = Sheet.titleHigh()
    for i = math.min(count, 2), 1, -1 do
        local g = groups[i]
        local bx, by = Mannequin.centre(f, g.parts[1])
        Sheet.join(ui, bx, by, x, top + (i - 1) * (PartSheet.offerHigh() + px(8)) + px(8) + high(head()) / 2, heat(g.stop))
        Sheet.dot(ui, bx, by, heat(g.stop))
    end
    drawWeakest(ui, d, groups, count, x, 0, left, first, chosen)
    drawPart(ui, d, chosen, x + left + gap, 0, w - left - gap, first)
    local y = first + gap
    local tall = math.min(h - y, everyHeight(px(52)))
    local every = math.floor((w - gap) * 0.68)
    PartSheet.every(ui, x, y, every, tall, "how many of the hits it takes are stopped", chosen, function(i)
        local stop = d.parts[i].stop
        return stop, percent(stop), heat(stop)
    end)
    drawCosts(ui, d, x + every + gap, y, w - every - gap, tall)
end

function Board.act(ui, data)
    if data.wear and not UI.Health.busy(ui.player) then
        ISInventoryPaneContextMenu.onWearItems({ data.wear }, ui.player:getPlayerNum())
        ui.state.searchAt = 0
    end
end

return Board
