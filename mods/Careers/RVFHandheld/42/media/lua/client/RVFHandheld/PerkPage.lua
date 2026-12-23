require "RVFHandheld/TreeView"

local H = RVFHandheld
local State, Draw, Tree, View = H.State, H.Draw, H.Tree, H.TreeView
local Look = H.Look
local C = Draw.color
if H.PerkPage then return end

local Page = { search = "", scroll = 0 }
H.PerkPage = Page
local PAD = 12
local SURE_MS = 4000
local LEGEND = { { look = "owned", text = "LegendOwned" }, { look = "started", text = "LegendStarted" }, { look = "open", text = "LegendOpen" }, { look = "locked", text = "LegendLocked" },
    { look = "later", text = "LegendLater" } }
local LEGEND_PERK = { id = "medic-a2" }

function Page.setSearch(text)
    text = text:lower()
    if text == Page.search then return end
    Page.search, Page.matches = text, nil
    if text == "" then return end
    Page.matches = {}
    for _, perk in ipairs(H.PERKS) do
        if (H.perkName(perk) .. " " .. H.perkText(perk)):lower():find(text, 1, true) then Page.matches[perk.id] = true end
    end
end

local function stageText(perk)
    if perk.stage == 1 then
        if perk.needsMod and not Tree.works(perk) then return H.text("NeedsCarry") end
        return perk.single and H.text("SingleOnly") or nil
    end
    return H.text("Stage" .. perk.stage)
end

local function lockText(perk)
    local reason, missing = Tree.lock(State.ranks, perk)
    if not reason or reason == "later" or reason == "single" or reason == "mod" then return nil end
    if reason == "miles" then return H.text("LockMiles", tostring(missing), H.text("road_" .. perk.road)) end
    if reason == "junction" then
        return H.text("LockJunction", tostring(H.JUNCTION_POINTS), H.text("road_" .. perk.pair[1]), H.text("road_" .. perk.pair[2]))
    end
    return H.text(reason == "full" and "LockFull" or "LockKeystones", tostring(H.MAX_KEYSTONES))
end

local routeFor = {}

local function route(perk)
    if routeFor.perk ~= perk or routeFor.version ~= State.version then
        routeFor = { perk = perk, version = State.version, steps = Tree.routeTo(State.ranks, perk) }
    end
    return routeFor.steps
end

