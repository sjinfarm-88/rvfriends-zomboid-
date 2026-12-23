require "RVFHandheld/Draw"
require "RVFHandheld/Work"

local H = RVFHandheld
local State, Draw, Tree = H.State, H.Draw, H.Tree
local Look, Work = H.Look, H.Work
local C = Draw.color
if H.Home then return end

local Home = { scroll = 0 }
H.Home = Home
local PAD = 14

local function drawLevel(panel, x, y, w)
    local level, into, need = H.levelFor(State.xp)
    local big, line = UIFont.Title or UIFont.Large, Look.fontHeight()
    local h = PAD * 2 + Look.fontHeight(big) + 8 + 14 + 6 + line
    Draw.box(panel, x, y, w, h)
    Draw.text(panel, H.text("Level", tostring(level)), x + PAD, y + PAD, C.bright, big)
    Draw.right(panel, H.text("Kills", H.groupDigits(State.kills)), x + w - PAD, y + PAD, C.dim)
    local barY = y + PAD + Look.fontHeight(big) + 8
    Draw.bar(panel, x + PAD, barY, w - PAD * 2, 14, into / need)
    Draw.text(panel, H.text("XpToNext", H.groupDigits(need - into), tostring(level + 1)), x + PAD, barY + 20, C.dim)
    Draw.right(panel, H.groupDigits(into) .. " / " .. H.groupDigits(need), x + w - PAD, barY + 20, C.text)
    return y + h
end

local function drawPoints(panel, x, y, w)
    local points = State.points()
    local _, buttonH = Draw.buttonSize("A")
    local h = PAD * 2 + buttonH
    Draw.box(panel, x, y, w, h)
    Draw.text(panel, H.text("PointsToSpend", tostring(points)), x + PAD, y + PAD + 6, points > 0 and C.key or C.dim)
    local label = H.text("OpenTree")
    local buttonW = Draw.buttonSize(label)
    Draw.button(panel, label, x + w - PAD - buttonW, y + PAD, function() panel:showPage("perks") end, points > 0 and "key" or nil)
    return y + h
end

local function drawNextJob(panel, x, y, w)
    local line, _, buttonH = Look.fontHeight(), Draw.buttonSize("A")
    local job, h = Work.mine[1], PAD * 2 + Look.fontHeight() * 2 + 4
    local size = h - PAD * 2
    Draw.box(panel, x, y, w, h)
    Draw.icon(panel, job and Work.icon(job) or "job-haul", x + PAD + size / 2, y + h / 2, size, job and C.key or C.dim)
    local left, label = x + PAD * 2 + size, H.text(job and "ShowOnMap" or "OpenBoard")
    local buttonW = Draw.buttonSize(label)
    local room = x + w - PAD * 2 - buttonW - left
    if job then
        local stop = Work.nextStop(job)
        Draw.text(panel, Look.fit(H.text(stop.id == job.to and "NextTo" or "NextFrom", Work.title(job), H.siteName(stop)), room), left, y + PAD, C.text)
        Draw.text(panel, Look.fit(Work.whereTo(stop) .. ", " .. H.timeLeft(job.due - getGameTime():getWorldAgeHours()), room), left, y + PAD + line + 4, C.dim)
        Draw.button(panel, label, x + w - PAD - buttonW, y + (h - buttonH) / 2, function() panel:showJobOnMap(job, stop) end, "key")
    else
        Draw.text(panel, H.text("NoJobTaken"), left, y + PAD, C.text)
        Draw.text(panel, Look.fit(H.text("CashAndJobs", H.money(Work.cash), tostring(Work.done)), room), left, y + PAD + line + 4, C.dim)
        Draw.button(panel, label, x + w - PAD - buttonW, y + (h - buttonH) / 2, function() panel:showPage("jobs") end)
    end
    return y + h
end

