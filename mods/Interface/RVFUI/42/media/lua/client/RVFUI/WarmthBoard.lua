require "RVFUI/Core"
require "RVFUI/Figure"
require "RVFUI/Protection"
require "RVFUI/Warmth"
require "RVFUI/Mannequin"
require "RVFUI/Sheet"
require "RVFUI/PartSheet"

local UI = RVFUI
local Sheet, PartSheet, Warmth, Figure, Mannequin = UI.Sheet, UI.PartSheet, UI.Warmth, UI.Figure, UI.Mannequin
if UI.WarmthBoard then return end

local Board = {}
UI.WarmthBoard = Board

local TEXT, DIM = Sheet.TEXT, Sheet.DIM
local RED, AMBER, GREEN, BLUE = Sheet.RED, Sheet.AMBER, Sheet.GREEN, Sheet.BLUE
local px, high, wide, body, head = Sheet.px, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit = Sheet.put, Sheet.putRight, Sheet.fit

local GAP = 18
local MOST_ROWS, LAYERS = 5, 3
local WARM_ENOUGH = 0.6
local COMFORT, FREEZING = 33, 20
local LOW, HIGHEST = 24, 42
local SCALE = { 25, 30, 35, 36.5, 37.5, 39, 40, 41 }
local ICE, PALE = { r = 0.26, g = 0.42, b = 0.86 }, { r = 0.56, g = 0.74, b = 0.90 }

local percent = UI.Protection.percent
local function capital(text) return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2) end

local function heat(v)
    v = math.max(0, math.min(1, v / WARM_ENOUGH))
    return v < 0.5 and Figure.mix(ICE, PALE, v * 2) or Figure.mix(PALE, GREEN, v * 2 - 1)
end

-- Blue where the cold gets in, red where the heat stays in when you are too hot
local function look(d, v)
    if d.hot == 0 then return heat(v) end
    v = math.max(0, math.min(1, v / WARM_ENOUGH))
    return v < 0.5 and Figure.mix(GREEN, AMBER, v * 2) or Figure.mix(AMBER, RED, v * 2 - 1)
end

local function warmthOf(d, i) return d.nodes[i] and d.nodes[i].warmth or d.warm.worn[i] or 0 end

local function stateColour(d)
    local level = math.max(d.cold, d.hot)
    if level == 0 then return GREEN end
    return level >= 3 and RED or d.hot > 0 and AMBER or BLUE
end

local function way(d)
    if d.model == "game" then return Warmth.trend(d.thermal) or "" end
    local rate = d.coreRate
    if not rate then return "" end
    return math.abs(rate) < Warmth.STEADY_PER_HOUR and "steady" or rate > 0 and "rising" or "falling"
end

local function around(d)
    local where = d.vehicle and "in the vehicle" or d.indoors and "indoors" or "outside"
    local value = d.model == "game" and d.feels or d.rt and d.rt.air
    if not value then return { "Air around you", "not known", "", 0, DIM } end
    return { d.model == "game" and "It feels like" or "Air around you", Warmth.temp(value), where, (value + 20) / 60, value < 5 and ICE or value < 15 and BLUE or value > 30 and AMBER or GREEN }
end

local function losing(d)
    if d.rt then
        local v = d.rt.cooling
        return { "Heat you lose", percent(v), "of bare skin", v, v < 0.5 and GREEN or v < 0.8 and AMBER or RED, v >= 0.8 }
    end
    local coldest
    for i = 0, Figure.PARTS - 1 do
        local n = d.nodes[i]
        if n and (not coldest or n.skin < d.nodes[coldest].skin) then coldest = i end
    end
    if not coldest then return { "Coldest skin", "not known", "", 0, DIM } end
    local skin = d.nodes[coldest].skin
    return { "Coldest skin", Warmth.temp(skin), string.lower(Figure.partName(coldest)), (skin - FREEZING) / (COMFORT - FREEZING), skin < COMFORT and BLUE or GREEN }
end

