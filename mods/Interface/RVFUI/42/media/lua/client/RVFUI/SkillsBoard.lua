require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Sheet"
require "RVFUI/Scroll"
require "RVFUI/XPFeed"
require "RVFUI/SkillRoad"

local UI = RVFUI
if UI.SkillsBoard then return end

-- The Skills page: every skill as a tile, and the road of levels of the chosen one beside them
local Board = { WHAT = "skills layout", SEARCH = "Search a skill, or what you want to make" }
UI.SkillsBoard = Board

local Theme, Sheet, XP, Road = UI.Theme, UI.Sheet, UI.XPFeed, UI.SkillRoad
local TEXT, DIM, OFF, PANEL, AMBER, GREEN = Sheet.TEXT, Sheet.DIM, Sheet.OFF, Sheet.PANEL, Sheet.AMBER, Sheet.GREEN
local px, unit, high, wide, body, head = Sheet.px, Sheet.unit, Sheet.high, Sheet.wide, Sheet.body, Sheet.head
local put, putRight, fit, art, box, over = Sheet.put, Sheet.putRight, Sheet.fit, Sheet.art, Sheet.box, Sheet.over

local MIN_W, MIN_H, COLUMNS, TILES_SHARE = 1100, 640, 3, 0.565
local FLASH_MS, POPUP_LINES = 3000, 16
local INK, AHEAD = { r = 0.06, g = 0.05, b = 0.05 }, { r = 0.30, g = 0.31, b = 0.33 }
local SHOWS = { { "all", "All" }, { "begun", "Begun" }, { "pinned", "Pinned" } }
local LABEL = { new = TEXT, better = Sheet.BLUE, learned = GREEN, taught = AMBER, asks = DIM }

function Board.fits(ui) return ui.width >= MIN_W * unit() and ui.height >= MIN_H * unit() end
function Board.searchWidth() return px(330) end

local function shown(row)
    local s = UI.Skills.settings
    if s.show == "begun" then return row.begun end
    if s.show == "pinned" then return s.pinned[row.id] == true end
    return true
end

