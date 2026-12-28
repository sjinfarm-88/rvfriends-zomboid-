require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Figure"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Figure = UI.Figure
if UI.Protection then return end

local Protection = {}
UI.Protection = Protection

local PARTS = Figure.PARTS
local HEAD, NECK, GROIN, THIGH_L = 8, 9, 10, 11

Protection.THREATS = {
    { id = "bite", title = "Bites and blades", short = "Bites", bite = true, bullet = false, zombie = "bite", person = "Blade hit from a person" },
    { id = "scratch", title = "Scratches and blunt", short = "Scratches", bite = false, bullet = false, zombie = "scratch", person = "Blunt hit from a person" },
    { id = "bullet", title = "Bullets", short = "Bullets", bite = false, bullet = true, person = "Bullet from a person" },
}

function Protection.threat(id)
    for _, t in ipairs(Protection.THREATS) do
        if t.id == id then return t end
    end
    return Protection.THREATS[1]
end

local function blank()
    local odds = {}
    for i = 0, PARTS - 1 do odds[i] = 0 end
    return odds
end

local function spread(odds, from, to, share)
    local each = share / (to - from + 1)
    for i = from, to do odds[i] = odds[i] + each end
end

function Protection.zombieOdds(from, attackers)
    local odds = blank()
    if from == "crawler" then
        spread(odds, GROIN, PARTS - 1, 0.1)
        spread(odds, THIGH_L, PARTS - 1, 0.9)
        return odds
    end
    spread(odds, 0, GROIN, 0.1)
    spread(odds, 0, NECK, 0.9)
    local behind = from == "behind"
    if behind then
        local neck = math.min(1, (10 * math.max(1, attackers or 1) + 5) / 100)
        for i = 0, PARTS - 1 do odds[i] = odds[i] * (1 - neck) end
        odds[NECK] = odds[NECK] + neck
    end
    local keep = ((behind and 90) or (from == "side" and 80) or 70) + 1
    local moved = (odds[HEAD] + odds[NECK]) * (1 - keep / 100)
    odds[HEAD], odds[NECK] = odds[HEAD] * keep / 100, odds[NECK] * keep / 100
    spread(odds, 0, 7, moved)
    return odds
end

function Protection.personOdds()
    local odds = blank()
    spread(odds, 0, PARTS - 1, 1)
    return odds
end

function Protection.stopChance(def)
    if not def or def <= 0 then return 0 end
    return math.min(100, math.ceil(def)) / 100
end

function Protection.tearChance(def)
    return math.min(100, math.ceil(math.max(30, 100 - def / 1.5))) / 100
end

function Protection.weighted(odds, parts)
    local sum = 0
    for i = 0, PARTS - 1 do sum = sum + odds[i] * parts[i].stop end
    return sum
end

function Protection.percent(v)
    return math.floor(v * 100 + 0.5) .. "%"
end
local percent = Protection.percent

local function listNames(names)
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end
Protection.listNames = listNames