function Board.strip(d)
    local level = math.max(d.cold, d.hot)
    local _, wet = Warmth.averages(d)
    local pace = Warmth.MOVE[level] or 1
    local coldNote = Warmth.rising(d) and "rising" or d.catchRate and d.catchRate >= Warmth.METER_STEADY_PER_HOUR and "rising" or ""
    return {
        { "Core temperature", Warmth.temp(d.core), way(d), (d.core - LOW) / (HIGHEST - LOW), stateColour(d), level >= 3 },
        around(d), losing(d),
        wet and { "Wet skin", percent(wet), wet > 0.5 and "soaked" or wet > 0.1 and "damp" or "dry", wet, wet > 0.1 and BLUE or GREEN } or { "Wet skin", "not known", "", 0, DIM },
        d.hasCold and { "Catching a cold", "you have one", "", 1, RED, true } or { "Catching a cold", math.floor(d.catch + 0.5) .. " / 100", coldNote, d.catch / 100, (coldNote ~= "" or d.catch >= 50) and AMBER or GREEN },
        { "Walking speed", "x " .. string.format("%.2f", pace), pace < 1 and (d.hot > d.cold and "too hot" or "too cold") or "", pace, pace < 0.5 and RED or pace < 1 and AMBER or GREEN, pace < 0.5 },
    }
end

