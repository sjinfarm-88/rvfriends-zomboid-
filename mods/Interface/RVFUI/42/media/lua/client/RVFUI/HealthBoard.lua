require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Mannequin"

local UI = RVFUI
local Theme, Mannequin = UI.Theme, UI.Mannequin
if UI.HealthBoard then return end

local Board = { WHAT = "health layout" }
UI.HealthBoard = Board

local ART = "media/ui/RVFUI/rvf_"
local DESIGN_FONT = 14.25
local MIN_W, MIN_H = 1100, 640
local BACK = 0.8
local TEXT, DIM, OFF = { r = 0.93, g = 0.92, b = 0.88 }, { r = 0.64, g = 0.64, b = 0.61 }, { r = 0.46, g = 0.46, b = 0.44 }
local RED, AMBER, GREEN, BLUE = { r = 0.92, g = 0.36, b = 0.30 }, { r = 0.94, g = 0.69, b = 0.30 }, { r = 0.52, g = 0.76, b = 0.46 }, { r = 0.42, g = 0.65, b = 0.92 }
local PANEL, CHOSEN = { r = 0.085, g = 0.09, b = 0.098 }, { r = 0.115, g = 0.12, b = 0.13 }
local BUTTON, INK, LAMP = { r = 0.24, g = 0.17, b = 0.08 }, { r = 0.06, g = 0.05, b = 0.05 }, { r = 0.95, g = 0.82, b = 0.62 }
local MEDICAL = { r = 0.93, g = 0.57, b = 0.71 }
local COLOUR = { red = RED, yellow = AMBER, green = GREEN }
Board.colours = { red = RED, amber = AMBER, good = GREEN, text = TEXT, dim = DIM }
local HOLD = { red = 0.9, yellow = 0.8, green = 0.7 }

local function unit() return math.max(getCore():getScreenHeight() / 1080, Theme.fontHeight(UIFont.Small) / DESIGN_FONT) end
local function px(n) return math.floor(n * unit() + 0.5) end
Board.px = px
local function high(font) return Theme.fontHeight(font) end

-- The text sizes the page was drawn with, at 1080p. The game's own text can be a good deal smaller on a big screen.
local SIZES, LADDER = { body = 14.25, head = 21.75, name = 24.75 }, { "Small", "Medium", "Large" }
local NEAR = 0.88
local function sized(role)
    for _, name in ipairs(LADDER) do if high(UIFont[name]) >= SIZES[role] * unit() * NEAR then return UIFont[name] end end
    return UIFont.Large
end
local function body() return sized("body") end
local function head() return sized("head") end

-- Wound names are larger than any text the game has at that size, so they are drawn enlarged
local function nameZoom() return math.max(1, SIZES.name * unit() / high(UIFont.Large)) end
local function nameHigh() return math.floor(high(UIFont.Large) * nameZoom() + 0.5) end
local function putName(ui, value, x, y, c, w)
    local zoom = nameZoom()
    ui:drawTextZoomed(Theme.fit(value, w / zoom, UIFont.Large), x, y, zoom, c.r, c.g, c.b, 1, UIFont.Large)
end
local function wide(font, value) return Theme.textWidth(value, font) end
local function put(ui, value, x, y, c, font, a) Theme.text(ui, value, x, y, c, a, font or body()) end
local function putRight(ui, value, x, y, c, font) Theme.textRight(ui, value, x, y, c, 1, font or body()) end
local function fit(value, w, font) return Theme.fit(value, w, font or body()) end

local function art(ui, name, x, y, w, h, a, c)
    local tex = Theme.texture(ART .. name .. ".png")
    if tex then ui:drawTextureScaled(tex, x, y, w, h, a, c.r, c.g, c.b) end
end

local function box(ui, x, y, w, h, c)
    Theme.panel(ui, Theme.tex.inner, x, y, w, h, 0.92, c or PANEL)
    ui:drawRect(x + px(6), y, w - px(12), 1, 0.16, 1, 1, 1)
end

function Board.bar(ui, x, y, w, h, share, c)
    ui:drawRect(x, y, w, h, 0.14, 1, 1, 1)
    local filled = math.floor(w * math.max(0, math.min(1, share)))
    if filled > 0 then ui:drawRect(x, y, filled, h, 1, c.r, c.g, c.b) end
