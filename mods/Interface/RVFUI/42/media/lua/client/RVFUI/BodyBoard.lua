require "RVFUI/Core"
require "RVFUI/Mannequin"
require "RVFUI/Sheet"
require "RVFUI/PartSheet"
require "RVFUI/Organs"
require "RVFUI/BodyPage"

local UI = RVFUI
local Sheet, PartSheet, Page, Organs, Mannequin = UI.Sheet, UI.PartSheet, UI.BodyPage, UI.Organs, UI.Mannequin
if UI.BodyBoard then return end

local Board = {}
UI.BodyBoard = Board

local TEXT, DIM, OFF = Sheet.TEXT, Sheet.DIM, Sheet.OFF
local RED, AMBER, GREEN, BLUE = Sheet.RED, Sheet.AMBER, Sheet.GREEN, Sheet.BLUE
local MACHINE, GRAFT = { r = 0.25, g = 0.80, b = 0.76 }, { r = 0.60, g = 0.84, b = 0.42 }
local GLASS, GONE = { r = 0.56, g = 0.59, b = 0.64 }, { r = 0.06, g = 0.06, b = 0.07 }
local px, high, wide, body, head = Sheet.px, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit = Sheet.put, Sheet.putRight, Sheet.fit

local GAP = 18
local MOST_NEEDS, FEW_NEEDS, MOST_HOURS = 5, 2, 8
local MOST_VALUE = 150
local PICTURE = 84
local FELT = { heart = "you tire faster", lungs = "you tire faster", liver = "makes you sick", kidneys = "makes you sick" }

local function percent(v) return math.floor(v + 0.5) .. "%" end

local function after(hours)
    if hours < 1 then return "under an hour" end
    if hours < 24 then return math.floor(hours + 0.5) .. " h" end
    local days = math.floor(hours / 24)
    local rest = math.floor(hours - days * 24 + 0.5)
    return days .. (days == 1 and " day" or " days") .. (rest > 0 and " " .. rest .. " h" or "")
end
Board.after, Board.MACHINE, Board.GRAFT = after, MACHINE, GRAFT

local function bloodColour(share) return share < Page.BLACKOUT_BELOW and RED or share < Page.TIRES_BELOW and AMBER or GREEN end
local function soreColour(damage) return damage >= Page.FELT_FROM and RED or AMBER end
local function capColour(v) return v < 50 and RED or v < 99.5 and AMBER or v > 100.5 and MACHINE or GREEN end

local function implantColour(o)
    if o.off then return OFF end
    if o.broken or o.faulty then return RED end
    return o.settling and AMBER or o.bio and GRAFT or MACHINE
end

local function liters(ml) return string.format("%.1f l", ml / 1000) end

local function trend(blood)
    if blood.perMinute < 0 then return "losing " .. math.max(1, math.floor(-blood.perMinute + 0.5)) .. " ml a minute", RED end
    if blood.perMinute > 0 then return "coming back", GREEN end
    return blood.held and blood.share < 1 and "held back" or "full", blood.held and blood.share < 1 and AMBER or GREEN
end

