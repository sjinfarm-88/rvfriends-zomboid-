require "RVFUI/Core"
require "RVFUI/Figure"
require "RVFUI/Sheet"

local UI = RVFUI
local Sheet, Figure = UI.Sheet, UI.Figure
if UI.PartSheet then return end

-- Rows about parts of the body, for the Health pages that have a body
local PartSheet = {}
UI.PartSheet = PartSheet

local TEXT, DIM, OFF, GREEN = Sheet.TEXT, Sheet.DIM, Sheet.OFF, Sheet.GREEN
local px, high, wide, body, head = Sheet.px, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit = Sheet.put, Sheet.putRight, Sheet.fit

local COLUMNS = 3

function PartSheet.offerHigh() return px(8) + high(head()) + px(6) + px(5) + px(6) + high(head()) + px(6) + px(8) end

-- A part with its bar, and under it what would make it better with a button. row: part, name, note, right, share, c, lit, offer { item, text, gain, label, act }, none
function PartSheet.offer(ui, row, x, y, w)
    local h, c, medium, small = PartSheet.offerHigh(), row.c, high(head()), high(body())
    ui:drawRect(x, y, w, h, row.lit and 0.09 or 0.05, 1, 1, 1)
    ui:drawRect(x, y, px(3), h, 1, c.r, c.g, c.b)
    if row.part then ui:hit("row", x, y, w, h, row.part) end
    local tx, right = x + px(16), x + w - px(12)
    local room = right - tx - wide(head(), row.right) - px(12)
    local name = fit(row.name, room, head())
    put(ui, name, tx, y + px(8), TEXT, head())
    local after = tx + wide(head(), name) + px(14)
    if row.note then put(ui, fit(row.note, tx + room - after), after, y + px(8) + medium - small - px(2), DIM) end
    putRight(ui, row.right, right, y + px(8), c, head())
    local by = y + px(8) + medium + px(6)
    Sheet.bar(ui, tx, by, right - tx, px(5), row.share, c)
    by = by + px(11)
    local ty, o = by + (medium + px(6) - small) / 2, row.offer
    if not o then
        put(ui, fit(row.none, right - tx), tx, ty, OFF)
        return
    end
    local size, bw = medium + px(8), wide(head(), o.label) + px(24)
    if o.item then ui:drawItemIcon(o.item, tx, by - px(1), 1, size, size) else size = -px(8) end
    if not o.act.page and UI.Health.busy(ui.player) then
        ui:drawRectBorder(right - bw, by, bw, medium + px(6), 0.25, OFF.r, OFF.g, OFF.b)
        put(ui, o.label, right - bw + px(12), by + px(3), OFF, head())
    else
        Sheet.button(ui, o.label, right - bw, by, bw, "act", o.act)
    end
    local ix = tx + size + px(8)
    local text = fit(o.text, right - bw - px(10) - ix - wide(body(), o.gain) - px(10))
    put(ui, text, ix, ty, TEXT)
    put(ui, o.gain, ix + wide(body(), text) + px(10), ty, GREEN)
end

-- What lies over a part. list: item, name, right, c, note, noteColour. Returns where the next line goes
function PartSheet.layers(ui, list, more, x, y, right, floor)
    local small, medium = high(body()), high(head())
    local tall = medium + small + px(10)
    local all, shown = #list + more, #list
    local function bottom(n) return y + n * (tall + px(6)) + (all > n and small or -px(6)) end
    while shown > 0 and bottom(shown) > floor do shown = shown - 1 end
    more = all - shown
    for i = 1, shown do
        local it = list[i]
        ui:drawRect(x, y, right - x, tall, 0.05, 1, 1, 1)
        ui:drawItemIcon(it.item, x + px(8), y + px(4), 1, tall - px(8), tall - px(8))
        local ix = x + tall + px(10)
        put(ui, fit(it.name, right - px(12) - wide(head(), it.right) - px(10) - ix, head()), ix, y + px(5), TEXT, head())
        putRight(ui, it.right, right - px(12), y + px(5), it.c, head())
        put(ui, fit(it.note, right - px(12) - ix), ix, y + px(5) + medium, it.noteColour or DIM)
        y = y + tall + px(6)
    end
    if #list == 0 then
        put(ui, "Nothing covers it", x, y, Sheet.RED, head())
        return y + medium + px(6)
    end
    if more == 0 then return y end
    local rest = "and " .. more .. " more"
    if shown == 0 then
        local names = {}
        for i, it in ipairs(list) do names[i] = it.name end
        rest = fit(table.concat(names, ", "), right - x)
    end
    put(ui, rest, x, y, DIM)
    return y + small + px(4)
end

function PartSheet.every(ui, x, y, w, h, remark, chosen, valueOf)
    local top = Sheet.titled(ui, x, y, w, h, "Every part", w > px(700) and remark or nil)
    local tx, tw, medium = x + px(18), w - px(36), high(head())
    local rows = math.ceil(#Figure.TOP_DOWN / COLUMNS)
    local cw, step = math.floor((tw - px(24) * (COLUMNS - 1)) / COLUMNS), math.min(px(52), math.floor((y + h - px(8) - top) / rows))
    for n, i in ipairs(Figure.TOP_DOWN) do
        local cx, cy = tx + math.floor((n - 1) / rows) * (cw + px(24)), top + UI.floorMod(n - 1, rows) * step
        local share, right, c = valueOf(i)
        if i == chosen or Sheet.over(ui, cx, cy, cw, step) then ui:drawRect(cx - px(6), cy - px(2), cw + px(12), step - px(2), 0.07, 1, 1, 1) end
        put(ui, fit(Figure.partName(i), cw - wide(head(), right) - px(8), head()), cx, cy, TEXT, head())
        putRight(ui, right, cx + cw, cy, c, head())
        Sheet.bar(ui, cx, cy + medium + px(3), cw, px(5), share, c)
        ui:hit("row", cx - px(6), cy - px(2), cw + px(12), step, i)
    end
end

-- Lines of text with a coloured edge, as many as fit
function PartSheet.notes(ui, list, x, y, w, floor)
    local small = high(body())
    for _, l in ipairs(list) do
        local lines = UI.PartPage.wrap(l.text, w - px(12), body())
        if y + #lines * small > floor then break end
        ui:drawRect(x, y + px(2), px(3), #lines * small - px(4), 1, l.c.r, l.c.g, l.c.b)
        for _, line in ipairs(lines) do
            put(ui, line, x + px(12), y, TEXT)
            y = y + small
        end
        y = y + px(8)
    end
    return y
end

return PartSheet
