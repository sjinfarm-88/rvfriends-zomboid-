require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/XPFeed"
require "RVFUI/Scroll"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
local XP = UI.XPFeed
if UI.Skills then return end

local Skills = {}
UI.Skills = Skills

local FILE = "RVFUI_skills.txt"
local SAMPLE_MS = 30000
local WINDOW_MS = 30 * 60000
local MIN_SPAN_MS = 60000
local FLASH_MS = 3000
local UNLOCKS_SHOWN = 6
local GENES = "rvf_genes"
local INDEX_JOB = "skill unlock list"
local INDEX_DELAY_MS = 3000
local INDEX_SLICE_MS = 2

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or nil
end

function Skills.defaults()
    return { pinned = {}, goals = {}, trained = false, folded = {}, look = "new", show = "all" }
end
Skills.settings = Skills.defaults()

local function keys(set)
    local out = {}
    for k in pairs(set) do out[#out + 1] = k end
    table.sort(out)
    return table.concat(out, ",")
end

function Skills.encode(s)
    local goals = {}
    for id, level in pairs(s.goals) do goals[#goals + 1] = id .. ":" .. level end
    table.sort(goals)
    return { "pinned=" .. keys(s.pinned), "goals=" .. table.concat(goals, ","), "trained=" .. (s.trained and "1" or "0"),
        "folded=" .. keys(s.folded), "look=" .. s.look, "show=" .. s.show }
end

function Skills.decode(lines)
    local s = Skills.defaults()
    local kv = Float.pairsOf(lines)
    for id in (kv.pinned or ""):gmatch("[^,]+") do s.pinned[id] = true end
    for id in (kv.folded or ""):gmatch("[^,]+") do s.folded[id] = true end
    for id, level in (kv.goals or ""):gmatch("([^,:]+):(%d+)") do s.goals[id] = tonumber(level) end
    s.trained = kv.trained == "1"
    if kv.look == "plain" then s.look = "plain" end
    if kv.show == "begun" or kv.show == "pinned" then s.show = kv.show end
    return s
end

function Skills.save() Float.writeLines(FILE, Skills.encode(Skills.settings)) end

function Skills.load()
    local lines = Float.readLines(FILE)
    if lines then Skills.settings = Skills.decode(lines) end
end

Skills.track = { playMs = 0, lastMs = nil, nextSample = 0, samples = {} }

function Skills.totals(player)
    local out = {}
    for _, s in ipairs(XP.skills()) do
        out[s.id] = num(function() return player:getXp():getXP(s.perk) end)
    end
    return out
end

function Skills.sample(player, now, paused)
    local t = Skills.track
    if t.lastMs and not paused then t.playMs = t.playMs + math.min(now - t.lastMs, 5000) end
    t.lastMs = now
    if paused or t.playMs < t.nextSample then return end
    t.nextSample = t.playMs + SAMPLE_MS
    table.insert(t.samples, { at = t.playMs, xp = Skills.totals(player) })
    while #t.samples > 2 and t.samples[2].at <= t.playMs - WINDOW_MS do table.remove(t.samples, 1) end
end

function Skills.pace(id, current)
    local t = Skills.track
    local first = t.samples[1]
    if not first or not first.xp[id] or not current then return nil end
    local span = t.playMs - first.at
    if span < MIN_SPAN_MS then return nil end
    local gained = current - first.xp[id]
    if gained <= 0.001 then return 0 end
    return gained / (span / 3600000)
end

function Skills.duration(hours)
    if hours < 1 / 60 then return "under a minute" end
    if hours < 1 then return math.floor(hours * 60 + 0.5) .. " min" end
    if hours < 10 then
        local h = math.floor(hours)
        local m = math.floor((hours - h) * 60 + 0.5)
        return m > 0 and (h .. " h " .. m .. " min") or (h .. " h")
    end
    return math.floor(hours + 0.5) .. " h"
end

function Skills.xpToLevel(player, perk, goal)
    local total = num(function() return player:getXp():getXP(perk) end) or 0
    return math.max(0, XP.levelBase(perk, goal) - total)
end

local function perkId(perk)
    local ok, t = pcall(function() return perk:getType() end)
    return ok and t and tostring(t) or nil
end

local function recipeName(recipe)
    local ok, name = pcall(function() return recipe:getTranslationName() end)
    if ok and name and name ~= "" then return name end
    ok, name = pcall(function() return recipe:getName() end)
    return ok and name or "?"
end

local function addSkills(index, recipe, countFn, getFn, kind, together)
    local count = num(function() return recipe[countFn](recipe) end) or 0
    local asked = {}
    for i = 0, count - 1 do
        local ok, req = pcall(function() return recipe[getFn](recipe, i) end)
        if ok and req then
            local perk = req:getPerk()
            local id = perkId(perk)
            local level = num(function() return req:getLevel() end)
            if id and level and level > 0 and level <= 10 then asked[#asked + 1] = { id = id, level = level, perk = perk } end
        end
    end
    for _, a in ipairs(asked) do
        index[a.id] = index[a.id] or {}
        table.insert(index[a.id], { level = a.level, kind = kind, recipe = recipe, name = recipeName(recipe),
            asked = together and #asked > 1 and asked or nil })
    end
end

-- "Wooden Floor" is three recipes, one for each quality, so a later one of the same name is a better one
local function markBetter(unlocks)
    local first = {}
    for _, u in ipairs(unlocks) do
        if u.kind == "need" then
            u.better = first[u.name] ~= nil and first[u.name] ~= u.recipe
            first[u.name] = first[u.name] or u.recipe
        end
    end
end

local function startIndex()
    local job = { index = {}, lists = {}, list = 1, at = 0 }
    local sm = getScriptManager()
    for _, getter in ipairs({ "getAllCraftRecipes", "getAllBuildableRecipes" }) do
        local ok, list = pcall(function() return sm[getter](sm) end)
        if ok and list then job.lists[#job.lists + 1] = list end
    end
    return job
end

function Skills.indexStep(budgetMs)
    if Skills.index then return true end
    local job = Skills.indexJob or startIndex()
    Skills.indexJob = job
    local stopAt = budgetMs and getTimestampMs() + budgetMs
    while job.list <= #job.lists do
        local list = job.lists[job.list]
        if job.at >= list:size() then
            job.list, job.at = job.list + 1, 0
        else
            local recipe = list:get(job.at)
            job.at = job.at + 1
            addSkills(job.index, recipe, "getAutoLearnAllSkillCount", "getAutoLearnAllSkill", "learn", true)
            addSkills(job.index, recipe, "getAutoLearnAnySkillCount", "getAutoLearnAnySkill", "learn")
            addSkills(job.index, recipe, "getRequiredSkillCount", "getRequiredSkill", "need", true)
            if stopAt and getTimestampMs() >= stopAt then return false end
        end
    end
    for _, unlocks in pairs(job.index) do
        table.sort(unlocks, function(a, b)
            if a.level ~= b.level then return a.level < b.level end
            if a.name ~= b.name then return a.name < b.name end
            return a.kind < b.kind
        end)
        markBetter(unlocks)
    end
    Skills.index, Skills.indexJob = job.index, nil
    return true
end

function Skills.unlockIndex()
    if not Skills.index then UI.guard(INDEX_JOB, Skills.indexStep) end
    return Skills.index or {}
end

function Skills.unlocksAt(player, id, level)
    local out, seen = {}, {}
    for _, u in ipairs(Skills.unlockIndex()[id] or {}) do
        if u.level == level and not seen[u.name] then
            seen[u.name] = true
            local ok, known = pcall(function() return player:isRecipeKnown(u.recipe) end)
            local taughtOk, taught = pcall(function() return u.recipe:needToBeLearn() end)
            out[#out + 1] = { name = u.name, kind = u.kind, known = ok and known == true, better = u.better, asked = u.asked,
                taught = taughtOk and taught == true }
        end
    end
    return out
end

function Skills.unlockText(unlocks)
    local learn, make, shown, total = {}, {}, 0, 0
    for _, u in ipairs(unlocks) do
        if not (u.kind == "learn" and u.known) then
            total = total + 1
            if shown < UNLOCKS_SHOWN then
                shown = shown + 1
                table.insert(u.kind == "learn" and learn or make, u.name)
            end
        end
    end
    if total == 0 then return nil end
    local parts = {}
    if #learn > 0 then parts[#parts + 1] = "learn " .. table.concat(learn, ", ") end
    if #make > 0 then parts[#parts + 1] = "can make " .. table.concat(make, ", ") end
    local text = table.concat(parts, "; ")
    if total > shown then text = text .. " (+" .. (total - shown) .. " more)" end
    return text
end

function Skills.branchRate(player, id)
    local B = RVFBody
    if not B or not B.Client or not B.branchOf then return nil end
    local ok, rec = pcall(B.Client.get, player)
    local branch = ok and rec and B.branchOf(rec)
    return branch and branch.xp and branch.xp[id], branch
end

function Skills.branchBonus(player, id)
    local mul, branch = Skills.branchRate(player, id)
    if not mul then return nil end
    local nameOk, name = pcall(getText, "UI_rvfbody_branch_" .. branch.id)
    return string.format("x%g XP from your %s path", mul, nameOk and name or branch.id)
end

function Skills.read(player)
    local cats, byName = {}, {}
    for _, s in ipairs(XP.skills()) do
        local level, cur, need, fill = XP.progress(player, s.perk)
        local total = num(function() return player:getXp():getXP(s.perk) end) or 0
        local cat = byName[s.category]
        if not cat then
            cat = { name = s.category, id = s.categoryId, list = {} }
            byName[s.category], cats[#cats + 1] = cat, cat
        end
        table.insert(cat.list, { id = s.id, name = s.name, category = s.category, categoryId = s.categoryId, perk = s.perk,
            level = level, cur = cur, need = need, fill = fill, total = total, max = 10, begun = total > 0 or level > 0 })
    end
    local g = XP.genes(player)
    if g then
        cats[#cats + 1] = { name = "Genetics", id = "Genetics", list = { { id = GENES, name = "Genetics", category = "Genetics",
            categoryId = "Genetics", level = g.level, cur = g.xp, need = g.need, fill = math.min(1, g.xp / math.max(g.need, 1)),
            total = g.xp, max = g.max, genes = true, begun = true } } }
    end
    return cats
end

function Skills.rows(player, search, settings, read)
    local rows, byCat, cats = {}, {}, {}
    search = (search or ""):lower()
    for _, cat in ipairs(read or Skills.read(player)) do
        local list = {}
        for _, r in ipairs(cat.list) do
            local match = search == "" or r.name:lower():find(search, 1, true) or r.category:lower():find(search, 1, true)
            if match and (not settings.trained or r.begun) then list[#list + 1] = r end
        end
        if #list > 0 then byCat[cat.name], cats[#cats + 1] = list, cat end
    end
    local pinned = {}
    for _, cat in ipairs(cats) do
        for _, r in ipairs(byCat[cat.name]) do
            if settings.pinned[r.id] then pinned[#pinned + 1] = r end
        end
    end
    if #pinned > 0 then
        rows[#rows + 1] = { header = true, name = "Pinned", key = "_pinned", count = #pinned }
        if not settings.folded._pinned then
            for _, r in ipairs(pinned) do rows[#rows + 1] = r end
        end
    end
    for _, cat in ipairs(cats) do
        local list = byCat[cat.name]
        rows[#rows + 1] = { header = true, name = cat.name, key = cat.name, categoryId = cat.id, count = #list }
        if not settings.folded[cat.name] then
            for _, r in ipairs(list) do rows[#rows + 1] = r end
        end
    end
    return rows
end

function Skills.sideText(player, row)
    if row.genes then return row.level >= row.max and "top level" or nil end
    if row.level >= 10 then return "top level" end
    local goal = Skills.settings.goals[row.id]
    if goal and goal > row.level then
        return "goal " .. goal .. ": " .. XP.groupDigits(Skills.xpToLevel(player, row.perk, goal)) .. " XP"
    end
    local pace = Skills.pace(row.id, row.total)
    if pace and pace > 0 then
        return "level " .. (row.level + 1) .. " in " .. Skills.duration((row.need - row.cur) / pace)
    end
    return nil
end

function Skills.details(player, row)
    local lines = {}
    local function add(text, c) lines[#lines + 1] = { text = text, c = c or C.text } end
    if row.genes then
        add("Genetics level " .. row.level .. " of " .. row.max, C.accent)
        add(XP.groupDigits(row.cur) .. " / " .. XP.groupDigits(row.need) .. " toward the next level", C.dim)
        add("Open the Body tab for what each level gives you", C.dim)
        return lines
    end
    add(row.name .. "  level " .. row.level, C.accent)
    if row.level < 10 then
        add(XP.groupDigits(row.cur) .. " / " .. XP.groupDigits(row.need) .. " XP into level " .. (row.level + 1), C.dim)
    end
    local boosts = XP.boostText(player, row.perk)
    local branch = Skills.branchBonus(player, row.id)
    if branch then boosts = boosts ~= "" and (boosts .. "   " .. branch) or branch end
    if boosts ~= "" then add(boosts, C.good) end
    local pace = Skills.pace(row.id, row.total)
    if pace == nil then
        add("Pace: needs a minute of play to measure", C.faint)
    elseif pace <= 0 then
        add("Pace: no XP in the last 30 minutes of play", C.faint)
    else
        local text = "Pace: " .. XP.groupDigits(pace) .. " XP an hour"
        if row.level < 10 then text = text .. ", level " .. (row.level + 1) .. " in about " .. Skills.duration((row.need - row.cur) / pace) end
        add(text, C.text)
    end
    local goal = Skills.settings.goals[row.id]
    if goal and goal > row.level then
        local left = Skills.xpToLevel(player, row.perk, goal)
        local text = "Goal level " .. goal .. ": " .. XP.groupDigits(left) .. " XP left"
        if pace and pace > 0 then text = text .. ", about " .. Skills.duration(left / pace) end
        add(text, C.accent)
    end
    for level = row.level + 1, math.min(10, row.level + 2) do
        local text = Skills.unlockText(Skills.unlocksAt(player, row.id, level))
        if text then add("At level " .. level .. ": " .. text, C.text) end
    end
    return lines
end

require "RVFUI/SkillRoad"
require "RVFUI/SkillsBoard"

local Panel = ISPanel:derive("RVFUISkills")
Skills.Panel = Panel

function Panel:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.background = false
    o.search = ""
    o.rows = {}
    o.scroll = 0
    o.hits = {}
    o.levels = {}
    o.flash = {}
    o.fontH = Theme.fontHeight()
    o.rowH = o.fontH + 10
    return o
end

function Panel:ensureControls()
    if self.searchBox or not self.rvf then return end
    local box = ISTextEntryBox:new("", 0, 0, 200, self.fontH + 8)
    box.font = Theme.font()
    box.onTextChange = function()
        self.search = box:getInternalText() or ""
        self.scroll = 0
        self.searched = true
        self:rebuild()
    end
    self.rvf.addControl(box)
    box:setClearButton(true)
    self.searchBox = box
    self:layout()
end

function Panel:board()
    return Skills.settings.look == "new" and not UI.stopped[UI.SkillsBoard.WHAT] and UI.SkillsBoard.fits(self)
end

function Panel:layout()
    if not self.searchBox or not self.rvf then return end
    local w = self:board() and UI.SkillsBoard.searchWidth() or math.floor(self.width * 0.32)
    self.rvf.placeControl(self.searchBox, 0, 0, w, self.fontH + 8)
    self.searchBox:setPlaceholderText(self:board() and UI.SkillsBoard.SEARCH or "")
end

function Panel:rebuild()
    if not self.player then return end
    local readOk, all = pcall(Skills.read, self.player)
    self.all = readOk and all or {}
    local ok, rows = pcall(Skills.rows, self.player, self.search, Skills.settings, self.all)
    self.rows = ok and rows or {}
    self.failed = not (ok and readOk)
    local now = getTimestampMs()
    local last, first, picked = XP.settings and XP.settings.last, nil, nil
    for _, cat in ipairs(self.all) do
        for _, r in ipairs(cat.list) do
            local before = self.levels[r.id]
            if before and r.level > before then self.flash[r.id] = now end
            self.levels[r.id] = r.level
            first = first or r.id
            if r.id == last then picked = r.id end
        end
    end
    self.selected = self.selected or picked or first
    if self:board() then UI.guard(UI.SkillsBoard.WHAT, UI.SkillsBoard.read, self) end
end

function Panel:refresh()
    if not self:getIsVisible() then return end
    self:ensureControls()
    self:rebuild()
end

function Panel:onShow()
    Skills.load()
    self:ensureControls()
    self:rebuild()
end

function Panel:hit(kind, x, y, w, h, data)
    table.insert(self.hits, { kind = kind, x = x, y = y, w = w, h = h, data = data })
end

function Panel:hitAt(x, y)
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then return h end
    end
    return nil
end

function Panel:button(label, x, y, kind, data, on)
    local w = Theme.textWidth(label) + 20
    local h = self.fontH + 8
    local mx, my = self:getMouseX(), self:getMouseY()
    local over = mx >= x and mx < x + w and my >= y and my < y + h
    local c = on and C.select or C.row
    self:drawRect(x, y, w, h, over and 1 or 0.85, c.r, c.g, c.b)
    self:drawRectBorder(x, y, w, h, 0.6, C.faint.r, C.faint.g, C.faint.b)
    Theme.text(self, label, x + 10, y + 4, on and C.text or C.dim)
    self:hit(kind, x, y, w, h, data)
    return w
end

function Panel:rowById(id)
    for _, r in ipairs(self.rows) do
        if r.id == id and not r.header then return r end
    end
    return nil
end

function Panel:drawHeader(r, x, y, w)
    local c = r.key == "_pinned" and C.accent or XP.colour(r.categoryId)
    self:drawRect(x, y + self.rowH - 4, w, 1, 0.5, c.r, c.g, c.b)
    local sign = (Skills.settings.folded[r.key] and "+ " or "- ")
    Theme.text(self, sign .. r.name .. "  " .. r.count, x + 2, y + (self.rowH - self.fontH) / 2, c)
    self:hit("fold", x, y, w, self.rowH, r.key)
end

function Panel:drawSkill(r, x, y, w, now)
    local rowH = self.rowH
    local mx, my = self:getMouseX(), self:getMouseY()
    local over = mx >= x and mx < x + w and my >= y and my < y + rowH
    if over then self.hover = r.id end
    local sel = self.selected == r.id
    local bg = sel and C.select or C.row
    self:drawRect(x, y, w, rowH - 2, (over or sel) and 0.8 or 0.4, bg.r, bg.g, bg.b)
    local flash = self.flash[r.id] and now - self.flash[r.id] < FLASH_MS
    if flash then
        local a = 0.5 * (1 - (now - self.flash[r.id]) / FLASH_MS)
        self:drawRect(x, y, w, rowH - 2, a, C.accent.r, C.accent.g, C.accent.b)
    end
    local cat = XP.colour(r.categoryId)
    local is = rowH - 8
    local icon = XP.icon(r.id)
    if icon then self:drawTextureScaledAspect(icon, x + 6, y + 3, is, is, 1, 1, 1, 1) end
    local star = Skills.settings.pinned[r.id]
    local nameX = x + 12 + is
    local nameW = math.floor(w * 0.24)
    Theme.text(self, Theme.fit(r.name .. (star and " *" or ""), nameW), nameX, y + (rowH - self.fontH) / 2 - 1, star and C.accent or C.text)
    local bx = nameX + nameW + 6
    local badge = tostring(r.level)
    local bw = Theme.textWidth("10") + 10
    self:drawRect(bx, y + 3, bw, rowH - 8, 0.9, 0.22, 0.20, 0.18)
    Theme.text(self, badge, bx + (bw - Theme.textWidth(badge)) / 2, y + (rowH - self.fontH) / 2 - 1, C.text)
    local side = Skills.sideText(self.player, r) or ""
    local sideW = math.floor(w * 0.26)
    local barX = bx + bw + 8
    local barW = math.max(20, x + w - sideW - 8 - barX)
    local barH = math.max(6, math.floor(rowH * 0.3))
    local barY = y + (rowH - barH) / 2 - 1
    self:drawRect(barX, barY, barW, barH, 0.9, 0.22, 0.20, 0.18)
    self:drawRect(barX, barY, barW * r.fill, barH, 1, cat.r, cat.g, cat.b)
    local goal = Skills.settings.goals[r.id]
    if goal and goal == r.level + 1 then self:drawRect(barX + barW - 2, barY - 2, 2, barH + 4, 1, C.accent.r, C.accent.g, C.accent.b) end
    Theme.textRight(self, Theme.fit(side, sideW), x + w - 6, y + (rowH - self.fontH) / 2 - 1, C.dim)
    self:hit("skill", x, y, w, rowH - 2, r)
end

function Panel:detailsHeight()
    return (self.fontH + 2) * 7 + 12
end

function Panel:drawDetails(y, h)
    Theme.panel(self, Theme.tex.inner, 0, y, self.width, h, 0.95)
    local r = self:rowById(self.hover or self.selected)
    if not r then
        Theme.text(self, "Point at a skill to see its details", 12, y + 8, C.faint)
        return
    end
    local key = r.id .. ":" .. r.total .. ":" .. tostring(Skills.settings.goals[r.id]) .. ":" .. math.floor(getTimestampMs() / 2000)
    if self.detailKey ~= key then
        local ok, lines = pcall(Skills.details, self.player, r)
        self.detailKey, self.detailLines = key, ok and lines or {}
    end
    local lines = self.detailLines
    local ty = y + 6
    for _, line in ipairs(lines) do
        if ty + self.fontH > y + h then break end
        Theme.text(self, Theme.fit(line.text, self.width - 24), 12, ty, line.c)
        ty = ty + self.fontH + 2
    end
end

function Panel:prerender()
    if self:board() then UI.Sheet.back(self) end
end

function Panel:render()
    self.hits = {}
    self.hover = nil
    local now = getTimestampMs()
    if self:board() then
        self.bar = nil
        UI.guard(UI.SkillsBoard.WHAT, UI.SkillsBoard.draw, self)
        if UI.stopped[UI.SkillsBoard.WHAT] then
            self:clearStencilRect()
            self:layout()
        end
        return
    end
    local x0 = math.floor(self.width * 0.32) + 10
    x0 = x0 + self:button("Trained only", x0, 0, "trained", nil, Skills.settings.trained) + 8
    if UI.SkillsBoard.fits(self) then self:button("RVF layout", x0, 0, "look", "new") end
    local hint = "Right-click a skill to pin it or set a goal"
    local hintW = Theme.textWidth(hint) + 16
    Theme.hint(self, hint, self.width - hintW, 4, hintW)
    local top = self.fontH + 14
    local detailsH = self:detailsHeight()
    local listH = self.height - top - detailsH - 6
    Theme.panel(self, Theme.tex.inner, 0, top, self.width, listH, 0.9)
    local total = #self.rows * self.rowH
    self.scroll = math.max(0, math.min(self.scroll, total - (listH - 12)))
    self:setStencilRect(0, top + 6, self.width, listH - 12)
    local first = math.floor(self.scroll / self.rowH) + 1
    local last = math.min(#self.rows, first + math.ceil(listH / self.rowH) + 1)
    for i = first, last do
        local r = self.rows[i]
        local y = top + 6 + (i - 1) * self.rowH - self.scroll
        if r.header then self:drawHeader(r, 6, y, self.width - 12) else self:drawSkill(r, 6, y, self.width - 12, now) end
    end
    self:clearStencilRect()
    self.bar = { x = self.width - UI.Scroll.WIDTH - 1, y = top + 6, h = listH - 12, content = total, scroll = self.scroll }
    UI.Scroll.draw(self, self.bar, self.barGrab ~= nil)
    if #self.rows == 0 then
        local text = self.failed and "Your skills could not be read" or
            (self.search ~= "" and "No skill matches the search" or "No trained skills yet")
        Theme.text(self, text, 14, top + 12, C.faint)
    end
    self:drawDetails(self.height - detailsH, detailsH)
end

function Panel:onMouseDown(x, y)
    local h = self:hitAt(x, y)
    if not h then return true end
    if h.kind == "trained" then
        Skills.settings.trained = not Skills.settings.trained
        Skills.save()
        self.scroll = 0
        self:rebuild()
    elseif h.kind == "fold" then
        local f = Skills.settings.folded
        f[h.data] = not f[h.data] or nil
        Skills.save()
        self:rebuild()
    elseif h.kind == "skill" then
        self.selected = h.data.id
        self:rebuild()
    elseif h.kind == "look" then
        Skills.settings.look = h.data
        Skills.save()
        self.scroll = 0
        self:layout()
        self:rebuild()
    elseif h.kind == "show" then
        Skills.settings.show = h.data
        Skills.save()
        self.scroll = 0
        self:rebuild()
    elseif h.kind == "pin" then
        Skills.togglePin(h.data.id)
        self:rebuild()
    elseif h.kind == "level" then
        local row, level = h.data.row, h.data.level
        Skills.setGoal(row.id, Skills.settings.goals[row.id] ~= level and level or nil)
        self:rebuild()
    end
    self.pressed = h.kind
    return true
end

-- The menu opens when the button is let go, or the same click would already pick from it
function Panel:onMouseUp(x, y)
    local pressed, h = self.pressed, self:hitAt(x, y)
    self.pressed = nil
    if pressed == "goal" and h and h.kind == "goal" then self:openActions(h.data, h.x, h.y + h.h + 4) end
    return true
end

function Skills.togglePin(id)
    Skills.settings.pinned[id] = not Skills.settings.pinned[id] or nil
    Skills.save()
end

function Skills.setGoal(id, level)
    Skills.settings.goals[id] = level
    Skills.save()
end

function Skills.actions(row, after)
    local list = {}
    local function add(label, fn)
        list[#list + 1] = { label = label, enabled = true, run = function()
            fn()
            if after then after() end
        end }
    end
    add(Skills.settings.pinned[row.id] and "Unpin" or "Pin to the top", function() Skills.togglePin(row.id) end)
    if row.genes or row.level >= 10 then return list end
    local goal = Skills.settings.goals[row.id]
    for level = row.level + 1, 10 do
        if level ~= goal then add("Set goal: level " .. level, function() Skills.setGoal(row.id, level) end) end
    end
    if goal then add("Clear the goal (level " .. goal .. ")", function() Skills.setGoal(row.id, nil) end) end
    return list
end

function Panel:openActions(row, x, y)
    local actions = Skills.actions(row, function() self:rebuild() end)
    if self.rvf and self.rvf.host == "hub" and self.rvf.openMenu then
        self.rvf.openMenu(x, y, row.name, actions)
        return
    end
    local menu = ISContextMenu.get(self.player:getPlayerNum(), getMouseX(), getMouseY())
    if menu then
        for _, a in ipairs(actions) do menu:addOption(a.label, nil, a.run) end
    end
end

function Panel:onRightMouseUp(x, y)
    local h = self:hitAt(x, y)
    if h and h.kind == "skill" then self:openActions(h.data, x, y) end
    return true
end

function Panel:onMouseWheel(del)
    self.scroll = self.scroll + del * self.rowH * 2
    return true
end

UI.Scroll.listPanel(Panel)

local nextTick = 0
function Skills.onTick()
    local now = getTimestampMs()
    if not Skills.index then
        Skills.indexFrom = Skills.indexFrom or now + INDEX_DELAY_MS
        if now >= Skills.indexFrom then UI.guard(INDEX_JOB, Skills.indexStep, INDEX_SLICE_MS) end
    end
    if now < nextTick then return end
    nextTick = now + 1000
    local player = getSpecificPlayer(0)
    if not player or player:isDead() then return end
    local paused = isGamePaused and isGamePaused() == true
    pcall(Skills.sample, player, now, paused)
end

Events.OnTick.Add(Skills.onTick)

UI.registerTab({
    id = "skills",
    title = "Skills",
    order = 40,
    icon = "Item_Book",
    create = function(player, x, y, w, h) return Panel:new(x, y, w, h, player) end,
    layout = function(panel) panel:layout() end,
    onShow = function(panel) panel:onShow() end,
    refresh = function(panel) panel:refresh() end,
})

return Skills