-- The largest groups go first into the shortest column, so the three end at about the same height
local function columns(cats)
    local order, cols = {}, {}
    for i, cat in ipairs(cats) do order[i] = { at = i, cat = cat } end
    table.sort(order, function(a, b)
        if #a.cat.list ~= #b.cat.list then return #a.cat.list > #b.cat.list end
        return a.at < b.at
    end)
    for i = 1, COLUMNS do cols[i] = { rows = 0 } end
    for _, o in ipairs(order) do
        local short = cols[1]
        for i = 2, COLUMNS do if cols[i].rows + #cols[i] < short.rows + #short then short = cols[i] end end
        short[#short + 1] = o
        short.rows = short.rows + #o.cat.list
    end
    for _, col in ipairs(cols) do table.sort(col, function(a, b) return a.at < b.at end) end
    return cols
end

local function closer(a, b)
    if (a.alone == true) ~= (b.alone == true) then return a.alone == true end
    return a.level < b.level
end

local function firstFound(rows, found)
    local best
    for _, r in ipairs(rows) do
        local hit = found[r.id]
        if hit and hit.named then return r.id end
        if hit and (not best or closer(hit, found[best])) then best = r.id end
    end
    return best
end

function Board.read(ui)
    local search = ui.search:lower()
    local cats, rows, all, found = {}, {}, {}, search ~= "" and {} or nil
    for _, cat in ipairs(ui.all) do
        local list = {}
        for _, r in ipairs(cat.list) do
            all[#all + 1] = r
            if shown(r) then
                list[#list + 1], rows[#rows + 1] = r, r
                if found then
                    local named = r.name:lower():find(search, 1, true) or r.category:lower():find(search, 1, true)
                    found[r.id] = named and { named = true, level = 0 } or Road.find(r.id, search)
                end
            end
        end
        if #list > 0 then
            local begun = 0
            for _, r in ipairs(list) do if r.begun then begun = begun + 1 end end
            cats[#cats + 1] = { name = cat.name, id = cat.id, list = list, begun = begun }
        end
    end
    if ui.searched then
        ui.searched = nil
        ui.selected = found and firstFound(rows, found) or ui.selected
    end
    local row
    for _, r in ipairs(all) do if r.id == ui.selected then row = r end end
    ui.view = { cats = cats, cols = columns(cats), found = found, row = row or all[1], strip = Road.strip(ui.player, all),
        anyFound = not found or firstFound(rows, found) ~= nil }
    if ui.view.row and not ui.view.row.genes then
        ui.view.levels = Road.levels(ui.player, ui.view.row, search)
        ui.view.about = getTextOrNull("IGUI_perks_" .. ui.view.row.id .. "_Description")
    end
end

local function chip(ui, label, x, y, on, kind, data)
    local font = head()
    local w, h = wide(font, label) + px(20), high(font) + px(6)
    local hot = over(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, hot and 1 or 0.85, on and 0.17 or 0.1, on and 0.13 or 0.1, on and 0.07 or 0.11)
    ui:drawRectBorder(x, y, w, h, on and 0.8 or 0.3, on and AMBER.r or 0.6, on and AMBER.g or 0.6, on and AMBER.b or 0.6)
    put(ui, label, x + px(10), y + px(3), on and AMBER or hot and TEXT or DIM, font)
    ui:hit(kind, x, y, w, h, data)
    return w
end

local function drawTools(ui)
    local x = Board.searchWidth() + px(12)
    for _, s in ipairs(SHOWS) do x = x + chip(ui, s[2], x, 0, UI.Skills.settings.show == s[1], "show", s[1]) + px(8) end
    if not ui.view.anyFound then put(ui, "Nothing by that name", x + px(8), px(7), AMBER) end
    local label = "Plain layout"
    chip(ui, label, ui.width - wide(head(), label) - px(20), 0, false, "look", "plain")
end

-- One cell for each level: full when reached, partly full for the level being learned, underlined for the goal
local function cells(ui, row, x, y, w, h, c)
    local gap = px(2)
    local each = (w - gap * (row.max - 1)) / row.max
    local goal = UI.Skills.settings.goals[row.id]
    for i = 1, row.max do
        local cx = x + (i - 1) * (each + gap)
        ui:drawRect(cx, y, each, h, 0.13, 1, 1, 1)
        if i <= row.level then
            ui:drawRect(cx, y, each, h, 0.95, c.r, c.g, c.b)
        elseif i == row.level + 1 and row.fill > 0 then
            ui:drawRect(cx, y, each * row.fill, h, 0.6, c.r, c.g, c.b)
        end
        if goal == i and i > row.level then ui:drawRect(cx, y + h + px(2), each, px(2), 1, AMBER.r, AMBER.g, AMBER.b) end
    end
end

local function icon(ui, row, x, y, size, a, c)
    local tex = XP.icon(row.id)
    if tex then
        ui:drawTextureScaledAspect(tex, x, y, size, size, a, 1, 1, 1)
        return
    end
    local letter = row.name:sub(1, 1)
    art(ui, "disc", x, y, size, size, a * 0.4, c)
    put(ui, letter, x + (size - wide(head(), letter)) / 2, y + (size - high(head())) / 2, TEXT, head(), a)
end

local function beside(ui, row)
    local found = ui.view.found and ui.view.found[row.id]
    if found and found.name then return "level " .. found.level, AMBER end
    local hours = Road.hours(row)
    if hours then return UI.Skills.duration(hours), hours < 1 and GREEN or DIM end
    return nil
end

local function drawTile(ui, row, x, y, w, h, now)
    local c = XP.colour(row.categoryId)
    local faded = ui.view.found ~= nil and not ui.view.found[row.id]
    local quiet = faded or not row.begun and not ui.view.found
    local a = quiet and 0.35 or 1
    if over(ui, x, y, w, h) then ui:drawRect(x, y, w, h - px(2), 0.05, 1, 1, 1) end
    if ui.view.row and row.id == ui.view.row.id then
        ui:drawRect(x, y, w, h - px(2), 0.12, 1, 1, 1)
        ui:drawRect(x, y, px(3), h - px(2), 1, AMBER.r, AMBER.g, AMBER.b)
    end
    local since = ui.flash[row.id] and now - ui.flash[row.id]
    if since and since < FLASH_MS then ui:drawRect(x, y, w, h - px(2), 0.5 * (1 - since / FLASH_MS), AMBER.r, AMBER.g, AMBER.b) end
    local size = math.min(px(34), h - px(14))
    icon(ui, row, x + px(10), y + (h - size) / 2 - 1, size, a, c)
    if UI.Skills.settings.pinned[row.id] then
        local star = Theme.texture(Theme.tex.star)
        if star then ui:drawTextureScaled(star, x + px(6), y + px(3), px(13), px(13), 1, AMBER.r, AMBER.g, AMBER.b) end
    end
    local left, right = x + size + px(20), x + w - px(10)
    local level = tostring(row.level)
    local levelW = math.max(px(26), wide(head(), level) + px(8))
    putRight(ui, level, right, y + (h - high(head())) / 2, quiet and OFF or c, head())
    right = right - levelW
    local top = y + (h - high(head()) - px(10)) / 2 - px(2)
    local side, sideColour = beside(ui, row)
    local name = fit(row.name, right - left, head())
    put(ui, name, left, top, quiet and OFF or TEXT, head())
    if side and right - left - wide(head(), name) > wide(body(), side) + px(10) then
        putRight(ui, side, right, top + high(head()) - high(body()) - px(2), faded and OFF or sideColour)
    end
    cells(ui, row, left, top + high(head()) + px(2), right - left, px(6), faded and OFF or c)
end

local function drawTiles(ui, top, w, h, now)
    local gap, headH = px(12), high(head()) + px(12)
    local rowH, content = px(64), 0
    for _, col in ipairs(ui.view.cols) do
        if col.rows > 0 then rowH = math.min(rowH, math.floor((h - #col * (headH + px(4)) - (#col - 1) * gap) / col.rows)) end
    end
    rowH = math.max(rowH, high(head()) + px(12))
    for _, col in ipairs(ui.view.cols) do content = math.max(content, #col * (headH + px(4) + gap) - gap + col.rows * rowH) end
    ui.scroll = math.max(0, math.min(ui.scroll, content - h))
    local scrolls = content > h
    local colW = math.floor((w - (scrolls and UI.Scroll.WIDTH + px(6) or 0) - gap * (COLUMNS - 1)) / COLUMNS)
    if scrolls then ui:setStencilRect(0, top, w, h) end
    for k, col in ipairs(ui.view.cols) do
        local x, y = (k - 1) * (colW + gap), top - ui.scroll
        for _, o in ipairs(col) do
            local cat, c = o.cat, XP.colour(o.cat.id)
            local boxH = headH + #cat.list * rowH + px(4)
            box(ui, x, y, colW, boxH)
            ui:drawRect(x, y, colW, px(3), 1, c.r, c.g, c.b)
            put(ui, fit(cat.name, colW - px(90), head()), x + px(12), y + px(8), TEXT, head())
            putRight(ui, cat.begun .. " of " .. #cat.list, x + colW - px(12), y + px(12), DIM)
            for i, row in ipairs(cat.list) do
                local ry = y + headH + (i - 1) * rowH
                local from, to = math.max(ry, top), math.min(ry + rowH - px(2), top + h)
                if to > from then
                    drawTile(ui, row, x + px(4), ry, colW - px(8), rowH, now)
                    ui:hit("skill", x + px(4), from, colW - px(8), to - from, row)
                end
            end
            y = y + boxH + gap
        end
    end
    if scrolls then
        ui:clearStencilRect()
        ui.bar = { x = w - UI.Scroll.WIDTH - 1, y = top, h = h, content = content, scroll = ui.scroll }
        UI.Scroll.draw(ui, ui.bar, ui.barGrab ~= nil)
    end
    if #ui.view.cats == 0 then
        local text = UI.Skills.settings.show == "pinned" and "Nothing pinned yet. Right-click a skill to pin it." or "No skill begun yet."
        put(ui, ui.failed and "Your skills could not be read" or text, px(4), top + px(8), DIM, head())
    end
end

local function words(value, w, most)
    local lines, line = {}, ""
    for word in value:gmatch("%S+") do
        local longer = line == "" and word or line .. " " .. word
        if line ~= "" and wide(body(), longer) > w then
            lines[#lines + 1], line = line, word
        else
            line = longer
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    while #lines > most do
        lines[most] = lines[most] .. " " .. table.remove(lines, most + 1)
    end
    if lines[most] then lines[most] = fit(lines[most], w) end
    return lines
end

-- As many names behind their label as the lines hold. The last line says how many it leaves out.
local function flow(level, w, most)
    local lines, spare, cut = {}, wide(body(), ", +999 more"), false
    if level.said then
        for _, line in ipairs(words(level.said, w, most)) do lines[#lines + 1] = { text = line, c = TEXT, label = "" } end
    end
    for _, g in ipairs(level.groups) do
        if #lines >= most then
            cut = true
            break
        end
        local line = { label = g.label .. ":  ", c = g.found and AMBER or nil, mark = LABEL[g.id], text = "" }
        lines[#lines + 1] = line
        local room = w - wide(body(), line.label)
        for i, name in ipairs(g.names) do
            local longer = line.text == "" and name or line.text .. ", " .. name
            local last = #lines == most and i < #g.names
            if line.text ~= "" and wide(body(), longer) > room - (last and spare or 0) then
                if #lines == most then
                    line.text, cut = line.text .. ", +" .. #g.names - i + 1 .. " more", true
                    break
                end
                line.text = line.text .. ","
                line = { label = "", c = line.c, text = name, inset = w - room }
                lines[#lines + 1] = line
            else
                line.text = longer
            end
        end
    end
    return lines, cut
end

local function putLines(ui, lines, x, y, w, c)
    for _, line in ipairs(lines) do
        local lx = x + (line.inset or 0)
        if line.label ~= "" then
            put(ui, line.label, lx, y, line.c or line.mark)
            lx = lx + wide(body(), line.label)
        end
        put(ui, fit(line.text, x + w - lx), lx, y, line.c or c)
        y = y + high(body())
    end
end

local function facts(ui, row)
    local Skills, out = UI.Skills, {}
    if row.genes then return {} end
    local hours = Road.hours(row)
    if row.level < row.max then
        out[1] = { "Level " .. row.level + 1, hours and "in " .. Skills.duration(hours) or XP.groupDigits(row.need - row.cur) .. " XP to go", TEXT }
    else
        out[1] = { "Level " .. row.level, "the highest there is", GREEN }
    end
    local goal, left, goalHours = Road.goal(ui.player, row)
    out[2] = goal and { "Goal, level " .. goal, goalHours and "in " .. Skills.duration(goalHours) or XP.groupDigits(left) .. " XP to go", AMBER }
        or { "Goal", { "none, click a level", "none yet" }, OFF }
    local pace = Skills.pace(row.id, row.total)
    out[3] = { "Speed", not pace and "not yet known" or pace > 0 and XP.groupDigits(pace) .. " XP an hour" or "no XP lately", pace and pace > 0 and TEXT or OFF }
    local parts, short = {}, {}
    local books, trait = XP.boosts(ui.player, row.perk)
    if books > 0 then parts[#parts + 1] = string.format("book x%g", books) short[#short + 1] = "book" end
    if trait then parts[#parts + 1] = "trait " .. trait short[#short + 1] = "trait" end
    local path = Skills.branchRate(ui.player, row.id)
    if path then parts[#parts + 1] = string.format("path x%g", path) short[#short + 1] = "path" end
    out[4] = { "Faster by", #parts > 0 and { table.concat(parts, ", "), table.concat(short, ", ") } or { "nothing right now", "nothing" }, #parts > 0 and GREEN or OFF }
    return out
end

local function drawChosen(ui, row, x, y, w, c)
    local ix, iw = x + px(18), w - px(36)
    icon(ui, row, ix, y + px(14), px(44), 1, c)
    local right = x + w - px(18)
    if not row.genes and row.level < row.max then
        right = right - wide(head(), "Set a goal") - px(20)
        Sheet.button(ui, "Set a goal", right, y + px(14), nil, "goal", row)
        right = right - px(8)
    end
    local pin = UI.Skills.settings.pinned[row.id] and "Unpin" or "Pin"
    right = right - wide(head(), pin) - px(20)
    chip(ui, pin, right, y + px(14), false, "pin", row)
    local tx = ix + px(58)
    Sheet.putName(ui, row.name, tx, y + px(8), TEXT, right - tx - px(12))
    local about = row.genes and "Grows with your heritage. The Body page under Health shows what it gives you." or ui.view.about
    for i, line in ipairs(words(about or "", right - tx - px(12), 2)) do put(ui, line, tx, y + px(8) + Sheet.nameHigh() + (i - 1) * high(body()), DIM) end
    y = y + math.max(px(68), px(14) + Sheet.nameHigh() + 2 * high(body()))
    put(ui, "Level " .. row.level, ix, y, c, head())
    local progress = row.level >= row.max and "nothing left to learn" or XP.groupDigits(row.cur) .. " of " .. XP.groupDigits(row.need) .. " XP"
    putRight(ui, progress, x + w - px(18), y + high(head()) - high(body()) - px(2), DIM)
    Sheet.bar(ui, ix, y + high(head()) + px(4), iw, px(8), row.fill, c)
    y = y + high(head()) + px(22)
    local list = facts(ui, row)
    if #list == 0 then return y end
    local each, factH = (iw - px(10) * (#list - 1)) / #list, high(body()) * 2 + px(10)
    for i, f in ipairs(list) do
        local fx = ix + (i - 1) * (each + px(10))
        ui:drawRect(fx, y, each, factH, 0.05, 1, 1, 1)
        put(ui, f[1], fx + px(10), y + px(5), DIM)
        put(ui, fit(f[2], each - px(16)), fx + px(10), y + px(5) + high(body()), f[3])
    end
    return y + factH + px(14)
end

-- The most lines for each level that still fit, with twice as many for the level being learned
local function plan(row, levels, w, room)
    local small = high(body())
    for most = 4, 1, -1 do
        local sizes, lines, cut, total = {}, {}, {}, 0
        for i, level in ipairs(levels) do
            lines[i], cut[i] = {}, true
            if i > row.level then lines[i], cut[i] = flow(level, w, i == row.level + 1 and most * 2 or most) end
            sizes[i] = math.max(1, #lines[i]) * small + px(i == row.level + 1 and 26 or 12)
            total = total + sizes[i]
        end
        if total <= room or most == 1 then return sizes, lines, cut, math.max(0, math.floor((room - total) / #levels)) end
    end
end

local function drawLevel(ui, row, level, lines, x, y, w, h, c)
    local i, small = level.level, high(body())
    local done, now = i <= row.level, i == row.level + 1
    local pad, line = now and px(11) or px(4), x + px(15)
    if now then
        ui:drawRect(x + px(36), y, w - px(36), h, 0.10, 1, 1, 1)
        ui:drawRect(x + px(36), y, px(3), h, 1, c.r, c.g, c.b)
    end
    local r, middle = px(13), y + pad + small / 2
    art(ui, "disc", line - r - 2, middle - r - 2, r * 2 + 4, r * 2 + 4, 1, PANEL)
    art(ui, "disc", line - r, middle - r, r * 2, r * 2, 1, done and c or now and TEXT or AHEAD)
    put(ui, i, line - wide(body(), tostring(i)) / 2, middle - small / 2, (done or now) and INK or DIM)
    local tx, right, ty = x + px(52), x + w - px(12), y + pad
    local textW = right - px(160) - tx
    if done then
        if level.found then
            local found = fit(table.concat(level.found, ", ") .. "  ", textW)
            put(ui, found, tx, ty, AMBER)
            tx, textW = tx + wide(body(), found), textW - wide(body(), found)
        end
        put(ui, fit(level.count > 0 and table.concat(level.names, ", ") or "No new recipe", textW), tx, ty, OFF)
        putRight(ui, "reached", right, ty, OFF)
        return
    end
    if #lines == 0 then put(ui, "No new recipe", tx, ty, OFF) end
    putLines(ui, lines, tx, ty, textW, now and TEXT or DIM)
    putRight(ui, XP.groupDigits(level.xp) .. " XP" .. (now and " to go" or ""), right, ty, now and c or DIM)
    if #lines > 1 then putRight(ui, level.count == 1 and "1 recipe" or level.count .. " recipes", right, ty + small, OFF) end
    if UI.Skills.settings.goals[row.id] == i then
        local label = "your goal"
        local gw = wide(body(), label) + px(12)
        local gx = right - px(84) - gw
        ui:drawRect(gx, ty - px(1), gw, small + px(2), 0.95, Sheet.BUTTON.r, Sheet.BUTTON.g, Sheet.BUTTON.b)
        put(ui, label, gx + px(6), ty, AMBER)
    end
end

-- Everything a level brings, when its row had no room for it
local function drawPopup(ui, row, level, x, y, h, w)
    local lines = flow(level, w - px(32), POPUP_LINES)
    if #lines == 0 then return end
    local popH = high(head()) + #lines * high(body()) + px(30)
    local top = y + h + px(4)
    if top + popH > ui.height then top = math.max(0, y - popH - px(4)) end
    ui:drawRect(x, top, w, popH, 0.98, 0.06, 0.063, 0.07)
    ui:drawRectBorder(x, top, w, popH, 0.7, AMBER.r, AMBER.g, AMBER.b)
    put(ui, "Level " .. level.level, x + px(16), top + px(8), TEXT, head())
    putRight(ui, level.level > row.level and "click to make it your goal" or "reached", x + w - px(16), top + px(12), DIM)
    putLines(ui, lines, x + px(16), top + px(14) + high(head()), w - px(32), TEXT)
end

local function drawPicker(ui, row, right, y)
    local font, cell, gap, title = head(), px(38), px(6), "Which level is your goal?"
    local goal, count = UI.Skills.settings.goals[row.id], row.max - row.level
    local w = math.max(count * (cell + gap) - gap, wide(font, title)) + px(28)
    local h = high(font) + cell + high(body()) + px(38)
    local x = right - w
    ui:drawRect(x, y, w, h, 1, 0.06, 0.063, 0.07)
    ui:drawRectBorder(x, y, w, h, 0.7, AMBER.r, AMBER.g, AMBER.b)
    ui:hit("picker", x, y, w, h)
    put(ui, title, x + px(14), y + px(8), TEXT, font)
    local cy = y + high(font) + px(16)
    local note = goal and "Click level " .. goal .. " again to clear it" or "None yet"
    for i = 1, count do
        local level, cx = row.level + i, x + px(14) + (i - 1) * (cell + gap)
        local chosen, hot = goal == level, over(ui, cx, cy, cell, cell)
        local c, edge = chosen and AMBER or Sheet.BUTTON, hot and TEXT or AMBER
        ui:drawRect(cx, cy, cell, cell, 1, c.r, c.g, c.b)
        ui:drawRectBorder(cx, cy, cell, cell, hot and 1 or 0.7, edge.r, edge.g, edge.b)
        put(ui, level, cx + (cell - wide(font, tostring(level))) / 2, cy + (cell - high(font)) / 2, chosen and INK or edge, font)
        local ahead = hot and not chosen and ui.view.levels and ui.view.levels[level]
        if ahead then note = "Level " .. level .. ": " .. XP.groupDigits(ahead.xp) .. " XP to go" end
        ui:hit("level", cx, cy, cell, cell, { row = row, level = level })
    end
    put(ui, note, x + px(14), cy + cell + px(6), DIM)
end

local function drawRoad(ui, x, y, w, h)
    local row = ui.view.row
    box(ui, x, y, w, h)
    if not row then return end
    local c, top, bottom = XP.colour(row.categoryId), y, y + h - px(12)
    y = drawChosen(ui, row, x, y, w, c)
    local levels = ui.view.levels
    if not levels then return end
    local ix, iw = x + px(18), w - px(36)
    local picking = ui.picking == row.id and row.level < row.max
    put(ui, "What each level brings", ix, y, TEXT, head())
    putRight(ui, "point at a level to see it all", x + w - px(18), y + high(head()) - high(body()) - px(2), DIM)
    y = y + high(head()) + px(10)
    local sizes, lines, cut, spare = plan(row, levels, iw - px(224), bottom - y)
    spare = math.min(spare, px(14))
    ui:drawRect(ix + px(14), y + px(10), 2, bottom - y - px(20), 0.18, 1, 1, 1)
    local pointed, pointedY
    for i, level in ipairs(levels) do
        local rowH = sizes[i] - px(4)
        if i > row.level then ui:hit("level", ix, y, iw, rowH, { row = row, level = i }) end
        if not picking and over(ui, ix, y, iw, rowH) then pointed, pointedY = level, y end
        if pointed == level then ui:drawRect(ix + px(36), y, iw - px(36), rowH, 0.05, 1, 1, 1) end
        drawLevel(ui, row, level, lines[i], ix, y, iw, rowH, c)
        y = y + sizes[i] + spare
    end
    if pointed and cut[pointed.level] then drawPopup(ui, row, pointed, ix + px(36), pointedY, sizes[pointed.level] - px(4), iw - px(36)) end
    if picking then drawPicker(ui, row, x + w - px(18), top + px(14) + high(head()) + px(12)) end
end

function Board.draw(ui)
    if not ui.view then Board.read(ui) end
    drawTools(ui)
    local strip = high(head()) + px(18)
    Sheet.vitals(ui, ui.view.strip, strip)
    local stripH = high(body()) + high(head()) + px(8)
    for i, f in ipairs(ui.view.strip) do
        local step = ui.width / #ui.view.strip
        if f.row then ui:hit("skill", (i - 1) * step, strip, step - px(18), stripH, f.row) end
    end
    local top = strip + stripH + px(14)
    local w = math.floor(ui.width * TILES_SHARE)
    drawTiles(ui, top, w, ui.height - top, getTimestampMs())
    drawRoad(ui, w + px(18), top, ui.width - w - px(18), ui.height - top)
end

return Board