local function routeLines(steps)
    local counts, order = {}, {}
    for _, id in ipairs(steps) do
        if not counts[id] then order[#order + 1] = id end
        counts[id] = (counts[id] or 0) + 1
    end
    local lines = {}
    for _, id in ipairs(order) do lines[#lines + 1] = H.perkName(H.perkById[id]) .. (counts[id] > 1 and " x" .. counts[id] or "") end
    return lines
end

local function drawKind(panel, perk, x, y, w)
    if perk.pair then
        y = Draw.paragraph(panel, H.text("KindJunction", H.text("road_" .. perk.pair[1]), H.text("road_" .. perk.pair[2])), x, y, w, C.dim) + 6
    elseif perk.keystone then
        y = Draw.paragraph(panel, H.text("KindKeystone", tostring(H.MAX_KEYSTONES)), x, y, w, C.dim) + 6
    end
    local stage = stageText(perk)
    if stage then y = Draw.paragraph(panel, stage, x, y, w, C.key) + 6 end
    return y
end

local function drawBuy(panel, perk, x, y, w)
    local points = State.points()
    local why = lockText(perk)
    if not why then
        if not Tree.works(perk) then return end
        local action = points > 0 and function() State.buy({ perk.id }) end or nil
        Draw.button(panel, H.text(points > 0 and "Spend" or "NoPoints"), x, y, action, "key", w)
        return
    end
    y = Draw.paragraph(panel, why, x, y, w, C.warn) + 8
    local steps = Tree.lock(State.ranks, perk) ~= "full" and route(perk)
    if not steps then return end
    y = Draw.paragraph(panel, H.text("Route", tostring(#steps)), x, y, w, C.dim) + 2
    for _, line in ipairs(routeLines(steps)) do
        Draw.text(panel, Look.fit(line, w), x + 8, y, C.text)
        y = y + Look.fontHeight() + 1
    end
    local enough = points >= #steps
    Draw.button(panel, enough and H.text("TakeRoute") or H.text("YouHave", tostring(points)), x, y + 8,
        enough and function() State.buy(steps) end or nil, "key", w)
end

local function drawDetail(panel, x, y, w, h)
    Draw.box(panel, x, y, w, h)
    x, y, w = x + PAD, y + PAD, w - PAD * 2
    local perk = View.hover or Page.selected
    if not perk then
        y = Draw.paragraph(panel, H.text("PickStop"), x, y, w, C.text) + 10
        y = Draw.paragraph(panel, H.text("TreeHelp", tostring(H.HABIT_POINTS)), x, y, w, C.dim) + 14
        for _, entry in ipairs(LEGEND) do
            local size = Look.fontHeight() * 1.5
            Draw.stop(panel, LEGEND_PERK, x + size / 2, y + size / 2, size / 2, Draw.looks[entry.look])
            Draw.text(panel, H.text(entry.text), x + size + 12, y + Look.fontHeight() / 4, C.text)
            y = y + size + 8
        end
        return
    end
    local rank, title = Tree.rank(State.ranks, perk), UIFont.Large
    local size = Look.fontHeight(title) * 2
    Draw.stop(panel, perk, x + size / 2, y + size / 2, size / 2, Draw.lookOf(perk))
    local below = Draw.paragraph(panel, H.perkName(perk), x + size + PAD, y + 2, w - size - PAD, C.bright, title) + 6
    Draw.pips(panel, x + size + PAD, below, 12, rank, perk.max)
    y = math.max(y + size, below + 12) + PAD
    if rank > 0 then y = Draw.paragraph(panel, H.text("Now", H.perkText(perk, rank)), x, y, w, C.text) + 6 end
    if rank == 0 then
        y = Draw.paragraph(panel, H.perkText(perk), x, y, w, C.text) + 6
    elseif rank < perk.max then
        y = Draw.paragraph(panel, H.text("Next", H.perkText(perk, rank + 1)), x, y, w, C.dim) + 6
    end
    y = drawKind(panel, perk, x, y, w)
    drawBuy(panel, perk, x, y + 6, w)
end

local function cardHeight(perk, w)
    return PAD * 1.5 + Look.fontHeight() * 2 + #Look.wrap(H.perkText(perk), w - PAD) * (Look.fontHeight() + 1) + PAD / 2
end

local function drawCard(panel, perk, x, y, w)
    local h = cardHeight(perk, w)
    local look, line = Draw.lookOf(perk), Look.fontHeight()
    local chosen = Page.selected == perk or Draw.isOver(panel, x, y, w, h)
    Draw.rect(panel, x, y, w, h, look.badge and C.panel or C.lit)
    Draw.frame(panel, x, y, w, h, chosen and C.key or look.badge and C.line or look.ring)
    local size, badge = line * 2, look.badge and line * 0.8 or 0
    local left = x + PAD / 2 + size + 8
    Draw.stop(panel, perk, x + PAD / 2 + size / 2, y + PAD / 2 + size / 2, size / 2, look)
    Draw.text(panel, Look.fit(H.perkName(perk), x + w - PAD - badge - left), left, y + PAD / 2, look.name)
    Draw.pips(panel, left, y + PAD / 2 + line + 5, 10, Tree.rank(State.ranks, perk), perk.max)
    if look.badge then Draw.icon(panel, look.badge, x + w - PAD / 2 - badge / 2, y + PAD / 2 + line / 2, badge, look.ink) end
    Draw.paragraph(panel, H.perkText(perk), x + PAD / 2, y + PAD + size, w - PAD, look.text)
    Draw.Hits.add(panel, x, y, w, h, function() panel:pick(perk) end, perk)
    return h
end

local function junctionsOf(road)
    local list = {}
    for _, perk in ipairs(H.PERKS) do
        if perk.pair and (perk.pair[1] == road.id or perk.pair[2] == road.id) then list[#list + 1] = perk end
    end
    return list
end

local function drawRoad(panel, road, x, y, w, h)
    View.hover = nil
    local used = Tree.pointsOn(State.ranks, road.id)
    local head = Look.fontHeight(UIFont.Large) + 6
    Draw.icon(panel, "road-" .. road.id, x + head / 2, y + head / 2 - 3, head, C.bright)
    Draw.text(panel, H.text("road_" .. road.id) .. "   " .. H.text("RoadPoints", tostring(used), tostring(H.ROAD_RANKS)), x + head + 8, y, C.bright, UIFont.Large)
    local times = math.floor(used / H.HABIT_POINTS)
    local habit = H.text("Habit", tostring(H.HABIT_POINTS), H.text("habit_" .. road.id))
    if times > 0 then habit = habit .. " " .. (times == 1 and H.text("HabitOnce") or H.text("HabitTimes", tostring(times))) end
    y = Draw.paragraph(panel, habit, x, y + head + 4, w, C.dim) + 8
    local top, bottom = y, panel.pageBottom
    Page.scroll = H.clamp(Page.scroll, 0, math.max(0, (Page.contentHeight or 0) - (bottom - top)))
    panel:setStencilRect(x, top, w, bottom - top)
    local gap = 8
    local columnW = math.floor((w - gap * (#H.TIERS - 1)) / #H.TIERS)
    local lowest = 0
    for i, tier in ipairs(H.TIERS) do
        local cx, cy = x + (i - 1) * (columnW + gap), top - Page.scroll
        local open = used >= tier.mile
        Draw.rect(panel, cx, cy, columnW, 3, open and C.bright or C.line)
        Draw.text(panel, Look.fit(H.text("Tier_" .. tier.id, tostring(tier.mile)), columnW), cx, cy + 6, open and C.text or C.dim)
        cy = cy + 6 + Look.fontHeight() + 6
        for _, perk in ipairs(road.perks) do
            if perk.tier == tier.id then cy = cy + drawCard(panel, perk, cx, cy, columnW) + gap end
        end
        lowest = math.max(lowest, cy)
    end
    local list = junctionsOf(road)
    Draw.text(panel, H.text("Junctions"), x, lowest + 4, C.dim)
    local cy, tallest = lowest + 4 + Look.fontHeight() + 6, 0
    for i, perk in ipairs(list) do tallest = math.max(tallest, drawCard(panel, perk, x + (i - 1) * (columnW + gap), cy, columnW)) end
    panel:clearStencilRect()
    Page.contentHeight = cy + tallest + Page.scroll - top
end

local function askReset()
    if Page.sureAt and getTimestampMs() - Page.sureAt < SURE_MS then
        Page.sureAt = nil
        State.reset()
    else
        Page.sureAt = getTimestampMs()
    end
end

local function drawTools(panel, x, y, w, searchW)
    local at = x + searchW + PAD
    if Page.road then
        at = at + Draw.button(panel, H.text("AllRoads"), at, y, function() panel:showRoad(nil) end) + 8
    end
    local sure = Page.sureAt and getTimestampMs() - Page.sureAt < SURE_MS
    local spent = Tree.pointsSpent(State.ranks)
    local canReset = spent > 0 and State.resetDays == 0
    local label = State.resetDays > 0 and H.text("ResetIn", tostring(State.resetDays)) or H.text(sure and "ResetSure" or "Reset")
    local resetW = Draw.buttonSize(label)
    Draw.button(panel, label, x + w - resetW, y, canReset and askReset or nil, sure and "key" or nil)
    local undo = H.text("Undo")
    local undoW = Draw.buttonSize(undo)
    Draw.button(panel, undo, x + w - resetW - 8 - undoW, y, State.undo > 0 and State.undoLast or nil)
end

function Page.render(panel, x, y, w, h)
    local _, toolH = Draw.buttonSize("A")
    local detailW = math.floor(w * 0.27)
    local mainW = w - detailW - PAD
    drawTools(panel, x, y, mainW, panel.searchWidth or 0)
    local top = y + toolH + PAD
    panel.pageBottom = y + h
    if Page.road and not Page.matches then
        drawRoad(panel, Page.road, x, top, mainW, y + h - top)
    else
        View.render(panel, x, top, mainW, y + h - top, Page.selected, Page.matches)
    end
    drawDetail(panel, x + mainW + PAD, y, detailW, h)
end

function Page.wheel(del)
    Page.scroll = Page.scroll + del * Look.fontHeight() * 3
end