end

local function over(ui, x, y, w, h)
    local mx, my = ui:getMouseX(), ui:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end

local function button(ui, label, x, y, w, kind, data)
    local font = head()
    local h = high(font) + px(6)
    w = w or wide(font, label) + px(20)
    local hot = over(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, hot and 1 or 0.9, BUTTON.r, BUTTON.g, BUTTON.b)
    ui:drawRectBorder(x, y, w, h, hot and 1 or 0.7, AMBER.r, AMBER.g, AMBER.b)
    put(ui, label, x + (w - wide(font, label)) / 2, y + px(3), hot and TEXT or AMBER, font)
    ui:hit(kind, x, y, w, h, data)
    return w, h
end

local function badge(ui, x, y, number, c)
    local r = px(12)
    art(ui, "disc", x - r - 2, y - r - 2, r * 2 + 4, r * 2 + 4, 1, INK)
    art(ui, "disc", x - r, y - r, r * 2, r * 2, 1, c)
    local font = head()
    put(ui, number, x - wide(font, tostring(number)) / 2, y - high(font) / 2, INK, font)
end

function Board.fits(ui) return ui.width >= MIN_W * unit() and ui.height >= MIN_H * unit() end

local function tabsHeight() return high(head()) + px(8) end
local function vitalsHeight() return high(body()) + high(head()) + px(8) end
function Board.headHeight() return tabsHeight() + px(10) + vitalsHeight() + px(14) end

local function drawTabs(ui)
    local font, h, x = head(), tabsHeight(), 0
    for _, page in ipairs(ui:pages()) do
        local w, on, mark = wide(font, page.title) + px(22), page.id == ui.pageId, ui.badges[page.id]
        local c = on and AMBER or DIM
        local back = on and BUTTON or PANEL
        ui:drawRect(x, 0, w, h, over(ui, x, 0, w, h) and 1 or 0.8, back.r, back.g, back.b)
        ui:drawRectBorder(x, 0, w, h, on and 0.9 or 0.18, on and AMBER.r or 1, on and AMBER.g or 1, on and AMBER.b or 1)
        put(ui, page.title, x + px(11), px(4), c, font)
        if mark then art(ui, "disc", x + w - px(10), px(3), px(7), px(7), 1, mark == "bad" and RED or AMBER) end
        ui:hit("page", x, 0, w, h, page.id)
        x = x + w + px(6)
    end
    local label = "Plain layout"
    local w = wide(body(), label) + px(16)
    ui:drawRect(ui.width - w, 0, w, h, 0.8, PANEL.r, PANEL.g, PANEL.b)
    put(ui, label, ui.width - w + px(8), (h - high(body())) / 2, DIM)
    ui:hit("look", ui.width - w, 0, w, h, "plain")
end

local function trend(key, deadband)
    local arrow = UI.Health.arrow(key, deadband)
    return arrow == " up" and "rising" or arrow == " down" and "falling" or ""
end

local function infectedPart(cards)
    for _, card in ipairs(cards) do
        if string.find(card.text, "infected", 1, true) then return card.name end
    end
end

function Board.vitals(data)
    local v, Health = data.vitals, UI.Health
    local health = v.health or 100
    local left = (v.bleeding or 0) > 0 and Health.timeLeft(health, Health.perMinute("health"))
    local temperature, infected = v.temperature or 37, infectedPart(data.cards)
    local fever = temperature >= 38 or temperature <= 35.5
    local bleeding = (v.bleeding or 0) > 0
    return {
        { "Health", math.floor(health + 0.5) .. " / 100", trend("health"), health / 100, health < 50 and RED or health < 80 and AMBER or GREEN },
        { "Bleeding", bleeding and v.bleeding .. (v.bleeding == 1 and " place" or " places") or "none",
            left and Health.minutesText(left) .. " left" or "", bleeding and 1 or 0, bleeding and RED or GREEN, bleeding },
        { "Pain", math.floor((v.pain or 0) + 0.5) .. " / 100", trend("pain", 1), (v.pain or 0) / 100, (v.pain or 0) > 50 and RED or AMBER },
        { "Temperature", Theme.temperature(temperature), fever and (temperature > 37 and "too hot" or "too cold") or "normal",
            (temperature - 33) / 8, fever and RED or GREEN, fever },
        { "Wound infection", infected or "none seen", "", infected and 1 or 0, infected and RED or GREEN, infected ~= nil },
        { "First Aid skill", tostring(data.doctor or 0), "", (data.doctor or 0) / 10, BLUE },
    }
