require "RVFHandheld/PageKit"
require "RVFHandheld/TreeView"

local H = RVFHandheld
local Glass, Pages, State, Tree, View = H.Glass, H.Pages, H.State, H.Tree, H.TreeView
local C = Glass.color
if H.SkillPage then return end

local Page = {}
H.SkillPage = Page

local SURE_MS = 5000
local COLUMNS = 3

function Page.show(perk)
    Page.selected, Page.road = perk, nil
end

local function pick(perk)
    Page.selected = Page.selected ~= perk and perk or nil
end

local function pickRoad(road)
    Page.road = Page.road ~= road and road or nil
    Page.selected = nil
end

local function lockText(perk)
    local reason, missing = Tree.lock(State.ranks, perk)
    if not reason or reason == "full" then return nil end
    if reason == "later" then return H.text("Stage" .. perk.stage) end
    if reason == "single" then return H.text("SingleOnly") end
    if reason == "mod" then return H.text("NeedsCarry") end
    if reason == "miles" then return H.text("LockMiles", tostring(missing), H.text("road_" .. perk.road)) end
    if reason == "junction" then return H.text("LockJunction", tostring(H.JUNCTION_POINTS), H.text("road_" .. perk.pair[1]), H.text("road_" .. perk.pair[2])) end
    return H.text("LockKeystones", tostring(H.MAX_KEYSTONES))
end

local plan = {}

local function route(perk)
    if plan.perk ~= perk or plan.version ~= State.version then plan = { perk = perk, version = State.version, steps = Tree.routeTo(State.ranks, perk) } end
    return plan.steps
end

local function rows()
    local out = {}
    for i, road in ipairs(H.ROADS) do
        local used = Tree.pointsOn(State.ranks, road.id)
        out[i] = { icon = "road-" .. road.id, name = H.text("road_" .. road.id):upper(), note = H.text("RoadPoints", tostring(used), tostring(H.ROAD_RANKS)):upper(), iconInk = used > 0 and C.high or nil, isOn = Page.road == road,
            action = function() pickRoad(road) end }
    end
    return out
end

local function treeItems()
    return { { icon = "goals", name = H.text("PointsShort", tostring(State.points())), note = H.text("LevelIs", tostring((H.levelFor(State.xp)))) },
        { icon = "road", name = H.text("HabitShort", tostring(H.HABIT_POINTS)), note = H.text("HabitGift") }, { icon = "diamond", name = H.text("KeystonesShort", tostring(H.MAX_KEYSTONES)), note = H.text("KeystoneWhat") } }
end

