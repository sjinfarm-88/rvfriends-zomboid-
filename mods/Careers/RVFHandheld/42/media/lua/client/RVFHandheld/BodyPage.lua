require "RVFHandheld/PageKit"
require "RVFHandheld/Worn"

local H = RVFHandheld
local Draw, Glass, Pages, Me = H.Draw, H.Glass, H.Pages, H.Me
local Worn = H.Worn
local C = Glass.color

local BLOCKS = 16
local SUPPLIES = { { id = "bandages", icon = "want-bandages", types = { "Base.Bandage", "Base.AlcoholBandage", "Base.RippedSheets", "Base.AlcoholRippedSheets" } },
    { id = "sutures", icon = "want-stitches", types = { "Base.SutureNeedle", "Base.SutureNeedleHolder" } }, { id = "painkillers", icon = "want-antibiotics", types = { "Base.Pills" } },
    { id = "germs", icon = "want-germs", types = { "Base.Disinfectant", "Base.AlcoholWipes" } }, { id = "antibiotics", icon = "antibiotics", types = { "Base.Antibiotics" } },
    { id = "splints", icon = "bone", types = { "Base.Splint" } } }

local FIGURE_W, FIGURE_H = 512, 1024
local SPOTS = { Head = { 256, 85 }, Neck = { 256, 165 }, Torso_Upper = { 256, 240 }, Torso_Lower = { 256, 385 }, Groin = { 256, 500 }, UpperArm_L = { 343, 260 }, UpperArm_R = { 169, 260 },
    ForeArm_L = { 380, 425 }, ForeArm_R = { 130, 425 }, Hand_L = { 388, 555 }, Hand_R = { 124, 555 }, UpperLeg_L = { 326, 620 }, UpperLeg_R = { 188, 620 }, LowerLeg_L = { 320, 850 }, LowerLeg_R = { 190, 850 },
    Foot_L = { 325, 980 }, Foot_R = { 187, 980 } }

local pictures = {}

local function drawFigure(panel, x, y, w, h)
    local name = panel.player:isFemale() and "f" or "m"
    pictures[name] = pictures[name] or getTexture("media/ui/RVFHandheld/figure-" .. name .. ".png")
    if not pictures[name] then return end
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    panel:drawTextureScaled(pictures[name], left, top, wide, high, 1, 1, 1, 1)
end

local LABEL_STEP, LABEL_W, LABEL_H = 78, 190, 56

local function doCross(a, b, edge)
    local function height(label, at) return label.cy + (label.at + LABEL_H / 2 - label.cy) * (at - label.cx) / (edge - label.cx) end
    local from = edge > a.cx and math.max(a.cx, b.cx) or math.min(a.cx, b.cx)
    return (height(a, from) - height(b, from)) * (a.at - b.at) < 0
end

local function uncross(column, edge)
    for _ = 1, #column do
        local isDone = true
        for i = 1, #column do
            for j = i + 1, #column do
                if doCross(column[i], column[j], edge) then column[i].at, column[j].at, isDone = column[j].at, column[i].at, false end
            end
        end
        if isDone then return end
    end
end