end

local function drawVitals(ui, y)
    local small, medium = high(body()), head()
    local list = Board.vitals(ui.data)
    local step = ui.width / #list
    for i, v in ipairs(list) do
        local x, w = math.floor((i - 1) * step), math.floor(step - px(18))
        put(ui, v[1], x, y, DIM)
        put(ui, v[2], x, y + small, v[6] and v[5] or TEXT, medium)
        put(ui, v[3], x + wide(medium, v[2]) + px(8), y + small + high(medium) - small - px(2), v[5])
        Board.bar(ui, x, y + small + high(medium) + px(3), w, px(3), v[4], v[5])
    end
end

local function drawBody(ui, x, y, w, h)
    local glow = math.floor(h * 1.1)
    art(ui, "glow", x + (w - glow) / 2, y + (h - glow) / 2, glow, glow, 0.28, LAMP)
    local f = Mannequin.place(ui.female, x, y, w, h)
    ui.mannequin = f
    local looks = {}
    for _, card in ipairs(ui.data.cards) do
        looks[card.index] = { c = COLOUR[card.triage], a = HOLD[card.triage], broken = card.broken }
    end
    local under = Mannequin.partAt(f, ui:getMouseX(), ui:getMouseY())
    Mannequin.draw(ui, f, looks, under)
    ui:hit("figure", f.x, f.y, f.w, f.h)
    return under
end

local function daysText(hours)
    if hours < 1 then return "under an hour" end
    if hours < 36 then return "about " .. math.floor(hours + 0.5) .. " h" end
    return "about " .. math.floor(hours / 24 + 0.5) .. " days"
end
Board.daysText = daysText

local function lineOf(need)
    if need.byHand then return "no tweezers, by hand hurts more", RED end
    if need.caution then return need.what .. ", " .. need.caution, AMBER end
    if need.have then return need.what .. (need.count and need.count > 1 and "  x" .. need.count or ""), DIM end
    return need.missing or "", need.later and DIM or RED
end

local function titleOf(need) return need.byHand and "Remove the glass" or need.label end

local function picture(ui, need, x, y, size, dimmed)
    local item = need.items and need.items[1]
    local a = dimmed and 0.35 or 1
    if item and not need.byHand then
        ui:drawItemIcon(item, x, y, a, size, size)
        return
    end
    local tex = Theme.texture("Item_" .. need.icon)
    if tex then ui:drawTextureScaledAspect(tex, x, y, size, size, a, 1, 1, 1) end
end

local function chipHeight() return high(body()) * 2 + px(6) end
local CHIP_COLUMNS = 2

