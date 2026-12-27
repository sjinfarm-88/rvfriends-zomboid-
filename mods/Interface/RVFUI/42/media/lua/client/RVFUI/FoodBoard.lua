require "RVFUI/Core"
require "RVFUI/Sheet"
require "RVFUI/Food"
require "RVFUI/Mannequin"
require "RVFUI/Larder"

local UI = RVFUI
local Theme, Sheet, Food, Larder = UI.Theme, UI.Sheet, UI.Food, UI.Larder
if UI.FoodBoard then return end

local Board = {}
UI.FoodBoard = Board

local TEXT, DIM, OFF = Sheet.TEXT, Sheet.DIM, Sheet.OFF
local RED, AMBER, GREEN, BLUE = Sheet.RED, Sheet.AMBER, Sheet.GREEN, Sheet.BLUE
local px, high, wide, body, head = Sheet.px, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit = Sheet.put, Sheet.putRight, Sheet.fit

local BODY = { r = 0.56, g = 0.59, b = 0.64 }
local NONE = {}
-- The picture of the insides: its place in the 512 x 1024 figure, and the middle of the stomach
local GUT = { f = { 176, 168, 156, 336, 286, 342 }, m = { 168, 164, 168, 324, 287, 332 } }
local GAP = 18
local COLUMNS, MOST_ROWS = 3, 4
local HUNGER = { [0] = "not hungry", "a little", "hungry", "very hungry", "starving" }
local THIRST = { [0] = "not thirsty", "a little", "thirsty", "very thirsty", "dying of thirst" }
local BURN = { { "1 x", "standing" }, { "5 x", "walking" }, { "8 x", "running" }, { "0.2 x", "sleeping" } }
local CLASS_TEXT = { "emaciated", "veryunderweight", "underweight", "", "overweight", "obese" }
local CLASS_RANGE = { "under 50", "50 to 65", "65 to 75", "75 to 85", "85 to 100", "over 100" }

local function levelColour(level) return level >= 3 and RED or level >= 1 and AMBER or GREEN end
local function whole(v) return tostring(math.floor(v + 0.5)) end

local function ofClass(class)
    if class.name == "Healthy weight" then return GREEN end
    return (class.name == "Underweight" or class.name == "Overweight") and AMBER or RED
end

function Board.strip(d)
    local class = Food.weightClass(d.weight)
    local trend = d.perDay > Food.STILL and "gaining" or d.perDay < -Food.STILL and "losing" or "holding"
    local rate = Food.strengthRate(d.protein)
    local full = d.larder.full
    return {
        { "Weight", string.format("%.1f kg", d.weight), (string.gsub(string.lower(class.name), " weight", "")), (d.weight - 40) / 75, ofClass(class) },
        { "Energy in store", whole(d.calories), trend, (d.calories + 2200) / 5900, trend == "holding" and GREEN or trend == "gaining" and AMBER or BLUE },
        { "Hunger", HUNGER[d.hungry] or "", "", d.hunger, levelColour(d.hungry), d.hungry >= 3 },
        { "Thirst", THIRST[d.thirsty] or "", "", d.thirst, levelColour(d.thirsty), d.thirsty >= 3 },
        { "Strength XP", "x " .. rate, rate == 1 and "" or "from protein", rate / 1.5, rate < 1 and RED or GREEN },
        { "Stomach", full and "full" or d.eaten > 0 and "well fed" or "room for more", full and "can't eat now" or "", d.eaten / 4, full and AMBER or GREEN },
    }
end

local function bands(ui, x, y, w, h, line, low, highest)
    local span = highest - low
    local function at(v) return x + math.floor((math.max(low, math.min(highest, v)) - low) / span * w + 0.5) end
    for _, b in ipairs(line.bands) do
        local bx = at(b.from)
        ui:drawRect(bx, y, math.max(0, at(b.to) - bx - 2), h, 0.75, b.c.r, b.c.g, b.c.b)
    end
    ui:drawRect(math.min(at(line.value), x + w - px(3)), y - px(5), px(3), h + px(10), 1, 1, 1, 1)
    return at