function Protection.wornClothing(player)
    local out = {}
    local worn = player:getWornItems()
    for k = worn:size() - 1, 0, -1 do
        local item = worn:get(k):getItem()
        if item and instanceof(item, "Clothing") then out[#out + 1] = item end
    end
    return out
end

function Protection.covering(item)
    local out, seen = {}, {}
    local covered = item:getCoveredParts()
    for c = 0, covered:size() - 1 do
        local part = covered:get(c)
        local i = part:index()
        if i < PARTS and not seen[i] then
            seen[i] = true
            out[#out + 1] = part
        end
    end
    return out
end

function Protection.tearTarget(items)
    local outer = items[1]
    if not outer then return nil end
    local chance = outer.hole and 1 or Protection.tearChance(outer.tearDef)
    for _, it in ipairs(items) do
        if not it.hole and not it.broken then return it, chance end
    end
    return nil, chance
end

local ZOMBIE_VIEWS = {
    { from = "front", text = "Zombie %s from the front" },
    { from = "behind", text = "Zombie %s from behind" },
    { from = "crawler", text = "Crawler %s" },
}

function Protection.read(player, threatId)
    local threat = Protection.threat(threatId)
    local parts = {}
    for i = 0, PARTS - 1 do
        local def = player:getBodyPartClothingDefense(i, threat.bite, threat.bullet)
        parts[i] = { index = i, def = def, stop = Protection.stopChance(def), items = {} }
    end
    local tearBite = threat.zombie ~= "scratch"
    local holes = {}
    for _, item in ipairs(Protection.wornClothing(player)) do
        local visual = item:getVisual()
        local holed = {}
        for _, part in ipairs(Protection.covering(item)) do
            local i = part:index()
            local hole = visual ~= nil and visual:getHole(part) > 0
            table.insert(parts[i].items, {
                item = item, name = item:getDisplayName(), hidden = item:isHidden(), hole = hole, broken = item:isBroken(),
                value = item:getDefForPart(part, threat.bite, threat.bullet), tearDef = item:getDefForPart(part, tearBite, false),
                patched = item:getPatchType(part) ~= nil, canTear = item:getCanHaveHoles() == true,
            })
            if hole and not item:isHidden() then holed[#holed + 1] = i end
        end
        if #holed > 0 then holes[#holes + 1] = { name = item:getDisplayName(), parts = holed } end
    end
    local d = { threat = threat, parts = parts, holes = holes, stats = {}, share = {} }
    local front = Protection.zombieOdds("front", 1)
    if threat.zombie then
        local crawler = Protection.zombieOdds("crawler")
        for _, v in ipairs(ZOMBIE_VIEWS) do
            local odds = v.from == "front" and front or (v.from == "crawler" and crawler or Protection.zombieOdds(v.from, 1))
            d.stats[#d.stats + 1] = { text = string.format(v.text, threat.zombie), value = Protection.weighted(odds, parts) }
        end
        for i = 0, PARTS - 1 do
            if front[i] > 0 then
                d.share[i] = string.format("%.1f", front[i] * 100) .. "% of hits"
            else
                d.share[i] = "crawlers: " .. percent(crawler[i])
            end
        end
        d.front, d.crawler = front, crawler
        d.behind1, d.behind3 = Protection.zombieOdds("behind", 1), Protection.zombieOdds("behind", 3)
    end
    d.stats[#d.stats + 1] = { text = threat.person, value = Protection.weighted(Protection.personOdds(), parts) }
    return d
end

local function openParts(d, odds)
    local open, share = {}, 0
    for _, i in ipairs(Figure.TOP_DOWN) do
        if odds[i] > 0 and d.parts[i].stop == 0 then
            open[#open + 1] = i
            share = share + odds[i]
        end
    end
    return Figure.partNames(open, "both "), share
end

function Protection.warnings(d)
    local out = {}
    local t = d.threat
    if t.zombie then
        local names, share = openParts(d, d.front)
        if #names > 0 then
            out[#out + 1] = { text = "Open to standing zombies: " .. listNames(names) .. " (" .. percent(share) .. " of their " .. t.zombie .. "s land there)", c = C.warn }
        end
        names, share = openParts(d, d.crawler)
        if #names > 0 then
            out[#out + 1] = { text = "Open to crawlers: " .. listNames(names) .. " (" .. percent(share) .. " of their " .. t.zombie .. "s land there)", c = C.accent }
        end
        if d.parts[NECK].stop < 0.5 then
            out[#out + 1] = { text = "From behind the neck takes " .. percent(d.behind1[NECK]) .. " of hits, " .. percent(d.behind3[NECK])
                .. " with three zombies on you. Your neck stops " .. percent(d.parts[NECK].stop) .. ".", c = C.accent }
        end
    else
        local covered = false
        for i = 0, PARTS - 1 do covered = covered or d.parts[i].stop > 0 end
        if not covered then out[#out + 1] = { text = "Nothing you wear stops bullets.", c = C.warn } end
    end
    for _, h in ipairs(d.holes) do
        local tears = false
        for _, i in ipairs(h.parts) do
            local items = d.parts[i].items
            if items[1] and items[1].name == h.name and items[1].hole and Protection.tearTarget(items) then tears = true end
        end
        local text = "Hole in " .. h.name .. " at " .. listNames(Figure.partNames(h.parts, "both ")) .. ": it gives no protection or warmth there."
        if tears then text = text .. " Every hit stopped there tears the layer under it." end
        out[#out + 1] = { text = text, c = C.warn }
    end
    return out
end

local function modifiedItems(player, getter)
    local names = {}
    local worn = player:getWornItems()
    for k = 0, worn:size() - 1 do
        local item = worn:get(k):getItem()
        if item and getter(item) then names[#names + 1] = item:getDisplayName() end
    end
    return names
end

local function named(text, names)
    if #names == 0 then return text end
    return text .. " (" .. listNames(names) .. ")"
end

function Protection.burden(player)
    local swing = 1
    for _, item in ipairs(Protection.wornClothing(player)) do swing = swing + item:getCombatSpeedModifier() - 1 end
    return { swing = swing, sight = player:getWornItemsVisionMultiplier(), hearing = player:getWornItemsHearingMultiplier(), discomfort = player:getClothingDiscomfortModifier() }
end

function Protection.carriedClothing(player)
    local out, containers = {}, ISInventoryPaneContextMenu.getContainers(player)
    for c = 0, containers:size() - 1 do
        local container = containers:get(c)
        local items, mine = container:getItems(), container:isInCharacterInventory(player)
        for i = 0, items:size() - 1 do
            local item = items:get(i)
            if instanceof(item, "Clothing") and item:getBodyLocation() and not item:isBroken() and not player:isEquippedClothing(item) then
                out[#out + 1] = { item = item, mine = mine }
            end
        end
    end
    return out
end

-- What the game takes off when this is put on
function Protection.comesOff(player, item)
    local worn, location, off = player:getWornItems(), item:getBodyLocation(), {}
    local group = worn:getBodyLocationGroup()
    for k = 0, worn:size() - 1 do
        local w = worn:get(k)
        if w:getLocation() == location or group:isExclusive(location, w:getLocation()) then off[w:getItem()] = true end
    end
    return off
end

local function wearing(player, d, item)
    local threat, off, sum = d.threat, Protection.comesOff(player, item), {}
    for i = 0, PARTS - 1 do
        sum[i] = 0
        for _, it in ipairs(d.parts[i].items) do if not off[it.item] then sum[i] = sum[i] + it.value end end
    end
    for _, part in ipairs(Protection.covering(item)) do
        sum[part:index()] = sum[part:index()] + item:getDefForPart(part, threat.bite, threat.bullet)
    end
    return sum
end

local BETTER_BY, SEARCH_MS = 0.03, 2000

-- For each part the best thing you have for it, only when it makes you safer as a whole
function Protection.better(player, d)
    local odds, best = d.front or Protection.personOdds(), {}
    local now = Protection.weighted(odds, d.parts)
    for _, c in ipairs(Protection.carriedClothing(player)) do
        local sum, total = wearing(player, d, c.item), 0
        for i = 0, PARTS - 1 do
            sum[i] = Protection.stopChance(sum[i])
            total = total + odds[i] * sum[i]
        end
        if total > now then
            for i = 0, PARTS - 1 do
                if sum[i] >= d.parts[i].stop + BETTER_BY and (not best[i] or sum[i] > best[i].stop) then
                    best[i] = { item = c.item, name = c.item:getDisplayName(), stop = sum[i], mine = c.mine }
                end
            end
        end
    end
    return best
end

function Protection.costs(player)
    local out = {}
    local shoes = player:getWornItem(ItemBodyLocation.SHOES)
    if shoes == nil or shoes:getCondition() == 0 then
        out[#out + 1] = { text = "No shoes: walking and running 15% slower", c = C.warn }
    end
    local sight = player:getWornItemsVisionMultiplier()
    if sight < 0.995 then
        local text = named("Sight " .. percent(sight), modifiedItems(player, function(item)
            local m = item:getVisionModifier()
            return m > 0 and m < 1
        end))
        if SandboxVars and SandboxVars.FirearmHeadGearEffect == true then text = text .. ", and guns hit less often" end
        out[#out + 1] = { text = text, c = C.accent }
    end
    local hearing = player:getWornItemsHearingMultiplier()
    if hearing < 0.995 then
        out[#out + 1] = { text = named("Hearing " .. percent(hearing), modifiedItems(player, function(item)
            local m = item:getHearingModifier()
            return m > 0 and m < 1
        end)), c = C.accent }
    end
    local swing, slow = 1, {}
    for _, item in ipairs(Protection.wornClothing(player)) do
        local m = item:getCombatSpeedModifier()
        swing = swing + (m - 1)
        if m < 1 then slow[#slow + 1] = item:getDisplayName() end
    end
    if swing < 0.995 then
        out[#out + 1] = { text = named("Clothes slow your swing: x" .. string.format("%.2f", swing), slow), c = C.accent }
    end
    local discomfort = player:getClothingDiscomfortModifier()
    if discomfort > 0.005 then
        out[#out + 1] = { text = named("Discomfort +" .. math.floor(discomfort * 100 + 0.5) .. " of 100",
            modifiedItems(player, function(item) return item:getDiscomfortModifier() > 0 end)), c = C.dim }
    end
    if #out == 0 then out[#out + 1] = { text = "Nothing: no sight, hearing, swing or comfort cost, and you have shoes on", c = C.good } end
    return out
end

function Protection.colour(stop)
    if stop <= 0 then return C.warn, 0.8 end
    if stop < 0.5 then return Figure.mix(C.warn, C.accent, stop / 0.5), 0.85 end
    return Figure.mix(C.accent, C.good, (stop - 0.5) / 0.5), 0.85
end

function Protection.details(d, index)
    local p = d.parts[index]
    local t = d.threat
    local lines = {}
    local share = d.share[index]
    lines[#lines + 1] = { text = Figure.partName(index) .. ": stops " .. percent(p.stop) .. " of " .. t.title:lower(),
        right = share, c = C.text }
    local shown = 0
    for _, it in ipairs(p.items) do
        if not it.hidden or it.value > 0 then
            local marks = {}
            if it.hole then marks[#marks + 1] = "hole" end
            if it.patched then marks[#marks + 1] = "patched" end
            if it.broken then marks[#marks + 1] = "broken" end
            if not it.canTear then marks[#marks + 1] = "can't tear" end
            local mark = #marks > 0 and ("  (" .. table.concat(marks, ", ") .. ")") or ""
            lines[#lines + 1] = { text = it.name .. mark, right = tostring(math.floor(it.value + 0.5)), c = it.hole and C.warn or C.dim }
            shown = shown + 1
        end
    end
    if shown == 0 then
        lines[#lines + 1] = { text = "Nothing covers it", c = C.warn }
    elseif t.zombie then
        local target, chance = Protection.tearTarget(p.items)
        if not target then
            lines[#lines + 1] = { text = "No whole layer left here to tear", c = C.faint }
        elseif not target.canTear then
            lines[#lines + 1] = { text = target.name .. " can't tear; a stopped " .. t.zombie .. " may wear it down instead", c = C.faint }
        else
            lines[#lines + 1] = { text = "A stopped " .. t.zombie .. " tears " .. target.name .. " " .. percent(chance) .. " of the time", c = C.faint }
        end
    end
    return lines
end

function Protection.page()
    return {
        id = "protection",
        title = "Protection",
        hint = "Click a part or a row to see what covers it",
        empty = "Point at a part to see what covers it",
        buttons = function(state)
            local out = {}
            for _, t in ipairs(Protection.THREATS) do out[#out + 1] = { label = t.title, data = t.id, on = (state.threat or "bite") == t.id } end
            return out
        end,
        press = function(state, data) state.threat = data end,
        read = function(player, state)
            local d = Protection.read(player, state.threat)
            d.warnings = Protection.warnings(d)
            d.costs = Protection.costs(player)
            d.burden = Protection.burden(player)
            local now = getTimestampMs()
            if state.searched ~= d.threat.id or now >= (state.searchAt or 0) then
                state.better = UI.guard("better clothes", Protection.better, player, d) or {}
                state.searched, state.searchAt = d.threat.id, now + SEARCH_MS
            end
            d.better = state.better
            return d
        end,
        colour = function(d, index)
            return Protection.colour(d.parts[index].stop)
        end,
        label = function(d, index)
            return Figure.partName(index) .. "  " .. percent(d.parts[index].stop)
        end,
        lines = function(d)
            local out = { { kind = "head", text = "Share of hits your clothes stop" } }
            for _, s in ipairs(d.stats) do out[#out + 1] = { kind = "stat", text = s.text, value = s.value } end
            for _, w in ipairs(d.warnings) do out[#out + 1] = { kind = "note", text = w.text, c = w.c } end
            out[#out + 1] = { kind = "head", text = "Each part" }
            for _, i in ipairs(Figure.TOP_DOWN) do
                local p = d.parts[i]
                local c = Protection.colour(p.stop)
                out[#out + 1] = { kind = "bar", part = i, text = Figure.partName(i), value = p.stop, right = percent(p.stop), sub = d.share[i], c = c }
            end
            out[#out + 1] = { kind = "head", text = "What your gear costs" }
            for _, cost in ipairs(d.costs) do out[#out + 1] = { kind = "note", text = cost.text, c = cost.c } end
            return out
        end,
        details = Protection.details,
        strip = function(d) return UI.ProtectionBoard.strip(d) end,
        board = function(ui, d) UI.ProtectionBoard.draw(ui, d) end,
        act = function(ui, data) UI.ProtectionBoard.act(ui, data) end,
    }
end

return Protection