local function cardHeight(card, open)
    local h = px(9) + nameHigh() + high(body()) + px(12)
    if not open or #card.needs == 0 then return h end
    return h + math.ceil(#card.needs / CHIP_COLUMNS) * (chipHeight() + px(6)) + px(4)
end

local function drawChip(ui, card, need, x, y, w)
    local h = chipHeight()
    local ready = need.have and not need.byHand
    local hot = need.have and over(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, hot and 0.14 or ready and 0.07 or 0.03, 1, 1, 1)
    local c = need.caution and AMBER or ready and GREEN or need.later and OFF or RED
    ui:drawRect(x, y, px(2), h, 1, c.r, c.g, c.b)
    local size = h - px(8)
    picture(ui, need, x + px(8), y + px(4), size, not ready)
    local tx, line, colour = x + size + px(16), lineOf(need)
    put(ui, fit(titleOf(need), x + w - tx - px(4)), tx, y + px(3), ready and TEXT or DIM)
    put(ui, fit(line, x + w - tx - px(4)), tx, y + px(3) + high(body()), colour)
    if need.have then ui:hit("step", x, y, w, h, { card = card, need = need }) end
end

local function drawCard(ui, card, number, x, y, w, open)
    local h, c, chosen = cardHeight(card, open), COLOUR[card.triage], ui.selected == card.index
    box(ui, x, y, w, h, chosen and CHOSEN or PANEL)
    ui:drawRect(x, y, px(3), h, 1, c.r, c.g, c.b)
    if chosen then ui:drawRectBorder(x, y, w, h, 0.7, AMBER.r, AMBER.g, AMBER.b) end
    ui:hit("card", x, y, w, h, card)
    local state = UI.Health.triageText[card.triage]
    local tx, right = x + px(18), x + w - px(12)
    putName(ui, card.name, tx, y + px(9), TEXT, right - tx - wide(head(), state) - px(8))
    putRight(ui, state, right, y + px(12), c, head())
    local text = card.hoursLeft and card.text .. ", healed in " .. daysText(card.hoursLeft) or card.text
    put(ui, fit(string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2), right - tx), tx, y + px(9) + nameHigh(), DIM)
    if open then
        local top = y + px(9) + nameHigh() + high(body()) + px(12)
        local cw = math.floor((right - tx - px(6)) / CHIP_COLUMNS)
        for i, need in ipairs(card.needs) do
            local row, col = math.floor((i - 1) / CHIP_COLUMNS), UI.floorMod(i - 1, CHIP_COLUMNS)
            drawChip(ui, card, need, tx + col * (cw + px(6)), top + row * (chipHeight() + px(6)), cw)
        end
    end
    badge(ui, x, y + px(9) + nameHigh() / 2, number, c)
    return h
end

local function joinToBody(ui, card, x, y)
    local bx, by = Mannequin.centre(ui.mannequin, card.index)
    local left, top = ui:getAbsoluteX(), ui:getAbsoluteY()
    local bend, c = left + x - px(36), COLOUR[card.triage]
    -- drawLine2 takes places on the screen, unlike the other draw calls, and shows nothing for a level line
    local steep = math.abs(by - y) > math.abs(bend - left - bx)
    for d = 0, 1 do
        local dx, dy = steep and d or 0, steep and 0 or d
        ui:drawLine2(left + bx + dx, top + by + dy, bend + dx, top + y + dy, 0.8, c.r, c.g, c.b)
    end
    ui:drawRect(bend - left, y, x - bend + left, 2, 0.8, c.r, c.g, c.b)
end

local CARD_GAP = 9

local function cardsHeight(ui, all)
    local total = -px(CARD_GAP)
    for _, card in ipairs(ui.data.cards) do total = total + cardHeight(card, all or card.index == ui.selected) + px(CARD_GAP) end
    return total
end

local function drawCards(ui, x, y, w, h)
    local cards, gap = ui.data.cards, px(CARD_GAP)
    local all = cardsHeight(ui, true) <= h
    local total = cardsHeight(ui, all)
    ui.scroll = math.max(0, math.min(ui.scroll, total - h))
    local reach = px(16)
    local cy, joined = y - ui.scroll, nil
    for _, card in ipairs(cards) do
        local tall = cardHeight(card, all or card.index == ui.selected)
        if card.index == ui.selected then joined = { card, cy + px(9) + nameHigh() / 2 } end
        cy = cy + tall + gap
    end
    if joined and joined[2] > y and joined[2] < y + h then joinToBody(ui, joined[1], x, joined[2]) end
    ui:setStencilRect(x - reach, y, w + reach, h)
    cy = y - ui.scroll
    for i, card in ipairs(cards) do
        cy = cy + drawCard(ui, card, i, x, cy, w, all or card.index == ui.selected) + gap
    end
    ui:clearStencilRect()
    if total > h then
        ui.bar = { x = x + w - UI.Scroll.WIDTH - 1, y = y, h = h, content = total, scroll = ui.scroll }
        UI.Scroll.draw(ui, ui.bar, ui.barGrab ~= nil)
    end
    for i, card in ipairs(cards) do
        local bx, by = Mannequin.centre(ui.mannequin, card.index)
        badge(ui, bx, by, i, COLOUR[card.triage])
    end
end

local function buttonOf(need)
    if need.byHand then return "By hand" end
    return string.find(need.label, "Take the bandage off", 1, true) and "Take off" or need.label == "Change the dirty bandage" and "Change" or "Start"