local function drawForecast(panel, x, y, w)
    local days = #Work.forecast
    local line, gap = Look.fontHeight(), 8
    local cell, h = (w - gap * (days - 1)) / days, line * 2 + 18
    for i, day in ipairs(Work.forecast) do
        local left = x + (i - 1) * (cell + gap)
        Draw.box(panel, left, y, cell, h)
        Draw.icon(panel, "sky-" .. day.sky, left + 10 + line, y + h / 2, line * 1.7, C.bright)
        Draw.text(panel, Look.fit(H.text(i == 1 and "Tomorrow" or "InDays", tostring(i)), cell - line * 2 - 26), left + 20 + line * 2, y + 8, C.dim)
        Draw.text(panel, H.text("LowHigh", H.degrees(day.low), H.degrees(day.high)), left + 20 + line * 2, y + 10 + line, C.text)
    end
    return y + h
end

local function drawNotice(panel, x, y, w, text)
    local lines = Look.wrap(text, w - PAD * 2)
    local h = PAD * 2 + #lines * (Look.fontHeight() + 1)
    Draw.box(panel, x, y, w, h)
    Draw.frame(panel, x, y, w, h, C.key)
    Draw.paragraph(panel, text, x + PAD, y + PAD, w - PAD * 2, C.text)
    return y + h
end

local function drawSkillPick(panel, x, y, w)
    y = Draw.paragraph(panel, H.text("PickSkills"), x, y, w, C.key) + 4
    local left, _, buttonH = x, Draw.buttonSize("A")
    for _, skill in ipairs(H.skills()) do
        if not H.isBodySkill(skill.id) then
            local width = Draw.buttonSize(skill.name)
            if left + width > x + w then left, y = x, y + buttonH + 4 end
            Draw.button(panel, skill.name, left, y, function()
                if Home.firstPick and Home.firstPick ~= skill.id then
                    State.pickSkills({ Home.firstPick, skill.id })
                    Home.firstPick = nil
                else
                    Home.firstPick = Home.firstPick == nil and skill.id or nil
                end
            end, Home.firstPick == skill.id and "on" or nil)
            left = left + width + 4
        end
    end
    return y + buttonH
end

local function drawActions(panel, x, y, w)
    if (State.ranks["prof-c0"] or 0) > 0 then
        local action = not State.lectured and State.lecture or nil
        local _, h = Draw.button(panel, H.text(State.lectured and "LectureDone" or "LectureGive"), x, y, action, "key")
        y = y + h + PAD
    end
    if (State.ranks["prof-k0"] or 0) > 0 and not State.picks[1] then y = drawSkillPick(panel, x, y, w) + PAD end
    return y
end

local LOG_ROOM = 4

