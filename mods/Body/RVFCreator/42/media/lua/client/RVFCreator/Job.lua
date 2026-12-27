require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Widgets"
require "RVFCreator/Sections"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local W = C.Widgets
local S = C.Sections
local col = C.color
local T = C.text
local sz = D.px
local Job = {}
C.Job = Job

function Job.list(pane)
    if pane.ready then
        local rows = { W.back(T("UI_RVFCreator_readyMade", "Ready-made starts"), { key = "ready:back", click = function() pane.ready = nil; pane.scroll = 0; pane:rebuild() end }) }
        return S.append(rows, S.archetypes(pane))
    end
    local rows = { W.link(T("UI_RVFCreator_readyMade", "Ready-made starts"), T("UI_RVFCreator_readySee", "Job, traits and clothes in one click"),
        { key = "ready:open", click = function() pane.ready = true; pane.scroll = 0; pane:rebuild() end }) }
    return S.append(rows, S.job(pane))
end

-- Forced by the game: a job's text ends with the names of its free traits, which the card already lists.
function Job.ownText(text, gives)
    local given = {}
    for name in string.gmatch(gives or "", "[^,]+") do given[(name:gsub("^%s+", ""):gsub("%s+$", ""))] = true end
    local lines = {}
    for line in string.gmatch(text .. "\n", "(.-)\n") do table.insert(lines, line) end
    while #lines > 0 do
        local last = lines[#lines]:gsub("^%s+", ""):gsub("%s+$", "")
        if last ~= "" and not given[last] then break end
        table.remove(lines)
    end
    return table.concat(lines, "\n")
end

local function facts(def)
    local out = { def = def, boosts = {} }
    for _, b in ipairs(M.boosts(def)) do table.insert(out.boosts, b) end
    table.sort(out.boosts, function(a, b) return a.level > b.level end)
    out.gives = S.grantedNames(def)
    out.text = Job.ownText(D.plain(def:getDescription()), out.gives)
    return out
end

local function hovered(screen)
    return screen.hover and screen.hover.def
end

local function factCard(pane, kind, nameOf, costOf, current)
    local cache
    return {
        h = pane.h,
        draw = function(ui, x, y, w, h)
            local t = pane.screen.hover
            local def = t and t.def and t.key:find(kind, 1, true) == 1 and t.def or current()
            if not def then return end
            if not cache or cache.def ~= def or cache.w ~= w then
                cache = facts(def)
                cache.w = w
                cache.lines = D.wrap(cache.text, D.FONT_SMALL, w - sz(88))
            end
            local lh = D.height(D.FONT_SMALL)
            D.texture(ui, kind == "job:" and D.jobIcon(def) or def:getTexture(), x, y + sz(4), sz(64), sz(64))
            local tx = x + sz(80)
            D.text(ui, D.fit(nameOf(def), D.FONT_LARGE, w - sz(200)), tx, y, col.text, D.FONT_LARGE)
            local cost = costOf(def)
            D.textRight(ui, S.pointsText(cost), x + w, y + sz(8), S.costColour(cost))
            local ty = y + sz(36)
            local room = math.floor((h - sz(40) - #cache.boosts * (lh + sz(6)) - (cache.gives ~= "" and lh + sz(8) or 0)) / lh)
            for i = 1, math.min(#cache.lines, math.max(1, room)) do
                local line = cache.lines[i]
                if i == room and #cache.lines > room then line = D.fit(line .. " " .. cache.lines[i + 1], D.FONT_SMALL, w - sz(80)) end
                D.text(ui, line, tx, ty, col.dim)
                ty = ty + lh
            end
            ty = math.max(ty + sz(8), y + sz(76))
            for _, b in ipairs(cache.boosts) do
                if ty + lh > y + h then break end
                D.text(ui, D.fit(b.name, D.FONT_SMALL, sz(140)), x, ty, col.dim)
                W.segments(ui, x + sz(150), ty + sz(4), w - sz(200), sz(11), math.max(0, b.level))
                D.textRight(ui, string.format("%+d", b.level), x + w, ty, b.level >= 0 and col.text or col.bad)
                ty = ty + lh + sz(6)
            end
            if cache.gives ~= "" and ty + lh <= y + h then
                D.text(ui, T("UI_RVFCreator_comesWith", "Comes with"), x, ty, col.dim)
                D.text(ui, D.fit(cache.gives, D.FONT_SMALL, w - sz(150)), x + sz(150), ty, col.elf)
            end
        end,
    }
end

function Job.card(pane)
    return { factCard(pane, "job:", function(d) return d:getUIName() end, function(d) return -d:getCost() end, M.profession) }
end

function Job.traitCard(pane)
    return { factCard(pane, "trait:", function(d) return d:getLabel() end, function(d) return d:getCost() end, function()
        local list = M.selectedTraits()
        return list[#list]
    end) }
end

function Job.traits(pane)
    local good, bad = S.traitTiles(pane, true), S.traitTiles(pane, false)
    if #good + #bad == 0 and pane.search ~= "" then return { S.noMatch(pane.search) } end
    return { W.strips({ { tiles = good, colour = col.good }, { tiles = bad, colour = col.bad } }, 2) }
end

function Job.givenAcross(w)
    return w > sz(700) and 5 or 3
end

function Job.givenRows(screen, w)
    return math.min(2, math.max(1, math.ceil(#S.givenTiles(screen) / Job.givenAcross(w))))
end

function Job.given(pane)
    local tiles = S.givenTiles(pane)
    if #tiles == 0 then return { W.note(T("UI_RVFCreator_noGiven", "Your job and heritage give no traits.")) } end
    return { W.strips({ { tiles = tiles, colour = col.elf, plain = true } }, Job.givenAcross(pane.w)) }
end

function Job.skills(pane)
    local list = {}
    for _, sk in ipairs(M.skills()) do table.insert(list, { name = sk.name, level = sk.level or 0 }) end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    local seen, change
    return { W.skills(list, 2, function(name)
        local def = hovered(pane.screen)
        if def ~= seen then
            seen, change = def, {}
            local job = def and pane.screen.hover.key:find("job:", 1, true) == 1
            local sign = def and not job and M.hasTrait(def) and -1 or 1
            if def then for _, b in ipairs(M.boosts(def)) do change[b.name] = (change[b.name] or 0) + sign * b.level end end
            local now = job and M.profession()
            if now then for _, b in ipairs(M.boosts(now)) do change[b.name] = (change[b.name] or 0) - b.level end end
        end
        local level = M.skillLevel(name)
        return math.max(0, math.min(10, level + (change and change[name] or 0)))
    end) }
end

return Job