local function placeLabels(marks, left, top, k, x, y, w, h)
    local columns = { left = {}, right = {} }
    for _, mark in ipairs(marks) do
        local spot = SPOTS[mark.part] or SPOTS.Torso_Upper
        local side = spot[1] > FIGURE_W / 2 and "right" or spot[1] < FIGURE_W / 2 and "left" or #columns.right < #columns.left and "right" or "left"
        columns[side][#columns[side] + 1] = { mark = mark, side = side, cx = left + spot[1] * k, cy = top + spot[2] * k }
    end
    local labels = {}
    for side, column in pairs(columns) do
        table.sort(column, function(a, b) return a.cy < b.cy end)
        local step = math.min(LABEL_STEP, h / math.max(1, #column))
        local above = y - step
        for _, label in ipairs(column) do
            label.at = math.max(label.cy - LABEL_H / 2, above + step)
            above = label.at
        end
        local below = y + h - LABEL_H + step
        for i = #column, 1, -1 do
            column[i].at = math.min(column[i].at, below - step)
            below = column[i].at
        end
        uncross(column, side == "right" and x + w - LABEL_W or x + LABEL_W)
        for _, label in ipairs(column) do labels[#labels + 1] = label end
    end
    return labels
end

local function drawMarks(marks, empty)
    return function(panel, x, y, w, h)
        local k = (h - 6) / FIGURE_H
        local wide = FIGURE_W * k
        local left, top = x + (w - wide) / 2, y + 3
        drawFigure(panel, left, top, wide, h - 6)
        local labels = placeLabels(marks, left, top, k, x, y, w, h)
        for _, label in ipairs(labels) do
            local mark, isRight = label.mark, label.side == "right"
            local edge = isRight and x + w - LABEL_W or x + LABEL_W
            local at, align = isRight and edge + 6 or edge - 6, not isRight and "right" or nil
            local ink = (mark.isOn or mark.action and Glass.isOver(panel, isRight and edge or x, label.at, LABEL_W, LABEL_H)) and C.high or C.ink
            Glass.line(panel, label.cx, label.cy, edge, label.at + LABEL_H / 2, mark.isOn and 3 or 2, ink)
            Glass.text(panel, "head", 23, mark.name:upper(), at, label.at, ink, align, LABEL_W - 10)
            Glass.text(panel, "body", 21, mark.state:upper(), at, label.at + 30, mark.ink, align, LABEL_W - 10)
            if mark.action then Glass.hit(panel, isRight and edge or x, label.at, LABEL_W, LABEL_H, mark.action) end
        end
        for _, label in ipairs(labels) do
            local isOn = label.mark.isOn
            Glass.disc(panel, label.cx, label.cy, isOn and 17 or 13, isOn and C.high or C.ink)
            Glass.disc(panel, label.cx, label.cy, 10, label.mark.ink)
        end
        if #marks == 0 then Glass.text(panel, "head", 25, empty, x + w - 10, y, C.good, "right", 260) end
    end
end

local WOUND_ICONS = { bleeding = "blood", bullet = "want-shells", glass = "glass", deep = "want-stitches", bite = "danger", dirty = "want-bandages", infected = "want-germs", fracture = "bone", burn = "burn", cut = "cut", scratch = "cut",
    sore = "need-wind" }

local function supplies(player)
    local out, bag = {}, player:getInventory()
    for i, supply in ipairs(SUPPLIES) do
        local count = 0
        for _, fullType in ipairs(supply.types) do count = count + bag:getItemCountRecurse(fullType) end
        out[i] = { id = supply.id, icon = supply.icon, name = H.text("supply_" .. supply.id), note = tostring(count), ink = count == 0 and C.line or nil, count = count }
    end
    return out
end

local CURES = { bleeding = "bandages", deep = "sutures", bite = "bandages", dirty = "bandages", infected = "germs", fracture = "splints", burn = "bandages", cut = "bandages" }

local function care(wound, counts)
    if wound.isTended then return H.text(wound.id == "fracture" and "Splinted" or "Bandaged"), C.good end
    local cure = CURES[wound.id]
    local lacks = cure and counts[cure] == 0
    return H.text(lacks and "need_" .. cure or "cure_" .. wound.id), (lacks or wound.isUrgent) and C.bad or C.high
end

local function counts(player)
    local out = {}
    for _, supply in ipairs(supplies(player)) do out[supply.id] = supply.count end
    return out
end

local function drawWounds(wounds, player)
    local marks, have = {}, counts(player)
    for i, wound in ipairs(wounds) do
        local state, ink = care(wound, have)
        marks[i] = { part = wound.part, name = wound.name, state = wound.isTended and state or H.text("wound_" .. wound.id), ink = ink }
    end
    return drawMarks(marks, H.text("AllWell"))
end

local function rows(wounds, player)
    local out, have = {}, counts(player)
    for i, wound in ipairs(wounds) do
        local state, ink = care(wound, have)
        out[i] = { icon = WOUND_ICONS[wound.id], iconInk = wound.isUrgent and C.bad or nil, name = wound.name:upper(), note = H.text("wound_" .. wound.id):upper(), state = state,
            stateInk = ink, isOn = i == 1 }
    end
    return out
end

local function openHealth(panel)
    return function()
        local info = getPlayerInfoPanel and getPlayerInfoPanel(panel.player:getPlayerNum())
        if panel.onClose then panel.onClose() end
        if info then info:toggleView(xpSystemText.health) end
    end
end

local function needItems(player)
    local out = {}
    for i, need in ipairs(Me.needs(player)) do out[i] = { icon = need.icon, name = H.text("need_" .. need.id), note = math.floor(need.share * 100 + 0.5) .. "%", ink = Pages.shareInk(need.share) } end
    return out
end

local function base(panel, draw, showsNeeds)
    local wounds, other = Me.wounds(panel.player), panel.tab == "needs" and "wounds" or "needs"
    return { note = H.text("PulseIs", tostring(Me.pulse(panel.player))), rows = rows(wounds, panel.player), sideTitle = H.text(showsNeeds and "Key_needs" or "YouHave"), side = showsNeeds and needItems(panel.player) or supplies(panel.player),
        actions = { { text = H.text("TreatThem"), run = openHealth(panel) }, { text = H.text("Key_" .. other), run = function() panel:showTab(other) end } }, draw = draw(wounds, panel.player) }
end

local function drawNeeds()
    return function(panel, x, y, w, h)
        local needs = Me.needs(panel.player)
        local step = h / #needs
        for i, need in ipairs(needs) do
            local top, ink = y + (i - 1) * step, Pages.shareInk(need.share)
            Glass.icon(panel, need.icon, x + 30, top + step / 2, 48, ink)
            Glass.text(panel, "head", 25, H.text("need_" .. need.id), x + 72, top + step / 2 - 40, C.ink)
            Glass.text(panel, "head", 25, math.floor(need.share * 100 + 0.5) .. "%", x + w, top + step / 2 - 40, ink, "right")
            Glass.blocks(panel, x + 72, top + step / 2 + 2, w - 72, 20, BLOCKS, need.share, ink)
        end
    end
end

local KIT, POCKET_COLUMNS = "media/ui/RVFHandheld/kit.png", 3
local POCKET_X, POCKET_Y, POCKET_W, POCKET_H, POCKET_ACROSS, POCKET_DOWN = 26, 92, 196, 244, 214, 262

local function drawSupplies(player)
    return function(panel, x, y, w, h)
        local kx, ky = w / 677, h / 619
        Glass.picture(panel, KIT, x, y, w, h)
        Glass.text(panel, "head", 30, H.text("Kit"), x + 82 * kx, y + 20 * ky, C.paper, nil, w * 0.7)
        for i, supply in ipairs(supplies(player)) do
            local left = x + (POCKET_X + (i - 1) % POCKET_COLUMNS * POCKET_ACROSS) * kx
            local top = y + (POCKET_Y + math.floor((i - 1) / POCKET_COLUMNS) * POCKET_DOWN) * ky
            local wide, high = POCKET_W * kx, POCKET_H * ky
            local isEmpty = supply.count == 0
            Glass.icon(panel, supply.icon, left + wide / 2, top + high * 0.44, 92, isEmpty and C.back or C.paper)
            Glass.paper(panel, left + wide - 74, top + 14, 62, 44)
            Glass.text(panel, "typed", 30, supply.note, left + wide - 43, top + 18, isEmpty and C.bad or C.print, "middle", 56)
            Glass.text(panel, "head", 21, supply.name, left + wide / 2, top + high - 48, isEmpty and C.sub or C.ink, "middle", wide - 16)
        end
    end
end

local function percent(share)
    return tostring(math.floor(share * 100))
end

local function clothes(panel)
    local model, marks, rows = base(panel, drawNeeds, true), {}, {}
    local things, parts = Worn.things(panel.player)
    for i, thing in ipairs(things) do
        local isOn = false
        for _, part in ipairs(thing.parts) do isOn = isOn or part == panel.wornPart end
        rows[i] = { item = thing.item, longName = thing.name:upper(), state = H.text("Wear", percent(thing.share)), stateInk = Pages.shareInk(thing.share), isOn = isOn,
            action = function() panel.wornPart, panel.model = thing.parts[1], nil end }
    end
    for i, part in ipairs(parts) do
        marks[i] = { part = part.id, name = part.name, state = H.count("WornThings", part.count) .. ", " .. percent(part.share) .. "%", ink = Pages.shareInk(part.share), isOn = panel.wornPart == part.id,
            action = function() panel.wornPart, panel.rowFrom, panel.model = part.id, part.first, nil end }
    end
    model.rows, model.draw = rows, drawMarks(marks, H.text("WearingNothing"))
    return model
end

Pages.add("body", { icon = "page-body", keys = {
    { id = "wounds", view = function(panel) return base(panel, drawWounds) end }, { id = "needs", view = function(panel) return base(panel, drawNeeds) end },
    { id = "medicine", view = function(panel) return base(panel, function() return drawSupplies(panel.player) end, true) end },
    { id = "clothes", view = clothes }, { id = "organs", later = "organs", icon = "organs" },
    { id = "treatall", later = "treatall", icon = "want-bandages" }, { id = "history", later = "history", icon = "log" }, { id = "slips", later = "slips", icon = "print" } } })