function Board.strip(d)
    local blood, sore, worst = d.blood, 0, 0
    for _, o in ipairs(d.organs) do
        if o.damage > 0 then sore, worst = sore + 1, math.max(worst, o.damage) end
    end
    local low = d.caps[1]
    for _, c in ipairs(d.caps) do if c.value < low.value then low = c end end
    local lost = 0
    for _, l in ipairs(d.limbs) do if l.missing then lost = lost + 1 end end
    local flow, flowColour = trend(blood)
    return {
        { "Blood", percent(blood.share * 100), flow, blood.share, bloodColour(blood.share), blood.share < Page.TIRES_BELOW },
        { "Blood type", blood.type or "?", "", 1, BLUE },
        { "Organs", sore == 0 and "all sound" or sore .. " sore", "", sore == 0 and 1 or 1 - worst / 100, sore == 0 and GREEN or soreColour(worst), sore > 0 },
        { "Head", d.concussion and "concussed" or "clear", d.concussion and after(d.concussion) .. " left" or "", d.concussion and math.min(1, d.concussion / MOST_HOURS) or 1, d.concussion and AMBER or GREEN, d.concussion ~= nil },
        low.value < 99.5 and { "Weakest", percent(low.value), string.lower(low.name), low.value / 100, capColour(low.value), true } or { "Weakest", "nothing", "", 1, GREEN },
        { "Arms and legs", lost > 0 and lost .. " missing" or #d.limbs > 0 and #d.limbs .. " replaced" or "your own", "", lost > 0 and 1 - lost / 12 or 1, lost > 0 and RED or #d.limbs > 0 and MACHINE or GREEN, lost > 0 },
    }, flowColour
end

local function bloodNote(share)
    if share < Page.SLEEPY_BELOW then return "tires you and makes you sleepy" end
    return "you tire faster"
end

local function untilBlackout(blood)
    if not blood.blackouts then return "Treat the wounds to stop it" end
    local left = blood.ml - Page.BLACKOUT_BELOW * blood.full
    if left <= 0 then return "You can black out at any moment" end
    return "Blackouts can start in " .. string.gsub(UI.Health.minutesText(left / -blood.perMinute), "about ", "")
end

local function comesBack(blood)
    if blood.held then return "It waits while you are very " .. blood.held .. (blood.held == "hungry" and ": eat first" or ": drink first") end
    return "Full again in " .. after((blood.full - blood.ml) / blood.perMinute / 60)
end

-- What is wrong with the body, the most urgent first
function Board.needs(d)
    local list, blood = {}, d.blood
    local function add(rank, row) row.rank, row.order = rank, #list list[#list + 1] = row end
    if blood.perMinute < 0 then
        add(100, { name = "Bleeding", note = blood.places == 1 and "1 open wound" or blood.places .. " open wounds", right = (trend(blood)), share = blood.share, c = RED,
            offer = { text = untilBlackout(blood), gain = "", label = "Wounds", act = { page = "wounds" } } })
    end
    if blood.share < Page.TIRES_BELOW then
        local bag = blood.bags[1]
        add(blood.share < Page.BLACKOUT_BELOW and 95 or 60, { name = "Low blood", note = bloodNote(blood.share), right = percent(blood.share * 100), share = blood.share, c = bloodColour(blood.share),
            offer = bag and { item = bag.item, text = "Bag of " .. bag.type, gain = "to " .. percent(math.min(1, blood.share + RVFBody.BLOOD_BAG_ML / blood.full) * 100), label = "Use", act = { bag = bag.item } },
            none = blood.perMinute < 0 and "Stop the bleeding first" or comesBack(blood) })
    end
    if d.concussion then
        add(50, { organ = "brain", name = "Concussion", note = "tiring and stressful", right = after(d.concussion) .. " left", share = math.min(1, d.concussion / MOST_HOURS), c = AMBER, none = "Only time heals it" })
    end
    for _, o in ipairs(d.organs) do
        if o.damage > 0 then
            local felt = o.damage >= Page.FELT_FROM and FELT[o.id]
            add(felt and 40 + o.damage / 10 or 10 + o.damage / 10, { organ = o.id, name = o.name .. ", bruised", note = felt or "sore, no effect", right = math.ceil(o.damage) .. " of 100", share = o.damage / 100,
                c = felt and RED or AMBER, none = (felt and "Stops being felt in " .. after(o.damage - Page.FELT_FROM) .. ", h" or "H") .. "ealed in " .. after(o.damage) })
        end
    end
    for _, group in ipairs({ d.organs, d.others }) do
        for _, o in ipairs(group) do
            if o.broken or o.faulty then
                add(45, { organ = o.id, name = o.implant, note = string.lower(o.name), right = o.state, share = o.entry.cond and o.entry.cond / 100 or 0, c = RED,
                    offer = { text = o.faulty and "Repair it or have it removed" or "It does nothing for you now", gain = "", label = "Implants", act = { page = "implants" } } })
            end
        end
    end
    for _, l in ipairs(d.limbs) do
        if l.missing then add(30, { name = l.name, note = "", right = "missing", share = 0, c = RED, none = "A prosthesis gives part of it back" }) end
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.order < b.order
    end)
    return list
