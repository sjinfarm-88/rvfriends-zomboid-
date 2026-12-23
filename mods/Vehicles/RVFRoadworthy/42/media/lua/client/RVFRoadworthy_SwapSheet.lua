require "RVFRoadworthy_Sheet"
require "RVFRoadworthy_Hoist"

-- The swap screen: every engine that fits this truck, what each one takes and what the truck becomes with it
local R = RVFRoadworthy
local Swap, Hoist, Jobs, Rig, Sheet, Lifts = R.Swap, R.Hoist, R.Jobs, R.Rig, R.Sheet, R.Lifts
RVFRoadworthySwapSheet = Sheet:derive("RVFRoadworthySwapSheet")
local Screen = RVFRoadworthySwapSheet
R.SwapSheet = Screen

local ENGINES = { "i4_23", "v6_29", "v6_30", "v6_40", "v8_50", "d4_39", "d8_73" }
local CARD = { x = 70, y = 176, w = 1660, h = 206, gap = 12, picture = { 158, 120 } }
local ART = { x = 420, y = 396, w = 1310, h = 471, unit = 1310 / 940, top = 286 }
local TAG = { x = 70, y = 424, w = 330, h = 72, gap = 14, most = 5 }
local JOBS = { x = 70, y = 884, w = 1660, h = 306, top = 58, row = 40, column = 830 }
local NEAR = { x = 70, y = 1204, w = 1660, h = 156, top = 48, row = 52, rows = 2, button = 290 }
local SIDE = { x = 1770, y = 70, w = 710, h = 1290, pad = 34, button = 70, need = 52 }
local REFRESH_MS = 250
local POUNDS = 2.20462

-- Where each job shows on the drawing, in its own pixels
local SPOTS = { mounts = { 170, 519 }, firewall = { 268, 440 }, gearbox = { 316, 498 }, springs = { 184, 546 }, cooling = { 91, 486 },
    exhaust = { 290, 560 }, fuel = { 540, 522 }, wiring = { 119, 430 } }

local INK, QUIET = { 0.93, 0.91, 0.88 }, { 0.64, 0.64, 0.61 }
local PANEL, DARK = { 0.086, 0.094, 0.102 }, { 0.1, 0.08, 0.03 }
local RED, AMBER, GREEN = { 0.94, 0.33, 0.25 }, { 0.94, 0.69, 0.3 }, { 0.58, 0.78, 0.52 }
local COLOURS = { done = GREEN, open = AMBER, later = QUIET }
local SKILLS = { { "mechanics", "Mechanics" }, { "welding", "MetalWelding" }, { "electricity", "Electricity" } }

local function text(key, ...)
    return getText("IGUI_RVFRoadworthy_" .. key, ...)
end

local function art(name)
    return getTexture("media/ui/RVFRoadworthy/rvfr_swap_" .. name .. ".png")
end

local function inside(box, x, y)
    return box and x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h
end

local function tall(font)
    return getTextManager():getFontHeight(font)
end

local function wide(string, font)
    return getTextManager():MeasureStringX(font, string)
end

