require "RVFUI/Core"
require "RVFUI/Mannequin"
require "RVFUI/Sheet"
require "RVFUI/PartSheet"
require "RVFUI/Organs"
require "RVFUI/BodyBoard"
require "RVFUI/ImplantsPage"

local UI = RVFUI
local Theme, Sheet, PartSheet, Page, Organs, Mannequin = UI.Theme, UI.Sheet, UI.PartSheet, UI.ImplantsPage, UI.Organs, UI.Mannequin
if UI.ImplantsBoard then return end

local Board = {}
UI.ImplantsBoard = Board

local TEXT, DIM, OFF = Sheet.TEXT, Sheet.DIM, Sheet.OFF
local RED, AMBER, GREEN = Sheet.RED, Sheet.AMBER, Sheet.GREEN
local MACHINE, GRAFT, ELF = UI.BodyBoard.MACHINE, UI.BodyBoard.GRAFT, { r = 0.90, g = 0.74, b = 0.32 }
local GLASS = { r = 0.56, g = 0.59, b = 0.64 }
local GRADE = {
    crude = { r = 0.76, g = 0.50, b = 0.34 }, replacement = { r = 0.80, g = 0.80, b = 0.76 }, medical = { r = 0.42, g = 0.65, b = 0.92 },
    military = { r = 0.64, g = 0.71, b = 0.38 }, prototype = { r = 0.76, g = 0.56, b = 0.92 }, legendary = { r = 0.88, g = 0.68, b = 0.42 }, grown = GRAFT,
}
local px, high, wide, body, head = Sheet.px, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit = Sheet.put, Sheet.putRight, Sheet.fit
local after = UI.BodyBoard.after

local GAP = 18
local ART = "media/ui/RVFUI/rvf_imp_"
local LOW_POWER, LOW_CONDITION, PATH_LEVEL = 25, 30, 5
local DOUBLE_MS, FORGET_MS = 450, 15000
local SPOT = { eyes = { 278, 100 }, ears = { 206, 106 }, lungs = { 306, 262 }, kidneys = { 298, 366 }, brain = { 256, 66 }, heart = { 262, 260 }, stomach = { 288, 334 }, liver = { 206, 326 }, spine = { 256, 404 }, skin = { 330, 210 }, skeleton = { 200, 640 }, blood = { 378, 404 },
    power = { 300, 470 }, arm_l = { 386, 430 }, arm_r = { 126, 430 }, leg_l = { 317, 800 }, leg_r = { 195, 800 } }
local MIDDLE = { 256, 512 }
local LEFT = { brain = true, ears = true, heart = true, liver = true, spine = true, skeleton = true, arm_r = true, leg_r = true }

local function percent(v) return math.floor(v + 0.5) .. "%" end

local function colourOf(o)
    if o.off then return OFF end
    if o.broken or o.faulty then return RED end
    if o.settling or o.power and o.power < LOW_POWER or o.cond and o.cond < LOW_CONDITION then return AMBER end
    return o.bio and GRAFT or MACHINE
end

local function picture(ui, item, x, y, size, a)
    local tex = Theme.texture(ART .. string.gsub(item, "^.*%.", "") .. ".png")
    if not tex then
        local script = getScriptManager():FindItem(item)
        tex = script and script:getNormalTexture()
    end
    if tex then ui:drawTextureScaledAspect(tex, x, y, size, size, a or 1, 1, 1, 1) end
end

local function spotOf(f, id)
    local p = SPOT[id]
    if p then return f.x + p[1] * f.scale, f.y + p[2] * f.scale end
    return nil
end

local function loadColour(load)
    if load.used > load.limit then return RED end
    return load.used > load.limit * 0.85 and AMBER or GREEN
end

function Board.strip(d)
    local h, load = d.heritage, d.load
    if d.noImplants and d.count == 0 then
        return {
            { "Bloodline", h.name, "", 1, ELF },
            { "Genetics level", h.level .. " of " .. h.most, "", h.level / h.most, ELF },
            { "Next level", h.level >= h.most and "done" or percent(h.xp * 100 / h.need), "", h.level >= h.most and 1 or h.xp / h.need, ELF },
            { "Food and water", "last " .. percent(h.lasts) .. " longer", "", h.lasts / 25, GREEN },
            { "New panic", percent(h.calm) .. " less", "", h.calm / 50, GREEN },
        }
    end
    local working, bad, low, worn = 0, 0, nil, nil
    for _, s in ipairs(d.slots) do
        local o = s.has
        if o then
            if o.runs then working = working + 1 end
            if o.broken or o.faulty then bad = bad + 1 end
            if o.power and not o.off and (not low or o.power < low.power) then low = o end
            if o.cond and not o.def.legend and (not worn or o.cond < worn.cond) then worn = o end
        end
    end
    local c = loadColour(load)
    return {
        { "Implants", d.count == 0 and "none" or d.count .. " in you", d.count > 0 and working .. " working" or "", d.count > 0 and working / d.count or 0, bad > 0 and RED or MACHINE, bad > 0 },
        { "Strain on your body", load.used .. " of " .. load.limit, load.used > load.limit and "too much" or load.limit - load.used .. " free", load.used / math.max(1, load.limit), c, load.used > load.limit },
        low and { "Lowest power", percent(low.power), low.implant, low.power / 100, low.power < LOW_POWER and RED or MACHINE, low.power < LOW_POWER } or { "Lowest power", "none used", "", 0, OFF },
        worn and { "Most worn", percent(worn.cond), worn.implant, worn.cond / 100, worn.cond < LOW_CONDITION and AMBER or GREEN, worn.cond < LOW_CONDITION } or { "Most worn", "nothing", "", 0, OFF },
        { "Trouble", bad == 0 and "none" or bad == 1 and "1 part" or bad .. " parts", "", bad == 0 and 1 or 0, bad == 0 and GREEN or RED, bad > 0 },
        h and { "Bloodline", h.name, "level " .. h.level .. " of " .. h.most, h.level / h.most, ELF } or { "Bloodline", "Human", "", 1, DIM },
    }