end

local FAINT = { r = 0.35, g = 0.35, b = 0.35 }

local function energyHeight() return Sheet.titleHigh() + high(head()) + px(12) + px(14) + px(8) + high(body()) + px(12) + high(body()) + px(4) + high(head()) + high(body()) + px(24) end

local function drawEnergy(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "Energy", "calories in store")
    local tx, tw, small = x + px(18), w - px(36), high(body())
    local colour = d.perDay > Food.STILL and AMBER or d.perDay < -Food.STILL and BLUE or GREEN
    put(ui, whole(d.calories), tx, top, colour, head())
    local after = tx + wide(head(), whole(d.calories)) + px(16)
    put(ui, fit((Food.trendText(d)), x + w - px(18) - after), after, top + high(head()) - small - px(2), colour)
    local by = top + high(head()) + px(12)
    local at = bands(ui, tx, by, tw, px(14), { value = d.calories, bands = { { from = -2200, to = d.loseAt, c = BLUE }, { from = d.loseAt, to = d.gainAt, c = GREEN }, { from = d.gainAt, to = 3700, c = AMBER } } }, -2200, 3700)
    local ty = by + px(14) + px(8)
    local losing, gaining = "losing below " .. whole(d.loseAt), "gaining above " .. whole(d.gainAt)
    putRight(ui, losing, math.max(at(d.loseAt), tx + wide(body(), losing)), ty, DIM)
    put(ui, gaining, math.min(at(d.gainAt), tx + tw - wide(body(), gaining)), ty, DIM)
    ty = ty + small + px(12)
    put(ui, "What you burn, against standing still", tx, ty, DIM)
    ty = ty + small + px(4)
    local cw = math.floor((tw - px(6) * 3) / 4)
    for i, b in ipairs(BURN) do
        local cx = tx + (i - 1) * (cw + px(6))
        ui:drawRect(cx, ty, cw, high(head()) + small + px(8), 0.05, 1, 1, 1)
        put(ui, b[1], cx + px(10), ty + px(3), TEXT, head())
        put(ui, b[2], cx + px(10), ty + px(3) + high(head()), DIM)
    end
end