-- What fits this truck, the engine it has now left out unless it has none
local function choices(vehicle, snap)
    local engines, factory = Swap.engines(vehicle)
    local list = {}
    local built = snap.built or snap.fitted or factory
    for _, id in ipairs(ENGINES) do
        local recipe = engines[id] and Swap.recipeFor(built, factory, id)
        if recipe then list[#list + 1] = { id = id, engine = engines[id], recipe = recipe, hours = math.floor(Swap.hours(recipe) + 0.5), now = id == built and snap.fitted ~= "none" } end
    end
    return list, engines[built]
end

local function steps(plan, chosen, snap, player)
    local list = {}
    local planned = plan and plan.to == chosen.id
    local done = planned and plan.done or { out = snap.fitted == "none" or nil }
    local state = { swap = { recipe = chosen.recipe, done = done } }
    for _, step in ipairs(Swap.STEPS) do
        if Swap.RECIPES[chosen.recipe].hours[step.id] then
            local id = Swap.id(chosen.recipe, step.id)
            local part = done[step.id] and 1 or planned and snap.work and snap.work[id] or 0
            list[#list + 1] = {
                id = id, step = step.id, name = text("Job_swap_" .. step.id), optional = step.optional, part = part,
                hours = Jobs.hours(id, Jobs.level(player, id)),
                state = done[step.id] and "done" or Swap.open(state, step) and "open" or "later",
            }
        end
    end
    return list
end

local function amount(bag, need)
    if need.partly then return bag:getUsesTypeRecurse(need.type) end
    return bag:getItemCountRecurse(need.type)
end

-- Tools are shared by all the jobs, parts add up
local function things(list, kind, bag)
    local found, order = {}, {}
    for _, job in ipairs(list) do
        for _, need in ipairs(job.state ~= "done" and Jobs.needs(job.id, kind) or {}) do
            local sum = found[need.type]
            if not sum then
                sum = { type = need.type, count = 0, partly = need.partly, usedUp = need.usedUp }
                found[need.type] = sum
                order[#order + 1] = sum
            end
            sum.count = need.usedUp and sum.count + need.count or math.max(sum.count, need.count)
        end
    end
    for _, sum in ipairs(order) do
        local script, count = getScriptManager():FindItem(sum.type), math.ceil(sum.count)
        local name = getItemNameFromFullType(sum.type)
        sum.name = sum.partly and text("Swap_Uses", name, tostring(count)) or count > 1 and name .. " x" .. count or name
        sum.icon, sum.have = script and script:getNormalTexture(), amount(bag, sum) >= sum.count
    end
    return order
end

local function needs(list, chosen, snap, player, look)
    local out, lifts, brings = {}, false, false
    for _, job in ipairs(list) do
        local hoist = job.state ~= "done" and R.SERVICES[job.id].hoist
        lifts, brings = lifts or hoist and true or false, brings or hoist == "brings"
    end
    if lifts then out[1] = { name = text("Swap_Hoist"), icon = getTexture("Item_RVFRoadworthy_EngineHoist"), have = #look.hoists > 0 } end
    if brings then
        out[#out + 1] = { name = Hoist.name(chosen.id), icon = getTexture("Item_RVFRoadworthy_LooseEngine"), have = Hoist.wanted(look, chosen.id) ~= nil }
    end
    for _, skill in ipairs(SKILLS) do
        local wanted, perk = Swap.RECIPES[chosen.recipe].skills[skill[1]], Perks[skill[2]]
        if wanted then out[#out + 1] = { name = text("SkillLevel", perk:getName(), tostring(wanted)), have = player:getPerkLevel(perk) >= wanted } end
    end
    for _, thing in ipairs(things(list, snap.kind, player:getInventory())) do out[#out + 1] = thing end
    return out
end

local function compare(now, new)
    local function row(key, a, b, better)
        return { text("Swap_" .. key), Rig.grouped(a), Rig.grouped(b), a == b and INK or (b > a) == better and GREEN or RED }
    end
    local diesel, gasoline = text("Swap_Diesel"), text("Swap_Gasoline")
    return {
        row("Horsepower", now.hp, new.hp, true), row("Torque", now.lbft, new.lbft, true), row("Weight", now.kg * POUNDS, new.kg * POUNDS, false),
        { text("Swap_Fuel"), now.fuel == "diesel" and diesel or gasoline, new.fuel == "diesel" and diesel or gasoline, INK },
    }
end

local function hoursOf(hours)
    local whole = math.max(1, math.floor(hours + 0.5))
    return whole == 1 and text("Hour") or text("Hours", tostring(whole))
end

local function clock(hours)
    return Rig.clock(math.max(1, math.floor(hours * getGameTime():getMinutesPerDay() / 24 + 0.5)))
end

function Screen:pick(id)
    self.engine, self.readAt = id, nil
end

function Screen:refresh()
    local ms = getTimestampMs()
    if self.readAt and ms - self.readAt < REFRESH_MS then return end
    local snap = R.Client.of(self.vehicle)
    R.Client.ask(self.player, self.vehicle)
    if not snap then return end
    self.readAt = ms
    local plan, now = snap.swap, nil
    self.choices, now = choices(self.vehicle, snap)
    self.chosen = nil
    for _, choice in ipairs(self.choices) do
        if choice.id == (self.engine or plan and plan.to) then self.chosen = choice end
    end
    self.chosen = self.chosen or self.choices[#self.choices]
    self.engine = self.chosen.id
    self.planned = plan and plan.to == self.engine
    self.locked = plan and not self.planned and (plan.old or Swap.begun(plan)) and Hoist.name(plan.to) or nil
    self.canDrop = self.planned and not plan.done.out and not Swap.begun(plan)
    self.work = steps(plan, self.chosen, snap, self.player)
    self.near, self.look = Lifts.around(self.vehicle)
    self.needed = needs(self.work, self.chosen, snap, self.player, self.look)
    self.table = compare(now, self.chosen.engine)
    self.name = text("Swap_Title", self.chosen.engine.name)
    self.facts = text("Swap_ComesOut", Rig.name(self.vehicle), now.name)
    self.bay = (not plan and snap.fitted ~= "none" or self.planned and plan.done.fit) and 1 or 0.6
    local left = 0
    for _, job in ipairs(self.work) do left = left + job.hours * (1 - job.part) end
    self.time = text("Swap_Hours", tostring(math.max(1, math.floor(left + 0.5))), clock(left), clock(left / 2))
end

function Screen:drawCards()
    local s = self.scale
    local w = (CARD.w - (#self.choices - 1) * CARD.gap) / #self.choices
    self.cards = {}
    for i, choice in ipairs(self.choices) do
        local box = self:box({ x = CARD.x + (i - 1) * (w + CARD.gap), y = CARD.y, w = w, h = CARD.h })
        box.id = choice.id
        self.cards[i] = box
        local on = choice.id == self.engine
        self:rounded(box.x, box.y, box.w, box.h, 10 * s, PANEL, 0.92)
        if on then
            self:rounded(box.x, box.y, box.w, box.h, 10 * s, AMBER, 0.14)
        elseif inside(box, self:getMouseX(), self:getMouseY()) then
            self:rounded(box.x, box.y, box.w, box.h, 10 * s, INK, 0.07)
        end
        self:outline(box.x, box.y, box.w, box.h, 10 * s, on and AMBER or { 0.25, 0.27, 0.28 })
        local pw, ph = CARD.picture[1] * s, CARD.picture[2] * s
        self:drawTextureScaled(art("engine_" .. choice.id), box.x + (box.w - pw) / 2, box.y + 8 * s, pw, ph, 1, 1, 1, 1)
        local y = box.y + box.h - tall(self.small) - tall(self.body) - 12 * s
        self:write(self:short(choice.engine.name, self.body, box.w - 16 * s), box.x + box.w / 2, y, self.body, INK, "centre")
        self:write(choice.now and text("Swap_Now") or hoursOf(choice.hours), box.x + box.w / 2, y + tall(self.body) + 2 * s, self.small,
            choice.now and GREEN or QUIET, "centre")
    end
end

function Screen:jobAt(x, y)
    for _, list in ipairs({ self.bars or {}, self.tags or {} }) do
        for _, box in ipairs(list) do
            if inside(box, x, y) then return box.job end
        end
    end
    return nil
end

local function heaviest(list)
    local out = {}
    for _, job in ipairs(list) do
        if SPOTS[job.step] then out[#out + 1] = job end
    end
    table.sort(out, function(a, b)
        if a.hours ~= b.hours then return a.hours > b.hours end
        return a.id < b.id
    end)
    while #out > TAG.most do out[#out] = nil end
    table.sort(out, function(a, b) return SPOTS[a.step][2] < SPOTS[b.step][2] end)
    return out
end

function Screen:drawTruck()
    local s, area = self.scale, self:box(ART)
    local function layer(name, colour, alpha)
        self:drawTextureScaled(art(name), area.x, area.y, area.w, area.h, alpha, colour[1], colour[2], colour[3])
    end
    local white, over = { 1, 1, 1 }, self:jobAt(self:getMouseX(), self:getMouseY())
    layer("truck", white, 1)
    layer("in_" .. self.engine, white, self.bay)
    local shown = heaviest(self.work)
    for _, job in ipairs(shown) do
        if job ~= over then layer("on_" .. job.step, COLOURS[job.state], over and 0.18 or 0.6) end
    end
    if over and SPOTS[over.step] then layer("on_" .. over.step, COLOURS[over.state], 1) end
    self.tags = {}
    for i, job in ipairs(shown) do
        local box = self:box({ x = TAG.x, y = TAG.y + (i - 1) * (TAG.h + TAG.gap), w = TAG.w, h = TAG.h })
        box.job = job
        self.tags[i] = box
        self:drawTag(box, area, job, job == over)
    end
end

function Screen:drawTag(box, area, job, hot)
    local s, colour, spot = self.scale, COLOURS[job.state], SPOTS[job.step]
    local x, y = area.x + spot[1] * ART.unit * s, area.y + (spot[2] - ART.top) * ART.unit * s
    local dot = getTexture("media/ui/RVFRoadworthy/rvfr_dot.png")
    self:drawLine(dot, box.x + box.w, box.y + box.h / 2, x, y, 2, hot and 1 or 0.7, colour[1], colour[2], colour[3])
    self:drawTextureScaled(getTexture("media/ui/RVFRoadworthy/rvfr_spot.png"), x - 9 * s, y - 9 * s, 18 * s, 18 * s, 1, colour[1], colour[2], colour[3])
    self:rounded(box.x, box.y, box.w, box.h, 8 * s, PANEL, 0.95)
    self:fill(box.x, box.y + 10 * s, math.max(2, 4 * s), box.h - 20 * s, colour, 1)
    local gap = (box.h - 2 * tall(self.small)) / 3
    self:write(self:short(job.name, self.small, box.w - 32 * s), box.x + 18 * s, box.y + gap, self.small, INK)
    self:write(self:short(text("Swap_Tag_" .. job.step), self.small, box.w - 32 * s), box.x + 18 * s, box.y + 2 * gap + tall(self.small), self.small, colour)
    if hot then self:outline(box.x, box.y, box.w, box.h, 8 * s, colour) end
end

function Screen:drawJobs()
    local s, area, most = self.scale, self:box(JOBS), 1
    self:panel(area, 0.86)
    self:write(self:short(self.time, self.small, area.w - 60 * s), area.x + 30 * s, area.y + 18 * s, self.small, AMBER)
    for _, job in ipairs(self.work) do most = math.max(most, job.hours) end
    self.bars = {}
    local half = math.ceil(#self.work / 2)
    for i, job in ipairs(self.work) do
        local column, row = i > half and 1 or 0, (i - 1) % half
        local box = { x = area.x + (24 + column * (JOBS.column - 12)) * s, y = area.y + (JOBS.top + row * JOBS.row) * s,
            w = (JOBS.column - 48) * s, h = (JOBS.row - 2) * s, job = job }
        self.bars[i] = box
        if inside(box, self:getMouseX(), self:getMouseY()) then self:rounded(box.x, box.y, box.w, box.h, 6 * s, INK, 0.08) end
        local y, mid = box.y + (box.h - tall(self.body)) / 2, box.x + 420 * s
        self:write(self:short(job.name, self.body, 396 * s), box.x + 10 * s, y, self.body, job.state == "later" and QUIET or INK)
        local full = (box.w - 550 * s) * job.hours / most
        local thick = math.max(4, 8 * s)
        local by = box.y + (box.h - thick) / 2
        self:rounded(mid, by, math.max(thick, full), thick, thick / 2, COLOURS[job.state], job.state == "later" and 0.45 or 0.35)
        if job.part > 0 then self:rounded(mid, by, math.max(thick, full * job.part), thick, thick / 2, COLOURS[job.state], 1) end
        local word = job.state == "done" and text("Swap_Done") or hoursOf(job.hours)
        self:write(word, box.x + box.w - 10 * s, y, self.body, COLOURS[job.state], "right")
    end
end

function Screen:drawNear()
    local s, area = self.scale, self:box(NEAR)
    self:panel(area, 0.86)
    self:write(text("Swap_Near"), area.x + 30 * s, area.y + 16 * s, self.small, AMBER)
    self.offers = {}
    if #self.near == 0 then
        local font = self.small
        return self:write(self:short(text("Swap_NoneNear", self.chosen.engine.name, text("Swap_From_" .. self.engine)), font, area.w - 60 * s),
            area.x + 30 * s, area.y + NEAR.top * s + 14 * s, font, QUIET)
    end
    self.scroll = math.max(0, math.min(self.scroll, #self.near - NEAR.rows))
    if #self.near > NEAR.rows then self:write(text("More", tostring(#self.near - NEAR.rows)), area.x + area.w - 30 * s, area.y + 16 * s, self.small, QUIET, "right") end
    for row = 1, math.min(NEAR.rows, #self.near) do
        local entry, y = self.near[row + self.scroll], area.y + (NEAR.top + (row - 1) * NEAR.row) * s
        local works, h = Lifts.works(self.player, entry, self.look), (NEAR.row - 6) * s
        local x = area.x + area.w - 24 * s - #works * (NEAR.button + 10) * s
        self:drawTextureScaledAspect(art("engine_" .. entry.engine.id), area.x + 24 * s, y - 2 * s, 62 * s, h + 4 * s, 1, 1, 1, 1)
        local where = Lifts.name(entry) .. "   " .. text("Swap_On_" .. entry.on)
        self:write(self:short(where, self.small, x - area.x - 110 * s), area.x + 98 * s, y + (h - tall(self.small)) / 2, self.small, INK)
        for i, offer in ipairs(works) do
            local box = { x = x + ((i - 1) * (NEAR.button + 10) + 10) * s, y = y, w = NEAR.button * s, h = h, offer = offer }
            self.offers[#self.offers + 1] = box
            local hot = not offer.why and inside(box, self:getMouseX(), self:getMouseY())
            self:rounded(box.x, box.y, box.w, box.h, 6 * s, INK, hot and 0.18 or 0.08)
            self:write(self:short(offer.label, self.small, box.w - 16 * s), box.x + box.w / 2, y + (h - tall(self.small)) / 2, self.small,
                offer.why and QUIET or hot and AMBER or INK, "centre")
        end
    end
end

-- The whole reason why something can't be done, beside the pointer
function Screen:drawWhy()
    for _, box in ipairs(self.offers or {}) do
        if inside(box, self:getMouseX(), self:getMouseY()) then
            local s, said = self.scale, box.offer.why or text("Takes", tostring(box.offer.minutes))
            local w, h = wide(said, self.small) + 28 * s, tall(self.small) + 18 * s
            local x = math.min(box.x, self.left + 2560 * s - w - 10 * s)
            self:rounded(x, box.y - h - 6 * s, w, h, 6 * s, PANEL, 1)
            self:outline(x, box.y - h - 6 * s, w, h, 6 * s, QUIET)
            self:write(said, x + 14 * s, box.y - h + 3 * s, self.small, box.offer.why and RED or INK)
        end
    end
end

function Screen:drawTable(x, y, w)
    local s, thenAt = self.scale, 150 * self.scale
    self:write(text("Swap_After"), x, y, self.small, AMBER)
    self:write(text("Swap_NowWord"), x + w - thenAt, y, self.small, QUIET, "right")
    self:write(text("Swap_ThenWord"), x + w, y, self.small, QUIET, "right")
    y = y + tall(self.small) + 8 * s
    for _, row in ipairs(self.table) do
        self:fill(x, y - 2 * s, w, 1, INK, 0.12)
        self:write(row[1], x, y, self.body, INK)
        self:write(row[2], x + w - thenAt, y, self.body, QUIET, "right")
        self:write(row[3], x + w, y, self.body, row[4], "right")
        y = y + tall(self.body) + 7 * s
    end
    return y
end

function Screen:drawNeeds(x, y, w, bottom)
    local s, columns = self.scale, 2
    local cell, rows = (w - 12 * s) / columns, math.ceil(#self.needed / columns)
    local h = math.min(SIDE.need * s, (bottom - y) / rows - 5 * s)
    for i, need in ipairs(self.needed) do
        local bx, by = x + (i > rows and cell + 12 * s or 0), y + (i - 1) % rows * (h + 5 * s)
        self:rounded(bx, by, cell, h, 6 * s, INK, need.have and 0.07 or 0.04)
        self:fill(bx, by, math.max(2, 4 * s), h, need.have and GREEN or RED, 1)
        local from = 16 * s
        if need.icon then
            self:drawTextureScaledAspect(need.icon, bx + 12 * s, by + 4 * s, h - 8 * s, h - 8 * s, need.have and 1 or 0.5, 1, 1, 1)
            from = h + 12 * s
        end
        self:write(self:short(need.name, self.body, cell - from - 10 * s), bx + from, by + (h - tall(self.body)) / 2, self.body, need.have and INK or QUIET)
    end
end

function Screen:drawMain(x, y, w)
    local s, h = self.scale, SIDE.button * self.scale
    local drop = self.canDrop and w * 0.36 or 0
    self.drop = self.canDrop and { x = x, y = y, w = drop - 12 * s, h = h } or nil
    self.button = { x = x + drop, y = y, w = w - drop, h = h }
    local function button(box, word, ready, main)
        local hot = ready and inside(box, self:getMouseX(), self:getMouseY())
        self:rounded(box.x, box.y, box.w, box.h, 8 * s, ready and main and AMBER or INK, ready and main and (hot and 1 or 0.9) or hot and 0.2 or 0.1)
        self:write(self:short(word, self.body, box.w - 24 * s), box.x + box.w / 2, box.y + (h - tall(self.body)) / 2, self.body, ready and main and DARK or QUIET, "centre")
    end
    if self.drop then button(self.drop, text("Swap_Drop"), true, false) end
    button(self.button, self.locked and text("Swap_Busy", self.locked) or text(self.planned and "Swap_Next" or "Swap_Plan"), not self.locked, true)
end

function Screen:drawSide()
    local s, area = self.scale, self:box(SIDE)
    self:panel(area, 0.92)
    local x, w = area.x + SIDE.pad * s, area.w - 2 * SIDE.pad * s
    local y = self:drawTable(x, area.y + 28 * s, w)
    local bottom = area.y + area.h - (SIDE.button + 34) * s
    y = self:paragraph(text("Swap_From", self.chosen.engine.name, text("Swap_From_" .. self.engine)), x, y + 14 * s, w, self.small, QUIET)
    y = self:heading("YouNeed", x, y + 16 * s)
    self:drawNeeds(x, y, w, bottom - 14 * s)
    self:drawMain(x, bottom, w)
end

function Screen:render()
    if not self.chosen then return end
    local s = self.scale
    local x = self.left + 80 * s
    self:write(self:short(self.name, self.title, 1500 * s), x, self.top + 66 * s, self.title, INK)
    self:write(self:short(self.facts, self.body, 1600 * s), x, self.top + 66 * s + tall(self.title) + 4 * s, self.body, QUIET)
    self:drawCards()
    self:drawTruck()
    self:drawJobs()
    self:drawNear()
    self:drawSide()
    self:drawClose()
    self:drawWhy()
end

function Screen:leave(job)
    self:close()
    Sheet.show(self.player, self.vehicle).chosen = job and self.vehicle:getId() .. job.id or nil
end

function Screen:nextJob()
    for _, job in ipairs(self.work) do
        if job.state == "open" and not job.optional then return job end
    end
    for _, job in ipairs(self.work) do
        if job.state == "open" then return job end
    end
end

function Screen:onMouseDown(x, y)
    if inside(self.cross, x, y) then
        self:leave()
        return true
    end
    if not self.chosen then return true end
    for _, card in ipairs(self.cards or {}) do
        if inside(card, x, y) then self:pick(card.id) end
    end
    for _, box in ipairs(self.offers or {}) do
        if inside(box, x, y) and not box.offer.why then
            self:close()
            box.offer.run()
            return true
        end
    end
    local over = self.planned and self:jobAt(x, y)
    if over and over.state == "open" then
        self:leave(over)
    elseif inside(self.drop, x, y) then
        R.Client.send(self.player, "cancelSwap", self.vehicle)
    elseif inside(self.button, x, y) and not self.locked then
        if self.planned then
            self:leave(self:nextJob())
        else
            R.Client.send(self.player, "planSwap", self.vehicle, { engine = self.engine })
        end
    end
    return true
end

function Screen:onRightMouseUp()
    self:leave()
    return true
end

function Screen:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:leave() end
end

function Screen.show(player, vehicle)
    return Sheet.put(Screen:new(player, vehicle))
end
