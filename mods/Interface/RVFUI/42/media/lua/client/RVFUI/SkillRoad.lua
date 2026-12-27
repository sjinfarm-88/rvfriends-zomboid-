require "RVFUI/Core"
require "RVFUI/Sheet"
require "RVFUI/XPFeed"

local UI = RVFUI
if UI.SkillRoad then return end

-- What each level of a skill brings, and the six facts above the skills
local Road = { LEVELS = 10 }
UI.SkillRoad = Road

local Sheet, XP = UI.Sheet, UI.XPFeed
local SEARCH_FROM = 3

local GROUPS = {
    { id = "new", label = "Make" },
    { id = "better", label = "Better" },
    { id = "learned", label = "Learned" },
    { id = "taught", label = "With its recipe" },
    { id = "asks", label = "With another skill" },
}

-- Some mods leave a recipe with its code name, such as "NCR_SewBandolier"
local function plainName(name)
    if not name:find(" ", 1, true) then
        name = name:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"):gsub("(%u)(%u%l)", "%1 %2")
    end
    return (name:gsub("^Make ", ""))
end

local function nameOf(id)
    for _, s in ipairs(XP.skills()) do if s.id == id then return s.name end end
    return id
end

-- The other skills a recipe asks for that are still too low, as "Tailoring 2"
local function lacks(player, id, asked)
    local out = {}
    for _, a in ipairs(asked or {}) do
        if a.id ~= id and player:getPerkLevel(a.perk) < a.level then out[#out + 1] = nameOf(a.id) .. " " .. a.level end
    end
    return #out > 0 and table.concat(out, ", ") or nil
end

local function groupOf(u, lacking)
    if lacking then return "asks" end
    if u.kind == "learn" then return "learned" end
    if u.taught and not u.known then return "taught" end
    return u.better and "better" or "new"
end

local function isFound(name, search)
    return #search >= SEARCH_FROM and plainName(name):lower():find(search, 1, true) ~= nil
end

local function levelOf(player, row, level, search)
    local by, names, found = {}, {}, nil
    local count = 0
    for _, u in ipairs(UI.Skills.unlocksAt(player, row.id, level)) do
        local name, hit = plainName(u.name), isFound(u.name, search)
        count = count + 1
        if hit then
            found = found or {}
            found[#found + 1] = name
        else
            names[#names + 1] = name
        end
        if not (u.kind == "learn" and u.known) then
            local lacking = lacks(player, row.id, u.asked)
            local id = groupOf(u, lacking) .. (hit and "_found" or "")
            by[id] = by[id] or {}
            table.insert(by[id], lacking and name .. " (" .. lacking .. ")" or name)
        end
    end
    local groups = {}
    for _, tail in ipairs({ "_found", "" }) do
        for _, g in ipairs(GROUPS) do
            local list = by[g.id .. tail]
            if list then groups[#groups + 1] = { label = g.label, id = g.id, names = list, found = tail ~= "" } end
        end
    end
    -- Some mods describe a level in words, the way the game's own skill window shows it
    local said = getTextOrNull("IGUI_perks_" .. row.id .. "_Description" .. level)
    if said == "" then said = nil end
    return { level = level, groups = groups, names = names, count = count, said = said, found = found,
        xp = level > row.level and UI.Skills.xpToLevel(player, row.perk, level) or 0 }
end

function Road.levels(player, row, search)
    local out = {}
    for level = 1, Road.LEVELS do out[level] = levelOf(player, row, level, (search or ""):lower()) end
    return out
end

-- The lowest level of a skill that allows something with these words in its name, by itself if it can
function Road.find(id, search)
    if #search < SEARCH_FROM then return nil end
    local shared
    for _, u in ipairs(UI.Skills.unlockIndex()[id] or {}) do
        if isFound(u.name, search) then
            if not u.asked then return { name = plainName(u.name), level = u.level, alone = true } end
            shared = shared or { name = plainName(u.name), level = u.level }
        end
    end
    return shared
end

function Road.hours(row)
    if row.genes or row.level >= row.max then return nil end
    local pace = UI.Skills.pace(row.id, row.total)
    return pace and pace > 0 and (row.need - row.cur) / pace or nil
end

local function closest(rows)
    local best, bestHours
    for _, r in ipairs(rows) do
        local hours = Road.hours(r)
        if hours and (not bestHours or hours < bestHours) then best, bestHours = r, hours end
    end
    if best then return best, "in " .. UI.Skills.duration(bestHours) end
    for _, r in ipairs(rows) do
        if r.begun and r.level < r.max and (not best or r.fill > best.fill) then best = r end
    end
    return best, best and math.floor(best.fill * 100) .. "% there" or ""
end

local function fastest(rows)
    local best, bestPace
    for _, r in ipairs(rows) do
        local pace = not r.genes and UI.Skills.pace(r.id, r.total) or 0
        if pace > 0 and (not bestPace or pace > bestPace) then best, bestPace = r, pace end
    end
    return best, bestPace
end

function Road.goal(player, row)
    local goal = UI.Skills.settings.goals[row.id]
    if row.genes or not goal or goal <= row.level then return nil end
    local left = UI.Skills.xpToLevel(player, row.perk, goal)
    local pace = UI.Skills.pace(row.id, row.total)
    return goal, left, pace and pace > 0 and left / pace or nil
end

local function nearestGoal(player, rows)
    local best, bestGoal, bestLeft, bestHours
    for _, r in ipairs(rows) do
        local goal, left, hours = Road.goal(player, r)
        if goal and (not bestLeft or left < bestLeft) then best, bestGoal, bestLeft, bestHours = r, goal, left, hours end
    end
    return best, bestGoal, bestLeft, bestHours
end

local function fact(title, row, value, remark, share, c) return { title, value, remark, share, c, row = row } end

function Road.strip(player, rows)
    local out = {}
    local near, when = closest(rows)
    out[1] = near and fact("Closest", near, near.name .. " " .. near.level + 1, when, near.fill, Sheet.GREEN)
        or fact("Closest", nil, "Nothing begun", "", 0, Sheet.OFF)
    local quick, pace = fastest(rows)
    out[2] = quick and fact("Learning fastest", quick, quick.name, { "+" .. XP.groupDigits(pace) .. " XP an hour", "+" .. XP.groupDigits(pace) .. " an hour" }, quick.fill, Sheet.BLUE)
        or fact("Learning fastest", nil, "Nothing", "in the last half hour", 0, Sheet.OFF)
    local aim, goal, left, hours = nearestGoal(player, rows)
    out[3] = aim and fact("Your goal", aim, aim.name .. " " .. goal, hours and "in " .. UI.Skills.duration(hours)
        or XP.groupDigits(left) .. " XP to go", aim.total / math.max(1, aim.total + left), Sheet.AMBER)
        or fact("Your goal", nil, "None yet", { "click a level to set one", "click a level" }, 0, Sheet.OFF)
    local best, begun, count, books, bookRate, bookCount = nil, 0, 0, nil, 0, 0
    for _, r in ipairs(rows) do
        if not r.genes then
            count = count + 1
            if r.begun then begun = begun + 1 end
            if not best or r.level > best.level or r.level == best.level and r.fill > best.fill then best = r end
            local rate = XP.boosts(player, r.perk)
            if rate > 0 then bookCount = bookCount + 1 end
            if rate > bookRate then books, bookRate = r, rate end
        end
    end
    out[4] = best and best.begun and fact("Best", best, best.name .. " " .. best.level, "", best.level / best.max, XP.colour(best.categoryId))
        or fact("Best", nil, "Nothing begun", "", 0, Sheet.OFF)
    out[5] = fact("Skills begun", nil, begun .. " of " .. count, "", begun / math.max(1, count), Sheet.GREEN)
    out[6] = books and fact("Books at work", books, books.name .. string.format(" x%g", bookRate),
        bookCount > 1 and "and " .. bookCount - 1 .. " more" or "", 1, Sheet.BLUE)
        or fact("Books at work", nil, "None", "", 0, Sheet.OFF)
    return out
end

return Road