local function drawStores(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "What you ate")
    local tx, tw = x + px(18), w - px(36)
    local rich = Food.richness(d)
    local function richness(v)
        if v > 700 then return "very rich: weight gain goes 3 times as fast", RED end
        if v > 400 then return "rich: weight gain goes twice as fast", AMBER end
        return rich > 1 and "fine" or "fine, above 400 you gain faster", GREEN
    end
    local proteinNote, proteinColour, proteinShort = Food.proteinText(d.protein)
    local carbsNote, carbsColour = richness(d.carbs)
    local fatNote, fatColour = richness(d.fat)
    local heavy = { { from = -500, to = 400, c = GREEN }, { from = 400, to = 700, c = AMBER }, { from = 700, to = 1000, c = RED } }
    local rows = {
        { "Carbohydrates", d.carbs, carbsNote, carbsColour, heavy }, { "Fat", d.fat, fatNote, fatColour, heavy },
        { "Protein", d.protein, { proteinNote, proteinShort }, proteinColour, { { from = -500, to = -300, c = RED }, { from = -300, to = 50, c = FAINT }, { from = 50, to = 300, c = GREEN }, { from = 300, to = 1000, c = FAINT } } },
    }
    local step = math.floor((y + h - px(12) - top) / #rows)
    for i, r in ipairs(rows) do
        local ry = top + (i - 1) * step
        put(ui, r[1], tx, ry, TEXT, head())
        putRight(ui, whole(r[2]), tx + tw, ry, r[4], head())
        local after = tx + math.max(wide(head(), r[1]), px(130)) + px(12)
        put(ui, fit(r[3], tx + tw - wide(head(), whole(r[2])) - px(12) - after), after, ry + high(head()) - high(body()) - px(2), r[4])
        bands(ui, tx, ry + high(head()) + px(8), tw, px(7), { value = r[2], bands = r[5] }, -500, 1000)
    end
end

local function cardHeight() return px(20) + high(head()) + high(body()) * 2 + high(head()) + px(6) + px(8) end

local function stripeOf(e)
    if e.rank == 3 then return OFF end
    if e.drink then return BLUE end
    return (e.stale or e.days and e.days < 1) and AMBER or GREEN
end

local function smallButton(ui, label, x, y, w, on, data)
    if on then return Sheet.button(ui, label, x, y, w, "act", data) end
    local h = high(head()) + px(6)
    ui:drawRectBorder(x, y, w, h, 0.25, OFF.r, OFF.g, OFF.b)
    put(ui, label, x + (w - wide(head(), label)) / 2, y + px(3), OFF, head())
end

local function drawFood(ui, e, x, y, w, full, busy)
    local h, small, medium, c = cardHeight(), high(body()), high(head()), stripeOf(e)
    ui:drawRect(x, y, w, h, 0.05, 1, 1, 1)
    ui:drawRect(x, y, px(3), h, 1, c.r, c.g, c.b)
    local size = math.min(h - px(20), px(96))
    ui:drawItemIcon(e.item, x + px(14), y + (h - size) / 2, e.rank == 3 and 0.45 or 1, size, size)
    local tx, right = x + px(14) + size + px(14), x + w - px(12)
    local mark = e.place or e.keep
    local room = right - tx - wide(body(), mark) - px(10)
    put(ui, fit(e.name .. (e.count > 1 and " x" .. e.count or ""), room, head()), tx, y + px(8), TEXT, head())
    putRight(ui, mark, right, y + px(8) + medium - small - px(2), e.place and DIM or c == AMBER and AMBER or DIM)
    local ty = y + px(8) + medium + px(2)
    put(ui, fit(e.gives, right - tx), tx, ty, e.rank == 3 and AMBER or c)
    local note = e.place and e.keep ~= "" and (e.note ~= "" and e.keep .. ", " .. e.note or e.keep) or e.note
    put(ui, fit(note, right - tx), tx, ty + small, DIM)
    local by = ty + small * 2 + px(6)
    local delta = e.item:getJobDelta()
    if delta > 0 then
        Sheet.bar(ui, tx, by + px(10), right - tx, px(5), delta, AMBER)
        return
    end
    local on = Larder.usable(e, full) and not busy
    local main = e.rank == 2 and "Open and " .. string.lower(e.verb) or e.verb
    local mw = math.min(math.max(px(90), wide(head(), main) + px(20)), math.floor((right - tx) * 0.66))
    smallButton(ui, fit(main, mw - px(8), head()), tx, by, mw, on, { entry = e })
    local hw = math.min(px(90), right - tx - mw - px(6))
    if hw >= wide(head(), "Half") + px(8) then smallButton(ui, "Half", tx + mw + px(6), by, hw, on and e.half, { entry = e, half = true }) end
end

local function larderHeight(rows) return Sheet.titleHigh() + rows * (cardHeight() + px(8)) + px(8) end

local function drawLarder(ui, d, x, y, w, h, rows)
    local larder = d.larder
    local total, places = #larder.foods + #larder.drinks, rows * COLUMNS
    local remark = total == 0 and "" or larder.full and "You are full. You can eat again when your stomach has settled" or "what spoils soonest comes first"
    if total > places then remark = remark .. ", " .. (total - places) .. " more" end
    local top = Sheet.titled(ui, x, y, w, h, "Good to eat now, from your bags and what is near", remark)
    local tx, tw, gap = x + px(18), w - px(36), px(8)
    if total == 0 then
        put(ui, "Nothing. Kitchens, fridges and shops are the places to look.", tx, top, AMBER)
        return
    end
    local cw = math.floor((tw - gap * (COLUMNS - 1)) / COLUMNS)
    local busy = UI.Health.busy(ui.player)
    for i, e in ipairs(Larder.pick(larder, places, d.thirsty >= 1 and d.thirsty > d.hungry)) do
        local col, row = UI.floorMod(i - 1, COLUMNS), math.floor((i - 1) / COLUMNS)
        drawFood(ui, e, tx + col * (cw + gap), top + row * (cardHeight() + gap), cw, larder.full, busy)
    end
end

local function weightHeight() return Sheet.titleHigh() + px(8) + px(16) + px(8) + high(body()) * 3 + px(22) end

local function drawWeight(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "Your weight", string.format("%.1f kg, healthy from 75 to 85", d.weight)) + px(8)
    local tx, tw, small = x + px(18), w - px(36), high(body())
    local list, chosen = {}, Food.weightClass(d.weight)
    local mine, pointed = 4, nil
    for i, class in ipairs(Food.WEIGHTS) do
        list[i] = { from = i == 1 and 40 or Food.WEIGHTS[i - 1].to, to = math.min(class.to, 115), c = ofClass(class) }
        if class == chosen then mine = i end
    end
    local at = bands(ui, tx, top, tw, px(16), { value = d.weight, bands = list }, 40, 115)
    local ty = top + px(16) + px(8)
    for i, class in ipairs(Food.WEIGHTS) do
        local bx, to = at(list[i].from), at(list[i].to)
        if Sheet.over(ui, bx, top - px(4), to - bx, px(24) + small * 2) then pointed = i end
        put(ui, fit(string.gsub(class.name, " weight", ""), to - bx - px(4)), bx, ty, i == mine and TEXT or DIM)
        put(ui, fit(CLASS_RANGE[i], to - bx - px(4)), bx, ty + small, OFF)
    end
    local key = CLASS_TEXT[pointed or mine]
    local text = key == "" and "At a healthy weight you have no weight trait at all." or getText("UI_trait_" .. key .. "desc")
    put(ui, fit(text, tw), tx, ty + small * 2 + px(8), pointed and TEXT or DIM)
end

function Board.draw(ui, d)
    local gap, h = px(GAP), ui.height
    local figure = math.min(math.floor(ui.width * 0.3), math.floor(h * 0.56))
    local f = Sheet.stand(ui, 0, 0, figure, h)
    UI.Mannequin.draw(ui, f, NONE, nil, BODY)
    local gut = GUT[ui.female and "f" or "m"]
    local tex = Theme.texture("media/ui/RVFUI/rvf_gut_" .. (ui.female and "f" or "m") .. ".png")
    if tex then ui:drawTextureScaled(tex, f.x + gut[1] * f.scale, f.y + gut[2] * f.scale, gut[3] * f.scale, gut[4] * f.scale, 1, 1, 1, 1) end
    local x = figure + px(30)
    local w = ui.width - x
    local first = energyHeight()
    local weight = h - first - gap * 2 - larderHeight(1) >= weightHeight() and weightHeight() or 0
    local room = h - first - gap - (weight > 0 and weight + gap or 0)
    local total = #d.larder.foods + #d.larder.drinks
    local rows = 1
    while rows < MOST_ROWS and rows * COLUMNS < total and larderHeight(rows + 1) <= room do rows = rows + 1 end
    local left = math.floor((w - gap) * 0.49)
    local colour = d.perDay > Food.STILL and AMBER or d.perDay < -Food.STILL and BLUE or GREEN
    local sx, sy = f.x + gut[5] * f.scale, f.y + gut[6] * f.scale
    Sheet.join(ui, sx, sy, x, Sheet.titleHigh() + high(head()) / 2, colour)
    Sheet.dot(ui, sx, sy, colour)
    drawEnergy(ui, d, x, 0, left, first)
    drawStores(ui, d, x + left + gap, 0, w - left - gap, first)
    local larder = total == 0 and Sheet.titleHigh() + high(body()) + px(16) or larderHeight(rows)
    drawLarder(ui, d, x, first + gap, w, larder, rows)
    if weight > 0 then drawWeight(ui, d, x, first + gap + larder + gap, w, weight) end
end

function Board.act(ui, data)
    if data.entry then Larder.use(ui.player, data.entry, data.half) end
end

return Board