-- Left and right together when they are as warm, what makes you coldest first
function Board.thinnest(d)
    local groups, done = {}, {}
    for order, i in ipairs(Figure.TOP_DOWN) do
        local other = Figure.PARTNER[i]
        if not done[i] then
            local parts, warmth, risk = { i }, warmthOf(d, i), d.riskShare[i] or 0
            if other and math.abs(warmthOf(d, other) - warmth) < 0.005 then
                parts[2], done[other], risk = other, true, risk + (d.riskShare[other] or 0)
            end
            local better = d.warm.better[i]
            if better and better.warmth <= warmth then better = nil end
            groups[#groups + 1] = { parts = parts, warmth = warmth, risk = risk, order = order, name = capital(Figure.partNames(parts, "both ")[1]), better = better, bare = #d.covered[i] == 0 }
        end
    end
    table.sort(groups, function(a, b)
        if a.risk ~= b.risk then return a.risk > b.risk end
        if a.warmth ~= b.warmth then return a.warmth < b.warmth end
        return a.order < b.order
    end)
    return groups
end

local function thinRow(d, g, chosen)
    local b, lit = g.better, g.parts[1] == chosen or g.parts[2] == chosen
    local note = g.risk >= 0.01 and Warmth.shareText(g.risk) or g.bare and "bare" or nil
    return { part = g.parts[1], name = g.name, note = note, right = percent(g.warmth), share = g.warmth, c = heat(g.warmth), lit = lit,
        none = g.warmth >= 0.995 and "As warm as clothes can make it" or "Nothing warmer with you or near",
        offer = b and { item = b.item, text = (b.mine and "" or "Near you: ") .. b.name, gain = percent(g.warmth) .. " to " .. percent(b.warmth), label = "Wear", act = { wear = b.item } } }
end

local function drawRows(ui, d, rows, count, x, y, w, h)
    local hot = d.hot > 0
    local top = Sheet.titled(ui, x, y, w, h, hot and "What keeps you warm" or "Where your clothes are thinnest", hot and { "take the warmest off first", "warmest first" } or { "warmth, of the most a part can get", "of the most possible", "" })
    if #rows == 0 then put(ui, "You wear nothing warm", x + px(18), top, GREEN, head()) end
    for i = 1, math.min(count, #rows) do PartSheet.offer(ui, rows[i], x + px(18), top + (i - 1) * (PartSheet.offerHigh() + px(8)), w - px(36)) end
end

local function pieceRow(piece)
    return { name = piece.name, right = percent(piece.warmth), share = piece.warmth, c = AMBER, none = "",
        offer = { item = piece.item, text = capital(UI.Protection.listNames(Figure.partNames(piece.parts, "both "))), gain = "", label = "Take off", act = { off = piece.item } } }
end

local function drawCore(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "Core temperature", Warmth.band(d.core).text)
    local tx, tw, small, c = x + px(18), w - px(36), high(body()), stateColour(d)
    local value = Warmth.temp(d.core)
    put(ui, value, tx, top, c, head())
    local after = tx + wide(head(), value) + px(16)
    local trend = d.model == "game" and Warmth.trend(d.thermal) or Warmth.measuredTrend(d.coreRate) or "measuring how fast it changes"
    put(ui, fit(capital(trend), x + w - px(18) - after), after, top + high(head()) - small - px(2), c)
    local by, span = top + high(head()) + px(12), HIGHEST - LOW
    local function at(v) return tx + math.floor((math.max(LOW, math.min(HIGHEST, v)) - LOW) / span * tw + 0.5) end
    for _, b in ipairs(Warmth.BANDS) do
        local bx = at(b.from)
        ui:drawRect(bx, by, math.max(0, at(b.to) - bx - 2), px(14), 0.8, b.c.r, b.c.g, b.c.b)
    end
    ui:drawRect(math.min(at(d.core), tx + tw - px(3)), by - px(5), px(3), px(24), 1, 1, 1, 1)
    local ty, used = by + px(14) + px(8), -1
    for _, v in ipairs(SCALE) do
        local label = Warmth.temp(v)
        local lx = at(v) - wide(body(), label) / 2
        if lx > used and lx + wide(body(), label) <= tx + tw then
            put(ui, label, lx, ty, DIM)
            used = lx + wide(body(), label) + px(8)
        end
    end
    local ahead = Warmth.aheadText(d)
    put(ui, fit(ahead or d.cold > 0 and not string.find(way(d), "falling", 1, true) and "Not getting colder right now." or "Cold starts below " .. Warmth.temp(36.5) .. ", heat above " .. Warmth.temp(37.5) .. ".", tw), tx, ty + small + px(8), ahead and AMBER or DIM)
end

local function coreHeight() return Sheet.titleHigh() + high(head()) + px(12) + px(14) + px(8) + high(body()) * 2 + px(8) + px(16) end

local OF_THEME = { good = GREEN, warn = RED, accent = AMBER }
local function ours(c)
    for name, colour in pairs(OF_THEME) do if c == UI.Theme.color[name] then return colour end end
    return DIM
end

local function drawAdvice(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "What it does, and what helps")
    local list = {}
    if d.thermal or d.model ~= "game" then for _, tip in ipairs(Warmth.tips(d)) do list[#list + 1] = { text = tip.text, c = ours(tip.c) } end end
    for _, cost in ipairs(Warmth.costs(d)) do
        if #list == 0 or cost.c ~= UI.Theme.color.good then list[#list + 1] = { text = cost.text, c = ours(cost.c) } end
    end
    PartSheet.notes(ui, list, x + px(18), top, w - px(36), y + h - px(6))
end

local function drawPart(ui, d, index, x, y, w, h)
    local n, share = d.nodes[index], d.riskShare[index]
    local top = Sheet.titled(ui, x, y, w, h, Figure.partName(index), share and Warmth.shareText(share) or nil)
    local tx, right, small, medium = x + px(18), x + w - px(18), high(body()), high(head())
    local tw, third = right - tx, math.floor((right - tx - px(12)) / 3)
    local cells = { { percent(warmthOf(d, index)), "warmth" }, { n and percent(n.wind) or "?", "wind kept out" }, { n and percent(math.max(n.bodyWet, n.clothWet)) or "?", "wet" } }
    if n and d.model == "game" then cells[3] = n.bodyWet <= 0.01 and { Warmth.temp(n.skin), "skin" } or cells[3] end
    for i, cell in ipairs(cells) do
        local cx = tx + (i - 1) * (third + px(6))
        ui:drawRect(cx, top, third, medium + small + px(8), 0.05, 1, 1, 1)
        put(ui, cell[1], cx + px(10), top + px(3), i == 1 and look(d, warmthOf(d, index)) or TEXT, head())
        put(ui, cell[2], cx + px(10), top + px(3) + medium, DIM)
    end
    top = top + medium + small + px(16)
    local shown, more, list = {}, 0, {}
    for _, it in ipairs(d.covered[index]) do
        if #shown < LAYERS then shown[#shown + 1] = it else more = more + 1 end
    end
    for i, it in ipairs(shown) do
        local note = it.hole and "hole: no warmth here" or it.wet > 0.05 and percent(it.wet) .. " wet" or "whole and dry"
        list[i] = { item = it.item, name = it.name, right = it.hole and "0" or "+" .. math.floor(it.warmth * 100 + 0.5), c = it.hole and RED or AMBER, note = note, noteColour = it.hole and RED or it.wet > 0.05 and BLUE or DIM }
    end
    local y2 = PartSheet.layers(ui, list, more, tx, top, right, y + h - px(6))
    if not n and y2 + small < y + h then put(ui, fit(Warmth.waitingText(d.source), tw), tx, y2, DIM) end
end

local function everyHeight(step) return Sheet.titleHigh() + math.ceil(#Figure.TOP_DOWN / 3) * step + px(8) end

function Board.draw(ui, d)
    local gap, h = px(GAP), ui.height
    local figure = math.min(math.floor(ui.width * 0.3), math.floor(h * 0.56))
    local f = Sheet.stand(ui, 0, 0, figure, h)
    ui.mannequin = f
    local groups = Board.thinnest(d)
    local mx, my = ui:getMouseX(), ui:getMouseY()
    local chosen = Mannequin.partAt(f, mx, my) or ui:rowUnder(mx, my) or ui.state.part or groups[1].parts[1]
    local looks = {}
    for i = 0, Figure.PARTS - 1 do looks[i] = { c = look(d, warmthOf(d, i)), a = 0.8 } end
    Mannequin.draw(ui, f, looks, chosen)
    ui:hit("figure", f.x, f.y, f.w, f.h)
    local rows, hot = {}, d.hot > 0
    if hot then
        for i, piece in ipairs(d.warm.pieces) do rows[i] = pieceRow(piece) end
    else
        for i, g in ipairs(groups) do rows[i] = thinRow(d, g, chosen) end
    end
    local x = figure + px(30)
    local w, first = ui.width - x, coreHeight()
    local left, row = math.floor((w - gap) * 0.49), PartSheet.offerHigh() + px(8)
    local count = MOST_ROWS
    local function rowsHeight(n) return Sheet.titleHigh() + n * row + px(8) end
    while count > 1 and first + gap + rowsHeight(count) + gap + everyHeight(high(head()) + px(12)) > h do count = count - 1 end
    local y, second = first + gap, rowsHeight(count)
    if not hot then
        local g, c = groups[1], heat(groups[1].warmth)
        local bx, by = Mannequin.centre(f, g.parts[1])
        Sheet.join(ui, bx, by, x, y + Sheet.titleHigh() + px(8) + high(head()) / 2, c)
        Sheet.dot(ui, bx, by, c)
    end
    drawCore(ui, d, x, 0, left, first)
    drawAdvice(ui, d, x + left + gap, 0, w - left - gap, first)
    drawRows(ui, d, rows, count, x, y, left, second)
    drawPart(ui, d, chosen, x + left + gap, y, w - left - gap, second)
    y = y + second + gap
    PartSheet.every(ui, x, y, w, math.min(h - y, everyHeight(px(52))), "warmth of your clothes there, of the most it can get", chosen, function(i)
        local v = warmthOf(d, i)
        return v, percent(v), look(d, v)
    end)
end

function Board.act(ui, data)
    if UI.Health.busy(ui.player) then return end
    if data.wear then ISInventoryPaneContextMenu.onWearItems({ data.wear }, ui.player:getPlayerNum()) end
    if data.off then ISInventoryPaneContextMenu.unequipItem(data.off, ui.player:getPlayerNum()) end
    ui.state.searchAt = 0
end

return Board