end

local function pips(ui, o, x, y, w, h)
    local grades, gap = Page.grades(RVFBody), px(3)
    if o.bio then
        ui:drawRect(x, y, w, h, 0.14, 1, 1, 1)
        ui:drawRect(x, y, math.floor(w * (o.settling and o.settle or 100) / 100), h, 0.9, GRAFT.r, GRAFT.g, GRAFT.b)
        return
    end
    local cw, at = math.floor((w - gap * (#grades - 1)) / #grades), RVFBody.TIERS[o.tier].order
    local c = GRADE[o.tier]
    for i = 1, #grades do
        if i <= at then ui:drawRect(x + (i - 1) * (cw + gap), y, cw, h, 1, c.r, c.g, c.b) else ui:drawRect(x + (i - 1) * (cw + gap), y, cw, h, 0.14, 1, 1, 1) end
    end
end

local function shortState(o)
    if o.state == "working" then return o.power and "power " .. percent(o.power) or "working" end
    if o.settling then return percent(o.settle) .. " settled" end
    return o.state
end

local function drawEmpty(ui, d, s, key, x, tx, y, w, h, side, lit)
    local small, medium, right = high(body()), high(head()), x + w - px(12)
    if UI.OrganMap[key][s.id] then Organs.one(ui, key, s.id, x + px(10), y + (h - side) / 2, side, side, { dim = lit and 1 or 0.75 })
    elseif s.fits and s.fits[1] then picture(ui, s.fits[1].item, x + px(10), y + (h - side) / 2, side, lit and 0.4 or 0.22) end
    local ty = y + (h - small * 2 - medium) / 2
    put(ui, s.name, tx, ty, DIM)
    put(ui, fit(s.gone and "Lost" or s.id == "power" and "Empty" or s.damage > 0 and "Your own, bruised" or "Your own", right - tx, head()), tx, ty + small, (s.gone or s.damage > 0) and AMBER or TEXT, head())
    local mine = s.carried and "You carry: " .. s.carried.implant
    if mine then put(ui, wide(body(), mine) <= right - tx and mine or "You carry one", tx, ty + small + medium, ELF)
    elseif s.fits then put(ui, fit(#s.fits == 1 and "1 implant fits here" or #s.fits .. " implants fit here", right - tx), tx, ty + small + medium, OFF) end
end

local function drawTile(ui, d, s, key, x, y, w, h)
    local lit, o = ui.state.slot == s.id or ui.state.over == s.id, s.has
    local c = o and colourOf(o) or s.carried and ELF or OFF
    ui:drawRect(x, y, w, h, 0.92, Sheet.PANEL.r, Sheet.PANEL.g, Sheet.PANEL.b)
    ui:drawRect(x, y, w, h, ui.state.slot == s.id and 0.12 or lit and 0.08 or 0.02, 1, 1, 1)
    ui:drawRect(LEFT[s.id] and x + w - px(3) or x, y, px(3), h, o and 1 or 0.5, c.r, c.g, c.b)
    ui:hit("slot", x, y, w, h, s.id)
    local side, small, medium = math.min(h - px(12), px(96)), high(body()), high(head())
    local tx, right = x + side + px(22), x + w - px(14)
    if not o then return drawEmpty(ui, d, s, key, x, tx, y, w, h, side, lit) end
    if o.item then picture(ui, o.item, x + px(10), y + (h - side) / 2, side, o.off and 0.45 or 1) end
    local barred = o.def and h >= small * 2 + medium + px(34)
    local tall = small + medium + (barred and px(16) + small or px(10))
    local ty = y + (h - tall) / 2
    local state = shortState(o)
    putRight(ui, state, right, ty, c)
    local another, room = s.name .. ", you carry another", right - tx - wide(body(), state) - px(8)
    put(ui, fit(s.better and wide(body(), another) <= room and another or s.name, room), tx, ty, s.better and ELF or DIM)
    ty = ty + small
    put(ui, fit(o.implant, right - tx, head()), tx, ty, o.off and OFF or TEXT, head())
    ty = ty + medium + px(4)
    if o.def then pips(ui, o, tx, ty, right - tx, px(4)) end
    if not barred then return end
    ty = ty + px(8)
    local grade = GRADE[o.tier] or TEXT
    put(ui, fit(o.tierName or "", right - tx - px(50)), tx, ty, o.off and OFF or grade)
    if not o.settling then putRight(ui, percent(o.now), right, ty, o.off and OFF or o.broken and RED or grade) end
end

local function lead(ui, bx, by, x, y, c, leftSide, a)
    local bend, thick = leftSide and x + px(24) or x - px(24), px(2)
    ui:drawRect(math.min(x, bend), math.floor(y - thick / 2), px(24), thick, a, c.r, c.g, c.b)
    Sheet.stroke(ui, bend, y, bx, by, c, a)
end

local function underMouse(ui)
    local mx, my = ui:getMouseX(), ui:getMouseY()
    for _, h in ipairs(ui.lastHits or {}) do
        if h.kind == "slot" and mx >= h.x and mx < h.x + h.w and my >= h.y and my < h.y + h.h then return h.data end
    end
    return nil
end

local function drawPlaces(ui, d, w, h)
    local key, sides = ui.female and "f" or "m", { {}, {} }
    for _, s in ipairs(d.slots) do
        local list = sides[LEFT[s.id] and 1 or 2]
        list[#list + 1] = s
    end
    local function higher(a, b) return (SPOT[a.id] or MIDDLE)[2] < (SPOT[b.id] or MIDDLE)[2] end
    for _, list in ipairs(sides) do table.sort(list, higher) end
    local tile, gap = math.floor(w * 0.32), px(8)
    local fw = math.min(math.floor(h / 2), math.floor((w - tile * 2 - px(30)) * 1.28))
    local f = Sheet.stand(ui, math.floor((w - fw) / 2), 0, fw, h)
    Mannequin.draw(ui, f, {}, nil, GLASS)
    local looks = {}
    for _, s in ipairs(d.slots) do
        if s.has then looks[s.id] = { c = colourOf(s.has), a = 0.85, lit = ui.state.over == s.id } elseif s.damage > 0 then looks[s.id] = { c = AMBER, a = 0.6 } else looks[s.id] = { lit = ui.state.over == s.id, dim = 0.8 } end
    end
    Organs.draw(ui, f, key, looks)
    local rows = math.max(#sides[1], #sides[2])
    local step = math.floor((h + gap) / rows)
    for n, list in ipairs(sides) do
        local x, top = n == 1 and 0 or w - tile, math.floor((h - #list * step + gap) / 2)
        for i, s in ipairs(list) do
            local y, bx, by = top + (i - 1) * step, spotOf(f, s.id)
            local lit = ui.state.slot == s.id or ui.state.over == s.id
            if bx and (s.has or lit) then
                local c = s.has and colourOf(s.has) or DIM
                lead(ui, bx, by, n == 1 and x + tile or x, y + (step - gap) / 2, c, n == 1, lit and 1 or 0.45)
                Sheet.dot(ui, bx, by, c)
            end
            drawTile(ui, d, s, key, x, y, tile, step - gap)
        end
    end
end

local function ladderHigh() return high(body()) * 2 + px(16) end

local function drawLadder(ui, o, x, y, w)
    local grades, gap, small = Page.grades(RVFBody), px(4), high(body())
    local cw = math.floor((w - gap * (#grades - 1)) / #grades)
    local names, allFit = {}, true
    for i, id in ipairs(grades) do
        names[i] = getText("UI_rvfbody_tier_" .. id)
        if wide(body(), names[i]) > cw - px(4) then allFit = false end
    end
    for i, id in ipairs(grades) do
        local cx, c, mine = x + (i - 1) * (cw + gap), GRADE[id], id == o.tier
        local reached = RVFBody.TIERS[id].order <= RVFBody.TIERS[o.tier].order
        ui:drawRect(cx, y, cw, px(6), reached and 1 or 0.25, c.r, c.g, c.b)
        if mine then ui:drawRect(cx, y + px(6), cw, small * 2 + px(8), 0.14, c.r, c.g, c.b) end
        local eff, nameWide = percent(RVFBody.TIERS[id].eff * 100), wide(body(), names[i])
        local nx = math.max(x, math.min(x + w - nameWide, cx + (cw - nameWide) / 2))
        if mine or allFit then put(ui, names[i], nx, y + px(9), mine and c or OFF) end
        put(ui, eff, cx + (cw - wide(body(), eff)) / 2, y + px(9) + small, mine and TEXT or OFF)
    end
end

local function gauge(ui, name, value, note, c, x, y, w)
    local small = high(body())
    put(ui, name, x, y, DIM)
    local tx = x + wide(body(), name) + px(8)
    put(ui, percent(value), tx, y, c)
    local room = x + w - tx - wide(body(), "100%") - px(12)
    if wide(body(), note) > room then note = string.gsub(note, "^lasts ", "") end
    putRight(ui, fit(note, room), x + w, y, DIM)
    Sheet.bar(ui, x, y + small + px(3), w, px(6), value / 100, c)
end

local function gaugeHigh() return high(body()) + px(20) end

local function drawButtons(ui, d, s, x, y, w)
    local o, busy = s.has, UI.Health.busy(ui.player)
    local list = {}
    local function add(label, act, on) list[#list + 1] = { label = label, act = act, on = on } end
    if o.chance then
        local sure = ui.state.sure == s.id
        add(sure and "Yes, take it out" or "Take out", sure and { remove = s.id } or { ask = s.id }, not busy)
    else add("Take out", {}, false) end
    if o.repairs then add("Repair", { repair = s.id }, o.canRepair and d.kit ~= nil and not busy) end
    if o.power and o.power < 100 then add("Charge", { charge = true }, d.battery ~= nil) end
    if not o.bio and o.def then add(o.off and "Turn on" or "Turn off", { toggle = s.id }, true) end
    local tall = high(head()) + px(6)
    for i = #list, 1, -1 do
        local b = list[i]
        local bw = wide(head(), b.label) + px(20)
        if b.on then Sheet.button(ui, b.label, x, y, bw, "act", b.act)
        else
            ui:drawRectBorder(x, y, bw, tall, 0.25, OFF.r, OFF.g, OFF.b)
            put(ui, b.label, x + px(10), y + px(3), OFF, head())
        end
        x = x + bw + px(8)
    end
    if ui.state.failed then return "That did not work. The reason is in the console", RED end
    local note = not o.chance and "Taking it out needs a scalpel and a suture needle" or ui.state.sure == s.id and o.chance .. "% that it goes well"
        or o.repairs and not o.canRepair and "Clearing the fault needs Electricity " .. Page.ELECTRICITY_TO_CLEAR_A_FAULT
        or o.repairs and not d.kit and "Repairing needs an implant repair kit" or o.power and o.power < 50 and not d.battery and "Charging needs a battery" or o.repairs and o.stubborn and "Repairing leaves the fault in, that needs Electricity " .. Page.ELECTRICITY_TO_CLEAR_A_FAULT
        or o.chance .. "% that taking it out goes well"
    return note, ui.state.sure == s.id and AMBER or DIM
end

local function lasting(hours) return after(hours >= 240 and math.floor(hours / 24) * 24 or hours) end

local function noteLines(d, o, upgrade)
    local list = {}
    if not o.def then return { { text = "The mod it came from is missing, so your body will lose it.", c = AMBER } } end
    if o.settling then
        list[1] = d.pills and { text = "Anti-rejection pills work for another " .. after(d.pills), c = GREEN }
            or { text = "Your body can still reject it. Anti-rejection pills cut the risk to a third", c = AMBER }
    end
    if o.fault then list[#list + 1] = { text = o.fault, c = RED } end
    for _, g in ipairs(o.gifts) do list[#list + 1] = { text = g, c = o.runs and GREEN or OFF } end
    if upgrade then
        list[#list + 1] = { text = "You carry a better one: " .. upgrade.implant .. " (" .. upgrade.tierName .. "), works at " .. percent(upgrade.works), c = ELF }
    elseif o.next then
        local more = #o.next.gifts > 0 and ": " .. table.concat(o.next.gifts, ", ") or ""
        list[#list + 1] = { text = o.next.tierName .. " would work at " .. percent(o.next.works) .. more, c = GRADE[o.next.tier] or DIM }
    end
    return list
end

local function fitHigh() return high(body()) * 2 + high(head()) + px(22) end

local function besideFit(ui, s, f)
    if not f.have then return nil, 0, false end
    if s.has then
        local text = f.sound and f.works > s.has.worth and "you carry a better one" or f.count > 1 and "you carry " .. f.count or "you carry one"
        return text, wide(body(), text) + px(12), false
    end
    if f.chance and not f.why and not UI.Health.busy(ui.player) then
        local odds = f.chance .. "% that it goes well"
        return odds, math.max(wide(head(), "Install") + px(20), wide(body(), odds)) + px(12), true
    end
    local text = f.why or f.chance and "busy" or "needs surgery tools"
    return text, wide(body(), text) + px(12), false
end

local function measureFit(ui, s, f, tx, right, oneLine)
    local beside, taken, install = besideFit(ui, s, f)
    local ix = tx + fitHigh() + px(12)
    local r = { f = f, beside = beside, install = install, ix = ix, room = right - px(12) - taken, tall = fitHigh() }
    local worn = {}
    if f.cond and f.cond < 100 then worn[1] = percent(f.cond) .. " condition" end
    if f.fault then worn[#worn + 1] = f.fault end
    r.worn = #worn > 0 and fit(table.concat(worn, ", "), r.room - ix) or nil
    local gifts, indent = table.concat(f.gifts, ", "), r.worn and wide(body(), r.worn) + px(12) or 0
    r.indent = indent
    if gifts == "" then
        r.gifts = {}
    elseif wide(body(), gifts) <= r.room - ix - indent then
        r.gifts = { gifts }
    elseif oneLine then
        r.gifts = r.room - ix - indent > px(60) and { fit(gifts, r.room - ix - indent) } or {}
    else
        r.below = r.worn ~= nil
        local first = UI.PartPage.wrap(gifts, r.room - ix, body())[1]
        local rest = UI.PartPage.wrap(string.sub(gifts, #first + 2), right - px(12) - ix, body())
        r.gifts = { first }
        if rest[1] then r.gifts[2] = rest[1] end
        if rest[2] then r.gifts[3] = fit(table.concat(rest, " ", 2), right - px(12) - ix) end
        r.tall = r.tall + (#r.gifts - (r.below and 0 or 1)) * high(body())
    end
    return r
end

local function drawFit(ui, d, s, r, tx, top, right)
    local f, ix, room = r.f, r.ix, r.room
    local small, medium, side, c = high(body()), high(head()), fitHigh() - px(10), f.bio and GRAFT or MACHINE
    ui:drawRect(tx, top, right - tx, r.tall, f.have and 0.10 or 0.04, 1, 1, 1)
    ui:drawRect(tx, top, px(3), r.tall, f.have and 1 or 0.4, c.r, c.g, c.b)
    picture(ui, f.item, tx + px(10), top + (r.tall - side) / 2, side, f.have and 1 or 0.6)
    if r.install then
        local bw = wide(head(), "Install") + px(20)
        Sheet.button(ui, "Install", right - px(12) - bw, top + px(8), bw, "act", { install = f.have, slot = s.id })
        putRight(ui, r.beside, right - px(12), top + px(8) + medium + px(12), DIM)
    elseif r.beside then
        putRight(ui, r.beside, right - px(12), top + px(8), s.has and ELF or OFF)
    end
    put(ui, fit(f.implant, room - ix, head()), ix, top + px(6), f.have and TEXT or DIM, head())
    local over = not s.has and d.load.used + f.strain > d.load.limit
    local kind, ends = f.bio and "Grown graft" or "Machine", over and "" or ", strain " .. f.strain
    local facts = (over and "Strain " .. f.strain .. ": more than you can carry. " or "") .. (f.have and f.tierName .. ", works at " .. percent(f.works) or kind) .. ends
    if wide(body(), facts) > room - ix then facts = over and "Strain " .. f.strain .. ", too much" or (f.have and f.tierName .. ", " .. percent(f.works) or kind) .. ends end
    put(ui, fit(facts, room - ix), ix, top + px(8) + medium, over and AMBER or f.have and (GRADE[f.tier] or DIM) or OFF)
    local ty = top + px(10) + medium + small
    if r.worn then put(ui, r.worn, ix, ty, f.sound and AMBER or RED) end
    if r.below then ty = ty + small else ix = ix + r.indent end
    for n, line in ipairs(r.gifts) do put(ui, line, ix, ty + (n - 1) * small, f.have and TEXT or DIM) end
end

local function countCarried(s)
    local names = {}
    for _, f in ipairs(s.fits or {}) do if f.have then names[#names + 1] = f.implant .. " (" .. f.tierName .. ")" end end
    return names
end

local function moreLine(ui, slot, text, x, y, c, from)
    put(ui, text, x, y, c)
    ui:hit("act", x, y - px(3), wide(body(), text) + px(8), high(body()) + px(6), { more = from, slot = slot })
end

local function drawList(ui, d, s, x, y, right, floor)
    local small, from = high(body()), 1
    if ui.state.moreOf == s.id and ui.state.more <= #s.fits then from = ui.state.more end
    if from > 1 then floor = floor - small - px(6) end
    for i = from, #s.fits do
        local below = i == #s.fits and 0 or small
        local r = measureFit(ui, s, s.fits[i], x, right, false)
        if y + r.tall + px(8) + below > floor then r = measureFit(ui, s, s.fits[i], x, right, true) end
        if y + r.tall + px(8) + below > floor then
            local yours = 0
            for n = i, #s.fits do if s.fits[n].have then yours = yours + 1 end end
            local text = "and " .. #s.fits - i + 1 .. " more" .. (yours > 0 and ", " .. yours .. " in your bags" or "")
            if i > from then moreLine(ui, s.id, text .. ". Show them", x, y, yours > 0 and ELF or DIM, i) else put(ui, text, x, y, yours > 0 and ELF or DIM) end
            y = y + small
            break
        end
        drawFit(ui, d, s, r, x, y, right)
        y = y + r.tall + px(8)
    end
    if from > 1 then
        moreLine(ui, s.id, "Back to the first", x, y + px(6), DIM, 1)
        y = y + px(6) + small
    end
    return y
end

local function drawOthers(ui, d, s, x, y, right, floor)
    local small = high(body())
    if not s.fits or #s.fits == 0 then return end
    if y + small * 2 + px(14) + fitHigh() > floor then
        local names = countCarried(s)
        if #names > (s.upgrade and 1 or 0) and y + small <= floor then put(ui, fit("You carry: " .. table.concat(names, ", "), right - x), x, y, ELF) end
        return
    end
    put(ui, "Also made for this place", x, y, DIM)
    drawList(ui, d, s, x, y + small + px(6), right, floor)
end

local function safer(d, s)
    local t = d.tools
    local function line(have, text) return { text = text, c = have and GREEN or OFF } end
    return {
        line(t.ok, t.ok and "You have the tools for surgery" or "Needs a scalpel and a suture needle, or a surgical kit"),
        line(d.firstAid > 0, "First Aid " .. d.firstAid .. ": every level adds 6%"),
        line(t.kit ~= nil, t.kit and "Your surgical kit adds " .. t.kitBonus .. "%" or "A surgical kit adds up to 10%"),
        line(t.sterile ~= nil, t.sterile and "Your disinfectant adds 5% and keeps the wound clean" or "Disinfectant or alcohol wipes add 5% and keep the wound clean"),
        line(false, "Someone else operating on you adds " .. (s.critical and 30 or 10) .. "%"),
    }
end

local function drawFits(ui, d, s, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, s.name, s.critical and "hard to reach by yourself" or nil)
    local tx, right, floor = x + px(18), x + w - px(18), y + h - px(8)
    local medium = high(head())
    put(ui, s.gone and "Lost" or s.id == "power" and "Empty: your implants run on batteries" or s.damage > 0 and "Your own, bruised: " .. math.ceil(s.damage) .. " of 100" or "Your own, sound", tx, top,
        s.gone and AMBER or s.id == "power" and DIM or s.damage > 0 and AMBER or GREEN, head())
    top = top + medium + px(10)
    if not s.fits then return end
    top = drawList(ui, d, s, tx, top, right, floor + px(8)) + px(10)
    if top + medium * 3 > floor then return end
    put(ui, "What makes an operation go well", tx, top, TEXT, head())
    PartSheet.notes(ui, safer(d, s), tx, top + medium + px(8), right - tx, floor)
end

local function drawInstalled(ui, d, s, x, y, w, h)
    local o, small, medium = s.has, high(body()), high(head())
    local top = Sheet.titled(ui, x, y, w, h, s.name, o.strain == 0 and "no strain on your body" or "strain " .. o.strain .. " of the " .. d.load.limit .. " you can carry")
    local tx, right, floor = x + px(18), x + w - px(18), y + h - px(12)
    local side = math.min(px(136), math.floor(h * 0.26))
    ui:drawRect(tx, top, side, side, 0.05, 1, 1, 1)
    if o.item then picture(ui, o.item, tx + px(6), top + px(6), side - px(12), o.off and 0.5 or 1) end
    local ix, c = tx + side + px(16), colourOf(o)
    Sheet.putName(ui, o.implant, ix, top, TEXT, right - ix)
    local ty = top + Sheet.nameHigh() + px(2)
    put(ui, fit(o.settling and percent(o.settle) .. " settled, the rest takes " .. after(o.settleHours) or string.upper(string.sub(o.state, 1, 1)) .. string.sub(o.state, 2) .. (not o.runs and (o.now or 0) > 0 and ", works at " .. percent(o.now) or ""), right - ix, head()), ix, ty, c, head())
    if not o.def then
        PartSheet.notes(ui, noteLines(d, o), tx, top + side + px(14), right - tx, floor)
        return
    end
    ty = ty + medium + px(4)
    put(ui, fit((o.bio and "Grown graft" or "Machine") .. (s.critical and ", hard to reach by yourself" or ""), right - ix), ix, ty, DIM)
    ty = top + side + px(14)
    if o.bio then
        Sheet.bar(ui, tx, ty, right - tx, px(8), o.settle / 100, c)
        ty = ty + px(20)
    else
        drawLadder(ui, o, tx, ty, right - tx)
        ty = ty + ladderHigh() + px(14)
    end
    local buttons = floor - medium - px(6)
    local half = math.floor((right - tx - px(24)) / 2)
    if o.power or o.cond then
        local gx = tx
        if o.power then
            gauge(ui, "Power", o.power, o.off and "saved while off" or o.power <= 0 and "charge it" or o.drain <= 0 and "never runs out" or "lasts " .. lasting(o.power / o.drain), o.power < LOW_POWER and RED or MACHINE, gx, ty, half)
            gx = gx + half + px(24)
        end
        if o.cond then gauge(ui, "Condition", o.cond, o.cond <= 0 and "repair it" or o.wearHours and not o.off and "lasts " .. lasting(o.wearHours) or o.def.legend and not o.off and "mends itself" or "", o.cond < LOW_CONDITION and AMBER or GREEN, gx, ty, half) end
        ty = ty + gaugeHigh() + px(6)
    end
    local under = buttons - small - px(16)
    ty = PartSheet.notes(ui, noteLines(d, o, s.upgrade), tx, ty, right - tx, #countCarried(s) > (s.upgrade and 1 or 0) and under - small - px(6) or under) + px(6)
    drawOthers(ui, d, s, tx, ty, right, under)
    local note, noteColour = drawButtons(ui, d, s, tx, buttons, right - tx)
    put(ui, fit(note, right - tx), tx, buttons - small - px(5), noteColour)
end

local function drawStrain(ui, d, x, y, w, h)
    local load, small, medium = d.load, high(body()), high(head())
    local top = Sheet.titled(ui, x, y, w, h, "Strain on your body", "fitness and strength raise the limit")
    local tx, right = x + px(18), x + w - px(18)
    local tw, most = right - tx, math.max(load.used, load.limit, 1)
    local c = loadColour(load)
    put(ui, load.used .. " of " .. load.limit, tx, top, c, head())
    put(ui, fit(load.used > load.limit and "Too much: stress, pain, and grafts are rejected more easily" or "Room for " .. load.limit - load.used .. " more", tw - px(100)),
        tx + wide(head(), load.used .. " of " .. load.limit) + px(12), top + medium - small - px(2), load.used > load.limit and RED or DIM)
    local by, bh, from = top + medium + px(8), px(14), 0
    ui:drawRect(tx, by, tw, bh, 0.10, 1, 1, 1)
    local parts = {}
    for _, p in ipairs(load.parts) do parts[#parts + 1] = p end
    if load.limbs > 0 then parts[#parts + 1] = { name = "Bionic limbs", strain = load.limbs } end
    for _, p in ipairs(parts) do
        local a, b = math.floor(tw * from / most), math.floor(tw * (from + p.strain) / most)
        local pc = p.o and colourOf(p.o) or Sheet.BLUE
        ui:drawRect(tx + a, by, b - a - 2, bh, p.slot and (p.slot == ui.state.slot or p.slot == ui.state.over) and 1 or 0.65, pc.r, pc.g, pc.b)
        if p.slot then ui:hit("slot", tx + a, by, b - a, bh, p.slot) end
        from = from + p.strain
    end
    if load.used > load.limit then ui:drawRect(tx + math.floor(tw * load.limit / most) - 1, by - px(4), px(2), bh + px(8), 1, 1, 1, 1) end
    local ty, cw = by + bh + px(10), math.floor((tw - px(24)) / 2)
    for i, p in ipairs(parts) do
        local cx, cy = tx + UI.floorMod(i - 1, 2) * (cw + px(24)), ty + math.floor((i - 1) / 2) * (small + px(5))
        if cy + small > y + h - px(6) then break end
        local pc = p.o and colourOf(p.o) or Sheet.BLUE
        ui:drawRect(cx, cy + px(2), px(3), small - px(4), 1, pc.r, pc.g, pc.b)
        put(ui, fit(p.name, cw - px(50)), cx + px(10), cy, p.slot == ui.state.slot and TEXT or DIM)
        putRight(ui, p.strain, cx + cw, cy, TEXT)
    end
end

local function trackLines(g, cell)
    local levels, most = {}, 0
    for level = 1, g.most do
        local labels, lines = {}, {}
        for _, u in ipairs(g.unlocks) do if u.level == level then labels[#labels + 1] = u.name end end
        if level == PATH_LEVEL and #g.paths > 0 then labels[#labels + 1] = "Your path" end
        for _, label in ipairs(labels) do
            for _, line in ipairs(UI.PartPage.wrap(label, cell - px(6), body())) do lines[#lines + 1] = line end
        end
        levels[level], most = lines, math.max(most, #lines)
    end
    return levels, most
end

local function trackHigh(g, w)
    local _, most = trackLines(g, math.floor(w / g.most))
    return high(body()) * (1 + most) + px(26)
end

local function drawTrack(ui, g, x, y, w)
    local small, cell, r = high(body()), math.floor(w / g.most), px(7)
    local mid = y + small + px(6) + r
    ui:drawRect(x + cell / 2, mid - 1, cell * (g.most - 1), 3, 0.2, 1, 1, 1)
    local reach = g.level < g.most and math.min(1, g.xp / g.need) or 0
    ui:drawRect(x + cell / 2, mid - 1, cell * (g.level - 1 + reach), 3, 1, ELF.r, ELF.g, ELF.b)
    for level, lines in ipairs((trackLines(g, cell))) do
        local cx, done, number = x + math.floor(cell * (level - 0.5)), g.level >= level, tostring(level)
        put(ui, number, cx - wide(body(), number) / 2, y, done and ELF or DIM)
        Sheet.dot(ui, cx, mid, done and ELF or OFF)
        for i, line in ipairs(lines) do put(ui, line, cx - wide(body(), line) / 2, mid + r + px(6) + (i - 1) * small, done and TEXT or DIM) end
    end
end

local function reverieButton(ui, g, right, y)
    if not g.reverie then return end
    if g.resting then return putRight(ui, "In Reverie, stay still", right, y, ELF, head()) end
    local bw = wide(head(), "Reverie") + px(20)
    Sheet.button(ui, "Reverie", right - bw, y - px(3), bw, "act", { reverie = true })
end

local function levelLine(g)
    return g.level >= g.most and "the highest level" or math.floor(g.xp) .. " of " .. g.need .. " to level " .. g.level + 1
end

local function drawBlood(ui, d, x, y, w, h)
    local g, small, medium = d.heritage, high(body()), high(head())
    if not g then
        local top = Sheet.titled(ui, x, y, w, h, "Your bloodline", nil)
        put(ui, "Human", x + px(18), top, TEXT, head())
        PartSheet.notes(ui, { { text = "Every implant and graft works in you. Elven blood grows on its own instead.", c = DIM } }, x + px(18), top + medium + px(8), w - px(36), y + h - px(6))
        return
    end
    local top = Sheet.titled(ui, x, y, w, h, "Your bloodline", levelLine(g))
    local tx, right = x + px(18), x + w - px(18)
    put(ui, g.name .. ", level " .. g.level .. " of " .. g.most, tx, top, ELF, head())
    reverieButton(ui, g, right, top)
    drawTrack(ui, g, tx, top + medium + px(10), right - tx)
end

local function drawTraits(ui, g, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "What your blood gives you", "it grows with time outdoors")
    local tx, gap, small, medium = x + px(18), px(8), high(body()), high(head())
    local list = {}
    for _, t in ipairs(g.born) do list[#list + 1] = { t = t, when = "from birth", on = true } end
    for _, t in ipairs(g.unlocks) do list[#list + 1] = { t = t, when = (g.level >= t.level and "level " or "at level ") .. t.level, on = g.level >= t.level } end
    local cw, rows = math.floor((w - px(36) - gap) / 2), math.max(1, math.ceil(#list / 2))
    local tall = math.min(px(96), math.floor((y + h - px(12) - top + gap) / rows) - gap)
    local icon = math.min(px(36), tall - px(12))
    local lines = math.max(1, math.floor((tall - medium - px(10)) / small))
    for i, e in ipairs(list) do
        local cx, cy = tx + UI.floorMod(i - 1, 2) * (cw + gap), top + math.floor((i - 1) / 2) * (tall + gap)
        ui:drawRect(cx, cy, cw, tall, e.on and 0.07 or 0.03, 1, 1, 1)
        ui:drawRect(cx, cy, px(3), tall, e.on and 1 or 0.35, ELF.r, ELF.g, ELF.b)
        if e.t.tex then ui:drawTextureScaledAspect(e.t.tex, cx + px(14), cy + (tall - icon) / 2, icon, icon, e.on and 1 or 0.35, 1, 1, 1) end
        local ix, right = cx + px(26) + icon, cx + cw - px(12)
        local ty = cy + math.max(px(4), (tall - medium - small * 2) / 2)
        local text = e.t.text
        if wide(head(), e.t.name) + wide(body(), e.when) + px(10) <= right - ix then
            putRight(ui, e.when, right, ty + medium - small - px(2), e.on and ELF or OFF)
        else
            text = string.upper(string.sub(e.when, 1, 1)) .. string.sub(e.when, 2) .. ". " .. text
        end
        put(ui, fit(e.t.name, right - ix, head()), ix, ty, e.on and TEXT or DIM, head())
        local wrapped = UI.PartPage.wrap(text, right - ix, body())
        for n = 1, math.min(lines, #wrapped) do
            local line = n == lines and #wrapped > lines and fit(wrapped[n] .. " " .. wrapped[n + 1], right - ix) or wrapped[n]
            put(ui, line, ix, ty + medium + (n - 1) * small, e.on and DIM or OFF)
        end
    end
end

local function drawNow(ui, g, x, y, w, h)
    local top = Sheet.titled(ui, x, y, w, h, "At level " .. g.level, "takes no implants or grafts")
    local tx, tw, gap, small, medium = x + px(18), w - px(36), px(8), high(body()), high(head())
    local cw, tall = math.floor((tw - gap) / 2), medium + small + px(12)
    local function cells(list, c)
        for i, e in ipairs(list) do
            local cx, cy = tx + UI.floorMod(i - 1, 2) * (cw + gap), top + math.floor((i - 1) / 2) * (tall + gap)
            if cy + tall > y + h then break end
            ui:drawRect(cx, cy, cw, tall, 0.05, 1, 1, 1)
            ui:drawRect(cx, cy, px(3), tall, 1, c.r, c.g, c.b)
            put(ui, e[1], cx + px(14), cy + px(5), c, head())
            put(ui, fit(e[2], cw - px(24)), cx + px(14), cy + px(5) + medium, DIM)
        end
        top = top + math.ceil(#list / 2) * (tall + gap) + px(4)
    end
    local function plain(list, c)
        for i, e in ipairs(list) do
            put(ui, fit(e[1] .. " " .. e[2], cw), tx + UI.floorMod(i - 1, 2) * (cw + gap), top + math.floor((i - 1) / 2) * (small + px(4)), c)
        end
        top = top + math.ceil(#list / 2) * (small + px(4)) + px(4)
    end
    local now = { { "+" .. percent(g.lasts), "food and water" }, { "-" .. percent(g.calm), "new panic" }, { "+" .. percent(g.senses), "sight and hearing" } }
    if g.wild then now[#now + 1] = { g.wild .. "x", "closer to animals" } end
    if g.price then top = PartSheet.notes(ui, { { text = "The price: " .. g.price, c = RED } }, tx, top, tw, y + h - px(4)) + px(8) end
    if top + math.ceil(#now / 2) * (tall + gap) - gap > y + h then plain(now, GREEN) else cells(now, GREEN) end
    if not g.after or top + medium + px(6) + tall > y + h then return end
    put(ui, "Next, at level " .. g.level + 1, tx, top, TEXT, head())
    top = top + medium + px(6)
    cells({ { "+" .. percent(g.after.lasts), "food and water" }, { "-" .. percent(g.after.calm), "new panic" } }, OFF)
end

local function pathHigh(ui, p, w)
    local lines = UI.PartPage.wrap(p.text, w - px(64), body())
    return high(head()) + #lines * high(body()) + px(p.open and 28 or 20), lines
end

local function pathsHigh(ui, g, w)
    local tall = Sheet.titleHigh() + px(4)
    for _, p in ipairs(g.paths) do tall = tall + pathHigh(ui, p, w) + px(8) end
    return tall
end

local function drawPaths(ui, g, x, y, w, h)
    local small, medium, mine, open = high(body()), high(head()), nil, false
    for _, p in ipairs(g.paths) do mine, open = p.mine and p or mine, open or p.open end
    local top = Sheet.titled(ui, x, y, w, h, "Your path", mine and "chosen for good" or open and "choose once, for good" or "you choose at level " .. PATH_LEVEL)
    for _, p in ipairs(g.paths) do
        local tall, lines = pathHigh(ui, p, w)
        local c = p.mine and ELF or OFF
        ui:drawRect(x + px(18), top, w - px(36), tall, p.mine and 0.10 or 0.05, 1, 1, 1)
        ui:drawRect(x + px(18), top, px(3), tall, p.mine and 1 or 0.6, c.r, c.g, c.b)
        put(ui, p.name, x + px(32), top + px(8), p.mine and ELF or (mine and OFF or TEXT), head())
        for i, line in ipairs(lines) do put(ui, line, x + px(32), top + px(p.open and 18 or 10) + medium + (i - 1) * small, mine and not p.mine and OFF or DIM) end
        if p.open then
            local sure = ui.state.path == p.id
            local label = sure and "Yes, for good" or "Choose"
            local cw = wide(head(), label) + px(20)
            Sheet.button(ui, label, x + w - px(30) - cw, top + px(6), cw, "act", sure and { path = p.id } or { askPath = p.id })
        end
        top = top + tall + px(8)
    end
end

local function drawElf(ui, d, w, h)
    local g, gap = d.heritage, px(GAP)
    local figure = math.min(math.floor(w * 0.3), math.floor(h * 0.56))
    local f = Sheet.stand(ui, 0, 0, figure, h)
    Mannequin.draw(ui, f, {}, nil, GLASS)
    local x = figure + px(30)
    local bw = w - x
    local tx, right = x + px(18), w - px(18)
    local tall = Sheet.titleHigh() + Sheet.nameHigh() + px(16) + trackHigh(g, right - tx) + px(6)
    local top = Sheet.titled(ui, x, 0, bw, tall, "Your bloodline", levelLine(g))
    Sheet.putName(ui, g.name .. ", level " .. g.level .. " of " .. g.most, tx, top, ELF, right - tx - px(160))
    reverieButton(ui, g, right, top + px(4))
    drawTrack(ui, g, tx, top + Sheet.nameHigh() + px(12), right - tx)
    local y, left = tall + gap, math.floor(bw * 0.56)
    drawTraits(ui, g, x, y, left, h - y)
    local rx, rw, now = x + left + gap, bw - left - gap, math.min(math.floor((h - y - gap) * 0.54), h - y - gap - pathsHigh(ui, g, bw - left - gap))
    drawNow(ui, g, rx, y, rw, now)
    drawPaths(ui, g, rx, y + now + gap, rw, h - y - now - gap)
end

local function chosen(d, id)
    local best, rank = d.slots[1], -1
    for _, s in ipairs(d.slots) do
        if s.id == id then return s end
        local o = s.has
        local r = o and (colourOf(o) == RED and 5 or colourOf(o) == AMBER and 4 or 2) or s.carried and 3 or 0
        if r > rank then best, rank = s, r end
    end
    return best
end

function Board.draw(ui, d)
    local w, h, gap = ui.width, ui.height, px(GAP)
    if getTimestampMs() - (ui.state.actedAt or 0) > FORGET_MS then ui.state.sure, ui.state.path = nil, nil end
    if d.noImplants and d.count == 0 then return drawElf(ui, d, w, h) end
    ui.state.over = underMouse(ui)
    local s = chosen(d, ui.state.slot)
    ui.state.slot = ui.state.slot and s.id
    local left = math.floor(w * 0.62)
    local shown = ui.state.slot
    ui.state.slot = s.id
    drawPlaces(ui, d, left, h)
    local x, bw, small = left + gap + px(6), w - left - gap - px(6), high(body())
    local strain = Sheet.titleHigh() + high(head()) + px(38) + math.max(1, math.ceil((#d.load.parts + (d.load.limbs > 0 and 1 or 0)) / 2)) * (small + px(5))
    local blood = Sheet.titleHigh() + high(head()) + (d.heritage and small * 4 + px(48) or small * 2 + px(22))
    local first = h - strain - blood - gap * 2
    if first < px(420) then blood, first = 0, h - strain - gap end
    if first < px(330) then strain, first = 0, h end
    if s.has then drawInstalled(ui, d, s, x, 0, bw, first) else drawFits(ui, d, s, x, 0, bw, first) end
    if strain > 0 then drawStrain(ui, d, x, first + gap, bw, strain) end
    if blood > 0 then drawBlood(ui, d, x, first + strain + gap * 2, bw, blood) end
    ui.state.slot = shown
end

function Board.act(ui, data)
    local C, player, state, now = RVFBody.Client, ui.player, ui.state, getTimestampMs()
    if data.more then state.more, state.moreOf = data.more, data.slot return end
    if now - (state.actedAt or 0) < DOUBLE_MS then return end
    state.actedAt = now
    if data.ask then state.sure, state.slot = data.ask, data.ask return end
    if data.askPath then state.path = data.askPath return end
    state.sure, state.path = nil, nil
    if data.toggle then C.toggle(player, data.toggle)
    elseif data.charge then C.charge(player)
    elseif data.reverie then C.reverie(player)
    elseif data.path then C.chooseBranch(player, data.path)
    elseif UI.Health.busy(player) then return
    elseif data.repair then C.repair(player, data.repair)
    elseif data.remove then C.queueSurgery(player, player, nil, data.remove, "remove")
    elseif data.install then C.queueSurgery(player, player, data.install, data.slot, "install") end
end

function Page.click(ui, h)
    if h.kind ~= "slot" then return false end
    ui.state.slot, ui.state.sure = h.data, nil
    return true
end

return Board