end

local function rowStep() return PartSheet.offerHigh() + px(8) end

local function drawNeeds(ui, needs, count, x, y, w, h)
    local more = #needs - count
    local top = Sheet.titled(ui, x, y, w, h, "What your body needs", more > 0 and "and " .. more .. " more" or nil)
    local tx, tw = x + px(18), w - px(36)
    if #needs == 0 then
        put(ui, "Nothing. You are whole.", tx, top, GREEN, head())
        PartSheet.notes(ui, {
            { text = "A hard blow to the chest or belly can bruise an organ. Under 50 of 100 you don't feel it.", c = DIM },
            { text = "Open wounds cost blood every minute until they are bandaged.", c = DIM },
        }, tx, top + high(head()) + px(10), tw, y + h - px(8))
        return
    end
    for i = 1, count do
        local n, ry = needs[i], top + (i - 1) * rowStep()
        n.lit = n.organ ~= nil and n.organ == ui.state.over
        PartSheet.offer(ui, n, tx, ry, tw)
        if n.organ then ui:hit("organ", tx, ry, tw, high(head()) + px(16), n.organ) end
    end
end

local function bloodHeight() return Sheet.titleHigh() + Sheet.nameHigh() + px(14) + px(16) + px(8) + high(body()) * 4 + px(24) end

local LEVELS = {
    { Page.TIRES_BELOW, 1, "you tire faster" }, { Page.SLEEPY_BELOW, 1, "you get sleepy too" },
    { Page.BLACKOUT_BELOW, 2, "you may black out" }, { Page.OFTEN_BELOW, 2, "you keep blacking out" },
}

local LEVEL_ROWS = 3

local function levelHigh() return high(head()) + high(body()) + px(12) end
local function levelsHeight() return LEVEL_ROWS * (levelHigh() + px(8)) end