end

local STEP_H, STEP_GAP = 69, 6

local function stepsFoot() return high(head()) + px(6) + high(body()) + px(30) end
local function stepsHead() return px(22) + nameHigh() + high(body()) end
local function stepsHeight(card) return stepsHead() + #card.needs * px(STEP_H + STEP_GAP) + stepsFoot() end

local function allLabel(ready, steps)
    if UI.Health.all then return "Working through them. Click to stop" end
    if ready < steps then return "Do the " .. ready .. " you can, in order" end
    return ready == 2 and "Do both in order" or "Do all " .. ready .. " in order"
end

local function drawSteps(ui, card, x, y, w, h)
    box(ui, x, y, w, h)
    ui:drawRect(x, y, w, px(2), 1, AMBER.r, AMBER.g, AMBER.b)
    local tx, right = x + px(18), x + w - px(18)
    putName(ui, card.name, tx, y + px(12), TEXT, right - tx)
    local top = y + px(12) + nameHigh()
    local steps, small, medium = card.needs, high(body()), high(head())
    local note = #steps == 0 and "Nothing to do here but wait." or "In this order. You can also drag one of your things onto the body."
    put(ui, fit(note, right - tx), tx, top, DIM)
    top = y + stepsHead()
    local tall = math.min(px(STEP_H), math.floor((y + h - stepsFoot() - top) / math.max(1, #steps)) - px(STEP_GAP))
    local ready = 0
    for i, need in ipairs(steps) do
        local cy, line, colour = top + (i - 1) * (tall + px(6)), lineOf(need)
        ui:drawRect(tx, cy, right - tx, tall, 0.05, 1, 1, 1)
        putName(ui, i, tx + px(11), cy + (tall - nameHigh()) / 2, AMBER, px(24))
        local size = math.min(px(48), tall - px(6))
        picture(ui, need, tx + px(36), cy + (tall - size) / 2, size, not need.have or need.byHand)
        local lx, room = tx + px(36) + size + px(14), right - px(12)
        if need.have then
            local label = buttonOf(need)
            local bw = wide(head(), label) + px(20)
            room = room - bw
            button(ui, label, room, cy + (tall - medium - px(6)) / 2, bw, "step", { card = card, need = need })
            if not need.caution then ready = ready + 1 end
        end
        local ty = cy + (tall - medium - small) / 2
        put(ui, fit(titleOf(need), room - lx - px(8), head()), lx, ty, need.have and TEXT or DIM, head())
        put(ui, fit(line, room - lx - px(8)), lx, ty + medium, colour)
    end
    local cy = top + #steps * (tall + px(6)) + px(6)
    if ready > 1 then
        local _, bh = button(ui, allLabel(ready, #steps), tx, cy, right - tx, "all", card.index)
        cy = cy + bh + px(8)
    end
    local left = card.bleeding and UI.Health.timeLeft(ui.data.vitals.health or 100, UI.Health.perMinute("health"))
    if left then
        put(ui, fit("At this rate you bleed out in " .. UI.Health.minutesText(left) .. " of play.", right - tx), tx, cy, RED)
    elseif card.hoursLeft then
        put(ui, "Healed in " .. daysText(card.hoursLeft) .. " at the present rate.", tx, cy, DIM)
    end
end

local THING_COLUMNS, LEAST_ROWS = 3, 2

local function thingsHeight(rows) return high(head()) + px(24) + rows * (high(body()) * 2 + px(18)) end

local function amountOf(thing)
    local item = thing.item
    local fluid = item:getFluidContainer()
    if fluid then return string.format("%.1f l", fluid:getAmount()) end
    if thing.count == 1 and item:IsDrainable() then return math.floor(item:getCurrentUsesFloat() * 100 + 0.5) .. "%" end
    return "x" .. thing.count
end
Board.amountOf = amountOf

local function drawThings(ui, x, y, w, h, rows)
    box(ui, x, y, w, h)
    local things = ui.data.kits.things or {}
    local tx, right, small = x + px(18), x + w - px(18), high(body())
    put(ui, "Your medical things", tx, y + px(9), TEXT, head())
    local shown = THING_COLUMNS * rows
    if #things > 0 then putRight(ui, #things > shown and "and " .. (#things - shown) .. " more in your bags" or "bags included", right, y + px(13), DIM) end
    local top, gap = y + px(9) + high(head()) + px(6), px(6)
    if #things == 0 then
        put(ui, "None. Clean rags, a bandage and alcohol are the first things to look for.", tx, top + px(4), AMBER)
        return
    end
    local cw, tall = math.floor((right - tx - gap * (THING_COLUMNS - 1)) / THING_COLUMNS), small * 2 + px(12)
    for i = 1, math.min(shown, #things) do
        local thing = things[i]
        local cx, cy = tx + UI.floorMod(i - 1, THING_COLUMNS) * (cw + gap), top + math.floor((i - 1) / THING_COLUMNS) * (tall + gap)
        ui:drawRect(cx, cy, cw, tall, over(ui, cx, cy, cw, tall) and 0.12 or 0.045, 1, 1, 1)
        ui:drawRect(cx, cy, px(2), tall, 1, MEDICAL.r, MEDICAL.g, MEDICAL.b)
        local size = tall - px(8)
        ui:drawItemIcon(thing.item, cx + px(8), cy + px(4), 1, size, size)
        put(ui, fit(thing.name, cw - size - px(24)), cx + size + px(18), cy + px(6), TEXT)
        put(ui, amountOf(thing), cx + size + px(18), cy + px(6) + small, DIM)
        ui:hit("thing", cx, cy, cw, tall, thing)
    end
end

local function drawWell(ui, x, y, w, h)
    box(ui, x, y, w, h)
    local tx = x + px(18)
    putName(ui, ui.failed and "Your health could not be read" or "No wounds", tx, y + px(12), ui.failed and RED or GREEN, w)
    put(ui, "New ones show here and on the body, worst first, with what to do about each.", tx, y + px(14) + nameHigh(), DIM)
end

local function chosenCard(ui)
    for _, card in ipairs(ui.data.cards) do if card.index == ui.selected then return card end end
    local first = ui.data.cards[1]
    if first then ui.selected = first.index end
    return first
end

local function drawWounds(ui, top)
    local hint, gap = high(body()) + px(6), px(18)
    local h = ui.height - top - hint
    local figure = math.min(math.floor(ui.width * 0.3), math.floor(h * 0.56))
    local card = chosenCard(ui)
    local under = drawBody(ui, 0, top, figure, h)
    local x = figure + px(30)
    local w = ui.width - x
    local wanted = math.ceil(#(ui.data.kits.things or {}) / THING_COLUMNS)
    local rows = math.min(LEAST_ROWS, math.max(1, wanted))
    local tall = h - thingsHeight(rows) - gap
    local needed = card and math.max(cardsHeight(ui, true), stepsHeight(card)) or px(80)
    while rows < wanted and h - thingsHeight(rows + 1) - gap >= needed do rows = rows + 1 end
    tall = math.min(tall, math.max(needed, card and px(320) or 0))
    if card then
        local cards = math.floor((w - gap) * 0.48)
        drawCards(ui, x, top, cards, tall)
        drawSteps(ui, card, x + cards + gap, top, w - cards - gap, math.min(tall, stepsHeight(card)))
    else
        drawWell(ui, x, top, w, tall)
    end
    drawThings(ui, x, top + tall + gap, w, thingsHeight(rows), rows)
    local note = under and UI.Figure.partName(under) .. ". Right-click for every treatment the game offers." or "Click a part or a card to choose it. Right-click for everything the game offers."
    put(ui, note, x, ui.height - high(body()), OFF)
    if ui.dragged then
        local size = px(36)
        ui:drawItemIcon(ui.dragged.item, ui:getMouseX() - size / 2, ui:getMouseY() - size / 2, 0.9, size, size)
    end
end

-- The game draws the other pages between our prerender and our render, so what lies behind them comes first
function Board.back(ui) ui:drawRect(0, 0, ui.width, ui.height, BACK, 0.03, 0.032, 0.036) end

function Board.draw(ui)
    drawTabs(ui)
    drawVitals(ui, tabsHeight() + px(10))
    if ui.pageId == "wounds" then drawWounds(ui, Board.headHeight()) end
end

return Board