local function drawRoads(panel, x, y, w, bottom)
    local columns, gap = 3, 10
    local rows, line = math.ceil(#H.ROADS / columns), Look.fontHeight()
    local room = math.floor((bottom - y - LOG_ROOM * (line + 2)) / rows) - gap
    local cellW, cellH = math.floor((w - gap * (columns - 1)) / columns), H.clamp(room, line + 30, line * 4.2)
    local picture = math.min(cellH - 16, line * 2.5)
    for i, road in ipairs(H.ROADS) do
        local row = math.floor((i - 1) / columns)
        local cx, cy = x + (i - 1 - row * columns) * (cellW + gap), y + row * (cellH + gap)
        local used = Tree.pointsOn(State.ranks, road.id)
        local over = Draw.isOver(panel, cx, cy, cellW, cellH)
        Draw.box(panel, cx, cy, cellW, cellH)
        if over then Draw.frame(panel, cx, cy, cellW, cellH, C.key) end
        Draw.icon(panel, "road-" .. road.id, cx + 10 + picture / 2, cy + cellH / 2, picture, over and C.key or used > 0 and C.bright or C.dim)
        local left, top = cx + picture + 22, cy + (cellH - line - 14) / 2
        Draw.text(panel, H.text("road_" .. road.id), left, top, used > 0 and C.bright or C.text)
        Draw.right(panel, tostring(used), cx + cellW - 10, top, used > 0 and C.text or C.dim)
        Draw.bar(panel, left, top + line + 6, cx + cellW - 10 - left, 8, used / H.ROAD_RANKS)
        Draw.Hits.add(panel, cx, cy, cellW, cellH, function()
            panel:showRoad(road)
            panel:showPage("perks")
        end)
    end
    return y + rows * (cellH + gap)
end

local function drawLog(panel, x, y, w, bottom)
    Draw.text(panel, H.text("Recent"), x, y, C.dim)
    y = y + Look.fontHeight() + 6
    if #State.log == 0 then Draw.paragraph(panel, H.text("NoRecent"), x, y, w, C.dim) end
    for i, text in ipairs(State.log) do
        if y + Look.fontHeight() > bottom then break end
        Draw.text(panel, Look.fit(text, w), x, y, i == 1 and C.text or C.dim)
        y = y + Look.fontHeight() + 2
    end
end

local function bonusLines()
    local lines = {}
    for _, perk in ipairs(H.PERKS) do
        local rank = Tree.rank(State.ranks, perk)
        if rank > 0 then lines[#lines + 1] = { name = H.perkName(perk), text = H.perkText(perk, rank), perk = perk } end
    end
    for _, road in ipairs(H.ROADS) do
        local times = H.HABITS[road.id] and math.floor(Tree.pointsOn(State.ranks, road.id) / H.HABIT_POINTS) or 0
        if times > 0 then lines[#lines + 1] = { name = H.text("road_" .. road.id), text = H.text("habit_" .. road.id) .. (times > 1 and " x" .. times or ""), road = road } end
    end
    return lines
end

local FIRST_PERKS = { "medic-a0", "melee-a0", "scav-a0", "prof-a0", "haul-a1", "ghost-a2" }

local function firstPerks()
    local lines = {}
    for _, id in ipairs(FIRST_PERKS) do
        local perk = H.perkById[id]
        lines[#lines + 1] = { name = H.perkName(perk), text = H.perkText(perk), perk = perk }
    end
    return lines
end

local function drawLine(panel, line, x, y, w, size)
    local left = x + size + PAD
    if line.perk then
        Draw.stop(panel, line.perk, x + size / 2, y + size / 2, size / 2, Draw.lookOf(line.perk))
    else
        Draw.icon(panel, "road-" .. line.road.id, x + size / 2, y + size / 2, size * 0.8, C.bright)
    end
    Draw.text(panel, line.name, left, y, C.bright)
    return math.max(y + size, Draw.paragraph(panel, line.text, left, y + Look.fontHeight() + 1, x + w - left, C.text)) + 10
end

local function drawBonuses(panel, x, y, w, h)
    Draw.box(panel, x, y, w, h)
    local lines, inner, top = bonusLines(), w - PAD * 2, y + PAD
    Draw.text(panel, H.text("YourPerks"), x + PAD, top, C.dim)
    top = top + Look.fontHeight() + 8
    if #lines == 0 then
        top = Draw.paragraph(panel, H.text("NoPerks"), x + PAD, top, inner, C.text) + PAD * 2
        Draw.text(panel, H.text("GoodStarts"), x + PAD, top, C.dim)
        top, lines = top + Look.fontHeight() + 8, firstPerks()
    end
    local visible = y + h - PAD - top
    Home.scroll = H.clamp(Home.scroll, 0, math.max(0, (Home.contentHeight or 0) - visible))
    panel:setStencilRect(x, top, w, visible)
    local at, size = top - Home.scroll, Look.fontHeight() * 2 + 2
    for _, line in ipairs(lines) do
        local start = at
        at = drawLine(panel, line, x + PAD, at, inner, size)
        if line.perk and start >= top and at <= top + visible then
            Draw.Hits.add(panel, x, start, w, at - start, function() panel:showPerk(line.perk) end)
        end
    end
    panel:clearStencilRect()
    Home.contentHeight = at + Home.scroll - top
end

function Home.render(panel, x, y, w, h)
    local left = math.floor(w * 0.52)
    local bottom = y + h
    local at = drawLevel(panel, x, y, left) + PAD
    at = drawPoints(panel, x, at, left) + PAD
    at = drawNextJob(panel, x, at, left) + PAD
    if Work.forecast[1] then at = drawForecast(panel, x, at, left) + PAD end
    if State.resting then at = drawNotice(panel, x, at, left, H.text("Resting")) + PAD end
    at = drawActions(panel, x, at, left)
    at = drawRoads(panel, x, at, left, bottom) + PAD
    drawLog(panel, x, at, left, bottom)
    drawBonuses(panel, x + left + PAD, y, w - left - PAD, h)
end

function Home.wheel(del)
    Home.scroll = Home.scroll + del * Look.fontHeight() * 3
end