-- What each loss of blood does, and how it comes back, as far as there is room
local function drawLevels(ui, blood, x, y, w, floor)
    local gap = px(8)
    local tall, cw = levelHigh(), math.floor((w - gap) / 2)
    local backs = {
        { "+" .. math.floor(blood.back + 0.5) .. " ml", "every minute, unless very hungry or thirsty", GREEN },
        { "+" .. RVFBody.BLOOD_BAG_ML .. " ml", "from a bag of a type that suits you", GREEN },
    }
    local cells = {}
    for i, l in ipairs(LEVELS) do
        local on = blood.share < l[1] and not (LEVELS[i + 1] and blood.share < LEVELS[i + 1][1])
        cells[i] = { "under " .. percent(l[1] * 100), l[3], l[2] == 2 and RED or AMBER, on }
    end
    for _, b in ipairs(backs) do cells[#cells + 1] = b end
    for i, c in ipairs(cells) do
        local cx, cy = x + UI.floorMod(i - 1, 2) * (cw + gap), y + math.floor((i - 1) / 2) * (tall + gap)
        if cy + tall > floor then return end
        ui:drawRect(cx, cy, cw, tall, c[4] and 0.12 or 0.05, 1, 1, 1)
        ui:drawRect(cx, cy, px(3), tall, c[4] and 1 or 0.5, c[3].r, c[3].g, c[3].b)
        put(ui, c[1], cx + px(14), cy + px(5), (c[4] or i > #LEVELS) and c[3] or TEXT, head())
        put(ui, fit(c[2], cw - px(24)), cx + px(14), cy + px(5) + high(head()), c[4] and TEXT or DIM)
    end
end

local function drawBlood(ui, blood, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "Blood", liters(blood.full) .. " when full")
    local tx, tw, small = x + px(18), w - px(36), high(body())
    local c, flow, flowColour = bloodColour(blood.share), trend(blood)
    local amount = liters(blood.ml)
    Sheet.putName(ui, amount, tx, top, c, tw)
    local nx = tx + wide(UIFont.Large, amount) * Sheet.nameHigh() / high(UIFont.Large) + px(16)
    put(ui, fit(flow, tx + tw - nx, head()), nx, top + Sheet.nameHigh() - high(head()) - px(1), flowColour, head())
    local by, bh = top + Sheet.nameHigh() + px(14), px(16)
    local function at(share) return tx + math.floor(tw * share + 0.5) end
    local from = 0
    for _, b in ipairs({ { Page.OFTEN_BELOW, RED, 0.9 }, { Page.BLACKOUT_BELOW, RED, 0.6 }, { Page.SLEEPY_BELOW, AMBER, 0.8 }, { Page.TIRES_BELOW, AMBER, 0.5 }, { 1, GREEN, 0.7 } }) do
        ui:drawRect(at(from), by, at(b[1]) - at(from) - 2, bh, b[3], b[2].r, b[2].g, b[2].b)
        from = b[1]
    end
    ui:drawRect(math.min(at(blood.share), tx + tw - px(3)), by - px(5), px(3), bh + px(10), 1, 1, 1, 1)
    local ty = by + bh + px(8)
    putRight(ui, "blackouts", at(Page.BLACKOUT_BELOW) - px(6), ty, blood.share < Page.BLACKOUT_BELOW and TEXT or DIM)
    put(ui, "sleepy", at(Page.BLACKOUT_BELOW), ty, blood.share >= Page.BLACKOUT_BELOW and blood.share < Page.SLEEPY_BELOW and TEXT or DIM)
    put(ui, "tired", at(Page.SLEEPY_BELOW), ty, blood.share >= Page.SLEEPY_BELOW and blood.share < Page.TIRES_BELOW and TEXT or DIM)
    putRight(ui, "well", tx + tw, ty, blood.share >= Page.TIRES_BELOW and TEXT or DIM)
    ty = ty + small + px(10)
    if not blood.type then return end
    local bw = wide(head(), blood.type) + px(20)
    ui:drawRect(tx, ty, bw, small * 2, 0.9, 0.42, 0.10, 0.10)
    put(ui, blood.type, tx + px(10), ty + (small * 2 - high(head())) / 2, TEXT, head())
    local ix = tx + bw + px(12)
    put(ui, fit("You can take " .. table.concat(blood.takes, ", "), tx + tw - ix), ix, ty, TEXT)
    local bags = #blood.bags
    local carried = bags == 0 and "No blood that suits you with you" or bags == 1 and "1 bag that suits you with you" or bags .. " bags that suit you with you"
    if blood.wrong > 0 then carried = carried .. ", " .. blood.wrong .. " would make you sick" end
    put(ui, fit(carried, tx + tw - ix), ix, ty + small, blood.wrong > 0 and AMBER or DIM)
    drawLevels(ui, blood, tx, ty + small * 2 + px(12), tw, y + h - px(12))
end

local function organText(o, concussion)
    if o.implant then return o.implant, implantColour(o), o.state, o.tier or "" end
    if o.damage > 0 then return "bruised", soreColour(o.damage), math.ceil(o.damage) .. " of 100", o.damage >= Page.FELT_FROM and FELT[o.id] or "sore, no effect" end
    if concussion and o.id == "brain" then return "concussed", AMBER, after(concussion) .. " left", "tiring and stressful" end
    return "sound", GREEN, "", ""
end

local function lookOf(o, over, concussion)
    local look = { lit = o.id == over }
    if o.implant then look.c, look.a = implantColour(o), 0.85
    elseif o.damage > 0 then look.c, look.a = soreColour(o.damage), 0.45 + o.damage / 250
    elseif concussion and o.id == "brain" then look.c, look.a = AMBER, 0.6 end
    return look
end

local function organsHeight() return Sheet.titleHigh() + px(PICTURE) + px(14) + high(head()) + high(body()) * 3 + px(24) end

local function drawOrgans(ui, d, key, x, y, w, h, over)
    local top = Sheet.titled(ui, x, y, w, h, "Organs", "a blow to the chest or belly can bruise them, 1 of 100 heals every hour")
    local gap, small, medium = px(10), high(body()), high(head())
    local tx, count = x + px(18), #d.organs
    local cw = math.floor((w - px(36) - gap * (count - 1)) / count)
    local tall = y + h - px(12) - top
    for i, o in ipairs(d.organs) do
        local cx = tx + (i - 1) * (cw + gap)
        local state, c, value, note = organText(o, d.concussion)
        ui:drawRect(cx, top, cw, tall, o.id == over and 0.10 or 0.05, 1, 1, 1)
        ui:drawRect(cx, top, cw, px(3), 1, c.r, c.g, c.b)
        Organs.one(ui, key, o.id, cx + px(8), top + px(10), cw - px(16), px(PICTURE), lookOf(o, over, d.concussion))
        local ty, right, room = top + px(PICTURE) + px(16), cx + cw - px(10), cw - px(20)
        put(ui, fit(o.name, room, head()), cx + px(10), ty, TEXT, head())
        ty = ty + medium
        put(ui, fit(state, room), cx + px(10), ty, c)
        ty = ty + small
        if value ~= "" and state ~= value then put(ui, fit(value, room), cx + px(10), ty, DIM) end
        ty = ty + small
        if note ~= "" then put(ui, fit(note, right - cx - px(10)), cx + px(10), ty, DIM) end
        ui:hit("organ", cx, top, cw, tall, o.id)
    end
end

local COLUMNS = 3

local function capStep() return high(head()) + px(5) + high(body()) + px(14) end
local function capsHeight(count) return Sheet.titleHigh() + math.ceil(count / COLUMNS) * capStep() + px(8) end

local function drawCaps(ui, caps, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "How well each part of you works", w > px(700) and "from your wounds, blood, organs and implants" or nil)
    local tx, tw, medium = x + px(18), w - px(36), high(head())
    local rows = math.ceil(#caps / COLUMNS)
    local cw = math.floor((tw - px(28) * (COLUMNS - 1)) / COLUMNS)
    for n, cap in ipairs(caps) do
        local cx, cy = tx + math.floor((n - 1) / rows) * (cw + px(28)), top + UI.floorMod(n - 1, rows) * capStep()
        local c, right = capColour(cap.value), percent(cap.value)
        put(ui, fit(cap.name, cw - wide(head(), right) - px(8), head()), cx, cy, TEXT, head())
        putRight(ui, right, cx + cw, cy, c, head())
        Sheet.bar(ui, cx, cy + medium + px(3), cw, px(5), cap.value / MOST_VALUE, c)
        ui:drawRect(cx + math.floor(cw * 100 / MOST_VALUE), cy + medium, 2, px(11), 0.8, 1, 1, 1)
        put(ui, fit(cap.why, cw), cx, cy + medium + px(9), DIM)
    end
end

local function drawOthers(ui, d, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "Not what you were born with")
    local tx, right, small = x + px(18), x + w - px(18), high(body())
    local step, list = small + px(8), {}
    for _, group in ipairs({ d.organs, d.others }) do
        for _, o in ipairs(group) do
            if o.implant then list[#list + 1] = { name = o.implant, text = o.state, c = implantColour(o) } end
        end
    end
    for _, l in ipairs(d.limbs) do list[#list + 1] = { name = l.name, text = l.text, c = l.missing and RED or BLUE } end
    if #list == 0 then
        put(ui, "Every part is your own", tx, top, GREEN, head())
        put(ui, fit("No implants, no lost limbs", right - tx), tx, top + high(head()) + px(4), DIM)
        return
    end
    local room = math.max(1, math.floor((y + h - px(8) - top) / step))
    if #list > room then room = room - 1 end
    for i = 1, math.min(#list, room) do
        local e, ly = list[i], top + (i - 1) * step
        ui:drawRect(tx, ly + px(2), px(3), small - px(2), 1, e.c.r, e.c.g, e.c.b)
        local text = fit(e.text, (right - tx) * 0.5)
        putRight(ui, text, right, ly, e.c)
        put(ui, fit(e.name, right - wide(body(), text) - px(10) - tx - px(12)), tx + px(12), ly, TEXT)
    end
    if #list > room then put(ui, "and " .. #list - room .. " more", tx + px(12), top + room * step, DIM) end
end

local function underMouse(ui, f, key)
    local mx, my = ui:getMouseX(), ui:getMouseY()
    local id = Organs.at(f, key, mx, my)
    if id then return id end
    for _, h in ipairs(ui.lastHits or {}) do
        if h.kind == "organ" and mx >= h.x and mx < h.x + h.w and my >= h.y and my < h.y + h.h then return h.data end
    end
    return nil
end

local function drawFigure(ui, d, f, key, over)
    local looks = {}
    for _, l in ipairs(d.limbs) do looks[l.part] = { c = l.missing and GONE or BLUE, a = l.missing and 0.85 or 0.6 } end
    Mannequin.draw(ui, f, looks, nil, GLASS)
    local organs = {}
    for _, o in ipairs(d.organs) do organs[o.id] = lookOf(o, over, d.concussion) end
    Organs.draw(ui, f, key, organs)
    ui:hit("figure", f.x, f.y, f.w, f.h)
end

function Board.draw(ui, d)
    local gap, h, key = px(GAP), ui.height, ui.female and "f" or "m"
    local figure = math.min(math.floor(ui.width * 0.3), math.floor(h * 0.56))
    local f = Sheet.stand(ui, 0, 0, figure, h)
    local over = underMouse(ui, f, key) or ui.state.organ
    ui.state.over = over
    drawFigure(ui, d, f, key, over)
    local x = figure + px(30)
    local w = ui.width - x
    local left = math.floor((w - gap) * 0.49)
    local caps, organs = capsHeight(#d.caps), organsHeight()
    local needs = Board.needs(d)
    local function needsHeight(n) return Sheet.titleHigh() + n * rowStep() + px(8) end
    local room = h - caps - organs - gap * 2
    local overview = room >= math.max(bloodHeight(), needsHeight(math.min(#needs, FEW_NEEDS)))
    if not overview then room = math.max(bloodHeight(), h - organs - gap) end
    local count = math.min(#needs, MOST_NEEDS, math.max(1, math.floor((room - needsHeight(0)) / rowStep())))
    local first = math.min(room, math.max(bloodHeight() + levelsHeight(), needsHeight(count)))
    local joined = 0
    for i = 1, count do
        local n = needs[i]
        if joined < 2 and n.organ and UI.OrganMap[key][n.organ] then
            joined = joined + 1
            local bx, by = Organs.centre(f, key, n.organ)
            Sheet.join(ui, bx, by, x, Sheet.titleHigh() + (i - 1) * rowStep() + px(8) + high(head()) / 2, n.c)
            Sheet.dot(ui, bx, by, n.c)
        end
    end
    drawNeeds(ui, needs, count, x, 0, left, first)
    drawBlood(ui, d.blood, x + left + gap, 0, w - left - gap, first)
    local y = first + gap
    if y + organs <= h then drawOrgans(ui, d, key, x, y, w, organs, over) end
    y = y + organs + gap
    if not overview then return end
    local wideCaps = math.floor((w - gap) * 0.68)
    drawCaps(ui, d.caps, x, y, wideCaps, caps)
    drawOthers(ui, d, x + wideCaps + gap, y, w - wideCaps - gap, caps)
end

function Board.act(ui, data)
    if data.page then ui.parent:setPage(data.page) end
    if data.bag and not UI.Health.busy(ui.player) then RVFBody.Client.queueSurgery(ui.player, ui.player, data.bag, "blood", "transfuse") end
end

function Board.click(ui, h, x, y)
    if h.kind ~= "organ" and h.kind ~= "figure" then return false end
    local id = h.kind == "organ" and h.data or Organs.at(Mannequin.place(ui.female, 0, 0, h.w, h.h), ui.female and "f" or "m", x - h.x, y - h.y)
    ui.state.organ = ui.state.organ ~= id and id or nil
    return true
end
Page.click = Board.click

return Board