local function takeAction(perk)
    if not perk then return { text = H.text("TakeIt") } end
    local lock = Tree.lock(State.ranks, perk)
    if not lock then return { text = H.text("TakeIt"), run = State.points() > 0 and function() State.buy({ perk.id }) end or nil } end
    local steps = lock ~= "full" and route(perk)
    if not steps then return { text = H.text(lock == "full" and "FullShort" or "NotYet") } end
    return { text = H.text("TakeAll", tostring(#steps)), run = State.points() >= #steps and function() State.buy(steps) end or nil }
end

local function resetAction()
    if State.resetDays > 0 then return { text = H.text("ResetInShort", tostring(State.resetDays)) } end
    local isSure = Page.sureAt and getTimestampMs() - Page.sureAt < SURE_MS
    local canReset = Tree.pointsSpent(State.ranks) > 0
    return { text = H.text(isSure and "ResetSureShort" or "ResetShort"), run = canReset and function()
        if isSure then State.reset() end
        Page.sureAt = not isSure and getTimestampMs() or nil
    end or nil }
end

local PIP, PIP_STEP = 16, 21

local function drawPicked(panel, x, y, w, h)
    local perk = View.hover or Page.selected
    if not perk then return false end
    local rank, bottom = Tree.rank(State.ranks, perk), y + h
    Glass.rect(panel, x, y, w, h, C.panel, 0.75)
    Glass.rect(panel, x, y, w, 4, C.high)
    View.drawStop(panel, perk, x + 42, y + 50, 32, View.lookOf(perk))
    for i = 1, perk.max do Glass.rect(panel, x + 88 + (i - 1) * PIP_STEP, y + 24, PIP, PIP, i <= rank and C.high or C.line) end
    Glass.text(panel, "body", 20, perk.road and H.text("road_" .. perk.road):upper() or H.text("JunctionShort"), x + 88, y + 50, C.sub, nil, w - 98)
    local top = y + 90
    for _, line in ipairs(Glass.lines(panel, "head", 25, H.perkName(perk):upper(), w - 24)) do
        Glass.text(panel, "head", 25, line, x + 12, top, C.ink)
        top = top + 32
    end
    local text = rank > 0 and rank < perk.max and H.text("NowNext", H.perkText(perk, rank), H.perkText(perk, rank + 1)) or H.perkText(perk, rank > 0 and rank or nil)
    if rank == 0 and perk.max > 1 then
        Glass.text(panel, "body", 21, H.text("PerRank" .. math.min(perk.max, 3)), x + 12, top + 4, C.ink, nil, w - 24)
        top = top + 28
    end
    top = Glass.paragraph(panel, "body", 21, text, x + 12, top + 8, w - 24, C.sub)
    local why, steps = lockText(perk), Tree.lock(State.ranks, perk) and route(perk)
    if steps and #steps > 1 then why = (why and why .. " " or "") .. H.text("RouteIs", tostring(#steps)) end
    if why and top < bottom then Glass.paragraph(panel, "body", 21, why, x + 12, top + 10, w - 24, C.high) end
    return true
end

local function drawTree(panel, x, y, w, h)
    View.render(panel, x, y, w, h, { selected = Page.selected, road = Page.road, pick = pick, pickRoad = pickRoad })
end

local function drawCard(panel, perk, x, y, w, h)
    local look = View.lookOf(perk)
    local over, isOn = Glass.isOver(panel, x, y, w, h), Page.selected == perk
    Glass.rect(panel, x, y, w, h, C.panel, over and 1 or 0.7)
    Glass.frame(panel, x, y, w, h, 2, (isOn or over) and C.high or C.line)
    local radius = math.min(27, h / 2 - 8)
    View.drawStop(panel, perk, x + 10 + radius, y + h / 2, radius, look)
    local left = x + 20 + radius * 2
    Glass.text(panel, "body", 21, H.perkName(perk), left, y + h / 2 - 27, look.ink == C.line and C.sub or C.ink, nil, w - radius * 2 - 28)
    local rank = Tree.rank(State.ranks, perk)
    for i = 1, perk.max do Glass.rect(panel, left + (i - 1) * 18, y + h / 2 + 5, 13, 13, i <= rank and C.high or C.line) end
    if over then View.hover = perk end
    Glass.hit(panel, x, y, w, h, function() pick(perk) end)
end

local function drawCards(perks, title, empty)
    return function(panel, x, y, w, h)
        View.hover = nil
        Glass.text(panel, "head", 25, title, x, y - 4, C.high, nil, w)
        if #perks == 0 then
            Glass.paragraph(panel, "body", 25, empty, x, y + 48, w, C.sub)
            return
        end
        local room, gap, wide = h - 38, 8, (w - 16) / COLUMNS
        local lines = math.ceil(#perks / COLUMNS)
        local high = math.min(84, math.max(62, (room - gap * (lines - 1)) / lines))
        local fits = math.floor((room + gap) / (high + gap))
        Page.from = H.clamp(Page.from or 0, 0, math.max(0, lines - fits))
        for i = Page.from * COLUMNS + 1, math.min(#perks, (Page.from + fits) * COLUMNS) do
            local at = i - 1 - Page.from * COLUMNS
            local row = math.floor(at / COLUMNS)
            drawCard(panel, perks[i], x + (at - row * COLUMNS) * (wide + gap), y + 38 + row * (high + gap), wide, high)
        end
        if lines > fits then Glass.text(panel, "body", 21, H.text("RowsOf", tostring(Page.from + 1), tostring(Page.from + fits), tostring(lines)), x + w, y, C.sub, "right") end
    end
end

local function model(panel, draw)
    return { note = H.text("PointsShort", tostring(State.points())), rows = rows(), sideTitle = H.text("TheTree"), side = treeItems(), drawSide = drawPicked, actions = { takeAction(Page.selected), resetAction() }, draw = draw }
end

local function roads(panel)
    if not Page.road then return model(panel, drawTree) end
    local perks = {}
    for _, perk in ipairs(H.PERKS) do
        if perk.road == Page.road.id or perk.pair and (perk.pair[1] == Page.road.id or perk.pair[2] == Page.road.id) then perks[#perks + 1] = perk end
    end
    return model(panel, drawCards(perks, H.text("Habit", tostring(H.HABIT_POINTS), H.text("habit_" .. Page.road.id)), ""))
end

local function search(panel)
    local list = {}
    if Page.search then
        for _, perk in ipairs(H.PERKS) do
            if (H.perkName(perk) .. " " .. H.perkText(perk)):lower():find(Page.search, 1, true) then list[#list + 1] = perk end
        end
    end
    local draw = drawCards(list, Page.search and H.text("Found", tostring(#list)) or H.text("SearchHow"), H.text(Page.search and "FoundNone" or "SearchTip"))
    return model(panel, function(on, x, y, w, h)
        on:ask({ id = "search", most = 30, hint = H.text("Search"), text = Page.search or "", onChange = function(text)
            text = text:lower()
            Page.search, Page.from = text ~= "" and text or nil, 0
            on:stale()
        end }, x, y, w)
        draw(on, x, y + 56, w, h - 56)
    end)
end

local function mine(panel)
    local list = {}
    for _, perk in ipairs(H.PERKS) do
        if Tree.rank(State.ranks, perk) > 0 then list[#list + 1] = perk end
    end
    return model(panel, drawCards(list, H.text("YourPerks"), H.text("NoPerksShort")))
end

local function open(panel)
    local list = {}
    for _, perk in ipairs(H.PERKS) do
        if Tree.works(perk) and not Tree.lock(State.ranks, perk) then list[#list + 1] = perk end
    end
    return model(panel, drawCards(list, H.text("CanTake"), H.text("NothingToTake")))
end

local function totals(panel)
    View.hover = nil
    local lines = {}
    for _, perk in ipairs(H.PERKS) do
        local rank = Tree.rank(State.ranks, perk)
        if rank > 0 then
            local text = H.perkText(perk, rank)
            lines[#lines + 1] = { icon = perk.id, left = text, leftInk = C.ink, right = text:match("%d+%%"), ink = C.high }
        end
    end
    for _, road in ipairs(H.ROADS) do
        local times = H.HABITS[road.id] and math.floor(Tree.pointsOn(State.ranks, road.id) / H.HABIT_POINTS) or 0
        if times > 0 then
            local gain = H.text("habit_" .. road.id):gsub("(%d+)%%", function(one) return one * times .. "%" end)
            lines[#lines + 1] = { icon = "road-" .. road.id, left = gain, leftInk = C.ink, right = H.text("HabitWord"), ink = C.high }
        end
    end
    return model(panel, Pages.drawLines(H.text("AllTogether"), lines, H.text("NoPerksShort")))
end

local function pickSkill(id)
    if Page.firstPick and Page.firstPick ~= id then
        State.pickSkills({ Page.firstPick, id })
        Page.firstPick = nil
    else
        Page.firstPick = Page.firstPick == nil and id or nil
    end
end

local function drawSpecialist(panel, x, y, w)
    Glass.paragraph(panel, "body", 23, H.text("PickSkills"), x, y, w, C.high, 2)
    local at, wide = 0, (w - 16) / COLUMNS
    for _, skill in ipairs(H.skills()) do
        if not H.isBodySkill(skill.id) then
            local row = math.floor(at / COLUMNS)
            Glass.button(panel, x + (at - row * COLUMNS) * (wide + 8), y + 66 + row * 44, wide, 38, skill.name:upper(), Page.firstPick == skill.id, function() pickSkill(skill.id) end)
            at = at + 1
        end
    end
end

local function lecture(panel)
    View.hover = nil
    local canTeach, mustPick = (State.ranks["prof-c0"] or 0) > 0, (State.ranks["prof-k0"] or 0) > 0 and not State.picks[1]
    local shown = model(panel, function(on, x, y, w, h)
        if mustPick then
            drawSpecialist(on, x, y, w)
            return
        end
        Glass.icon(on, "prof-c0", x + w / 2, y + h * 0.3, 120, canTeach and C.high or C.line)
        Glass.paragraph(on, "body", 25, canTeach and H.text(State.lectured and "LectureDone" or "LectureReady") or H.text("LectureNone", H.perkText(H.perkById["prof-c0"])), x + w * 0.1, y + h * 0.5, w * 0.8, C.sub)
    end)
    shown.actions = canTeach and { { text = H.text("TeachNow"), run = not State.lectured and State.lecture or nil } }
        or { { text = H.text("ShowSkill"), run = function() panel:showPerk(H.perkById["prof-c0"]) end } }
    return shown
end

local function goBack(panel)
    if not Page.selected and not Page.road then return false end
    if Page.selected then Page.selected = nil else Page.road = nil end
    return true
end

local function wheel(panel, del)
    Page.from = (Page.from or 0) + del
end

Pages.add("skills", { icon = "page-skills", goBack = goBack, wheel = wheel, keys = { { id = "roads", view = roads }, { id = "open", view = open }, { id = "myperks", view = mine }, { id = "totals", view = totals },
    { id = "search", view = search }, { id = "undo", run = function() if State.undo > 0 then State.undoLast() end end, isOn = function() return false end }, { id = "crewskills", later = "crewskills", icon = "crew" },
    { id = "lecture", view = lecture } } })
