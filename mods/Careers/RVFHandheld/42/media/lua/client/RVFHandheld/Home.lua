require "RVFHandheld/Draw"

local H = RVFHandheld
local State, Draw, Tree = H.State, H.Draw, H.Tree
local Theme = RVFUI.Theme
local C = Draw.color
if H.Home then return end

local Home = { scroll = 0 }
H.Home = Home
local PAD = 14

function H.groupDigits(number)
    local digits = string.format("%d", math.floor(number))
    local out = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

local function drawLevel(panel, x, y, w)
    local level, into, need = H.levelFor(State.xp)
    local big, line = UIFont.Title or UIFont.Large, Theme.fontHeight()
    local h = PAD * 2 + Theme.fontHeight(big) + 8 + 14 + 6 + line
    Draw.box(panel, x, y, w, h)
    Draw.text(panel, H.text("Level", tostring(level)), x + PAD, y + PAD, C.bright, big)
    Draw.right(panel, H.text("Kills", H.groupDigits(State.kills)), x + w - PAD, y + PAD, C.dim)
    local barY = y + PAD + Theme.fontHeight(big) + 8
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

local function drawNotice(panel, x, y, w, text)
    local lines = Draw.wrap(text, w - PAD * 2)
    local h = PAD * 2 + #lines * (Theme.fontHeight() + 1)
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

local function drawRoads(panel, x, y, w)
    local columns, gap = 3, 10
    local line = Theme.fontHeight()
    local cellW, cellH = math.floor((w - gap * (columns - 1)) / columns), line + 30
    for i, road in ipairs(H.ROADS) do
        local row = math.floor((i - 1) / columns)
        local cx, cy = x + (i - 1 - row * columns) * (cellW + gap), y + row * (cellH + gap)
        local used = Tree.pointsOn(State.ranks, road.id)
        Draw.box(panel, cx, cy, cellW, cellH)
        if Draw.isOver(panel, cx, cy, cellW, cellH) then Draw.frame(panel, cx, cy, cellW, cellH, C.key) end
        Draw.text(panel, H.text("road_" .. road.id), cx + 10, cy + 6, used > 0 and C.bright or C.dim)
        Draw.right(panel, tostring(used), cx + cellW - 10, cy + 6, used > 0 and C.text or C.faint)
        Draw.bar(panel, cx + 10, cy + line + 12, cellW - 20, 8, used / H.ROAD_RANKS)
        Draw.Hits.add(panel, cx, cy, cellW, cellH, function()
            panel:showRoad(road)
            panel:showPage("perks")
        end)
    end
    return y + math.ceil(#H.ROADS / columns) * (cellH + gap)
end

local function drawLog(panel, x, y, w, bottom)
    Draw.text(panel, H.text("Recent"), x, y, C.dim)
    y = y + Theme.fontHeight() + 6
    if #State.log == 0 then Draw.paragraph(panel, H.text("NoRecent"), x, y, w, C.faint) end
    for i, text in ipairs(State.log) do
        if y + Theme.fontHeight() > bottom then break end
        Draw.text(panel, Theme.fit(text, w), x, y, i == 1 and C.text or C.faint)
        y = y + Theme.fontHeight() + 2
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
        if times > 0 then lines[#lines + 1] = { name = H.text("road_" .. road.id), text = H.text("habit_" .. road.id) .. (times > 1 and " x" .. times or "") } end
    end
    return lines
end

local function drawBonuses(panel, x, y, w, h)
    Draw.box(panel, x, y, w, h)
    Draw.text(panel, H.text("YourPerks"), x + PAD, y + PAD, C.dim)
    local top = y + PAD + Theme.fontHeight() + 8
    local lines, inner = bonusLines(), w - PAD * 2
    if #lines == 0 then
        Draw.paragraph(panel, H.text("NoPerks"), x + PAD, top, inner, C.faint)
        return
    end
    local visible = y + h - PAD - top
    Home.scroll = H.clamp(Home.scroll, 0, math.max(0, (Home.contentHeight or 0) - visible))
    panel:setStencilRect(x, top, w, visible)
    local at = top - Home.scroll
    for _, line in ipairs(lines) do
        local start = at
        Draw.text(panel, line.name, x + PAD, at, C.bright)
        at = Draw.paragraph(panel, line.text, x + PAD, at + Theme.fontHeight() + 1, inner, C.text) + 8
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
    if State.resting then at = drawNotice(panel, x, at, left, H.text("Resting")) + PAD end
    at = drawActions(panel, x, at, left)
    at = drawRoads(panel, x, at, left) + PAD
    drawLog(panel, x, at, left, bottom)
    drawBonuses(panel, x + left + PAD, y, w - left - PAD, h)
end

function Home.wheel(del)
    Home.scroll = Home.scroll + del * Theme.fontHeight() * 3
end
