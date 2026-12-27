require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Figure"
require "RVFUI/Protection"
require "RVFUI/Thermal"
require "RVFUI/RealisticTemperature"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Figure = UI.Figure
local Protection = UI.Protection
local Thermal = UI.Thermal
local RT = UI.RealisticTemperature
if UI.Warmth then return end

local Warmth = {}
UI.Warmth = Warmth

local ASK_MS = 2000
local STALE_MS = 6000
local COMFORT = 33
Warmth.COLD_LINE = 0.1
Warmth.MAIN_SHARE = 0.75
Warmth.RISK_WEIGHT = { [6] = 16, [8] = 4, [9] = 8 }
Warmth.BANDS = {
    { from = 20, to = 25, text = "Cold 4", c = { r = 0.20, g = 0.30, b = 0.85 } },
    { from = 25, to = 30, text = "Cold 3", c = { r = 0.28, g = 0.45, b = 0.90 } },
    { from = 30, to = 35, text = "Cold 2", c = { r = 0.35, g = 0.60, b = 0.90 } },
    { from = 35, to = 36.5, text = "Cold 1", c = { r = 0.50, g = 0.72, b = 0.88 } },
    { from = 36.5, to = 37.5, text = "Normal", c = C.good },
    { from = 37.5, to = 39, text = "Hot 1", c = { r = 0.95, g = 0.70, b = 0.25 } },
    { from = 39, to = 40, text = "Hot 2", c = C.accent },
    { from = 40, to = 41, text = "Hot 3", c = { r = 0.92, g = 0.45, b = 0.22 } },
    { from = 41, to = 42, text = "Hot 4", c = C.warn },
}
Warmth.BAND_MIN, Warmth.BAND_MAX = 24, 42
Warmth.MOVE = { [2] = 0.66, [3] = 0.33, [4] = 0 }
Warmth.SWING = { [2] = 0.66, [3] = 0.33, [4] = 0.1 }
Warmth.COLD_LINES = { 36.5, 35, 30, 25 }
Warmth.HISTORY_HOURS = 1
Warmth.MIN_SPAN_HOURS = 0.25
Warmth.STEADY_PER_HOUR = 0.05
Warmth.METER_STEADY_PER_HOUR = 0.5
Warmth.THIN_GAP = 0.1
Warmth.history = {}

Warmth.remote, Warmth.remoteAt, Warmth.nextAsk = nil, 0, 0

Warmth.temp = Theme.temperature

function Warmth.skinFactor(skin)
    if skin >= COMFORT then return 0 end
    local f = 1 - (skin - 20) / 13
    return f * f
end

function Warmth.wetFactor(node)
    local f = 1
    if node.bodyWet > 0 then f = f * (1 + node.bodyWet) end
    if node.clothWet > 0.5 then f = f * (1 + (node.clothWet - 0.5) * 2) end
    return f
end

function Warmth.chill(index, node)
    if not node then return 0 end
    return 0.25 * Warmth.skinFactor(node.skin) * node.surface * Warmth.wetFactor(node) * (Warmth.RISK_WEIGHT[index] or 1)
end

function Warmth.risks(d)
    local list, total, share = {}, 0, {}
    for i = 0, Figure.PARTS - 1 do
        local chill = Warmth.chill(i, d.nodes[i])
        if chill > 0 then
            list[#list + 1] = { index = i, chill = chill }
            total = total + chill
        end
    end
    table.sort(list, function(a, b)
        if a.chill ~= b.chill then return a.chill > b.chill end
        return a.index < b.index
    end)
    for _, r in ipairs(list) do
        r.share = r.chill / total
        share[r.index] = r.share
    end
    return list, share
end

function Warmth.rising(d)
    return d.thermal ~= nil and not d.hasCold and d.thermal.coldDelta > Warmth.COLD_LINE
end

function Warmth.shareText(share)
    local p = math.floor((share or 0) * 100 + 0.5)
    if p < 1 then return nil end
    return p .. "% of cold risk"
end

function Warmth.band(core)
    for _, b in ipairs(Warmth.BANDS) do
        if core < b.to then return b end
    end
    return Warmth.BANDS[#Warmth.BANDS]
end

function Warmth.bandText(d)
    if d.cold > 0 then return "Cold " .. d.cold, C.water end
    if d.hot > 0 then return "Hot " .. d.hot, C.warn end
    return "Normal", C.good
end

function Warmth.trend(t)
    if not t then return nil end
    if not t.chevrons or t.chevrons == 0 then return "steady" end
    local way = t.up and "rising" or "falling"
    if t.chevrons >= 3 then return way .. " fast" end
    if t.chevrons == 1 then return way .. " slowly" end
    return way
end

function Warmth.rateText(perHour)
    local v = math.abs(perHour) * (getCore():getOptionTemperatureDisplayCelsius() and 1 or 1.8)
    return string.format("%.1f", v) .. " " .. Temperature.getTemperaturePostfix() .. " an hour"
end

function Warmth.measuredTrend(perHour)
    if not perHour then return nil end
    if math.abs(perHour) < Warmth.STEADY_PER_HOUR then return "steady" end
    return (perHour > 0 and "rising " or "falling ") .. Warmth.rateText(perHour)
end

function Warmth.remember(player, core, catch)
    local key = player:getPlayerNum()
    local list = Warmth.history[key]
    local hours = getGameTime():getWorldAgeHours()
    if not list or list.owner ~= player or (list[#list] and hours < list[#list].hours) then
        list = { owner = player }
        Warmth.history[key] = list
    end
    local last = list[#list]
    if not last or hours - last.hours >= 1 / 60 then list[#list + 1] = { hours = hours, core = core, catch = catch } end
    while #list > 1 and hours - list[1].hours > Warmth.HISTORY_HOURS do table.remove(list, 1) end
    return list
end

function Warmth.rate(list, field)
    local first, last = list[1], list[#list]
    if not first or last.hours - first.hours < Warmth.MIN_SPAN_HOURS then return nil end
    return (last[field] - first[field]) / (last.hours - first.hours)
end

function Warmth.onMinute()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and not player:isDead() then
            Warmth.remember(player, player:getStats():get(CharacterStat.TEMPERATURE), player:getBodyDamage():getCatchACold())
        end
    end
end

function Warmth.duration(hours)
    local minutes = math.floor(hours * 60 + 0.5)
    if minutes < 60 then return math.max(1, minutes) .. " minutes" end
    if hours < 10 then return string.format("%.1f", hours) .. " hours" end
    return math.floor(hours + 0.5) .. " hours"
end

function Warmth.aheadText(d)
    local perHour = d.coreRate
    if not perHour or perHour > -Warmth.STEADY_PER_HOUR then return nil end
    for level, line in ipairs(Warmth.COLD_LINES) do
        if d.core >= line then
            local hours = (d.core - line) / -perHour
            if hours > 24 then return nil end
            return "At this rate: Cold " .. level .. " in about " .. Warmth.duration(hours) .. " of game time"
        end
    end
    return nil
end

function Warmth.model()
    if not RT.active() then return "game" end
    return RT.api() and "realistic" or "unreadable"
end

function Warmth.ask(player, now)
    if now < Warmth.nextAsk then return end
    Warmth.nextAsk = now + ASK_MS
    sendClientCommand(player, Thermal.MODULE, Thermal.COMMAND, {})
end

function Warmth.onServerCommand(module, command, args)
    if module ~= Thermal.MODULE or command ~= Thermal.COMMAND or type(args) ~= "table" then return end
    Warmth.remote, Warmth.remoteAt = args, getTimestampMs()
end

function Warmth.thermal(player, now)
    if not isClient() then
        local thermos = player:getBodyDamage():getThermoregulator()
        if thermos then return Thermal.sample(thermos), "here" end
        return nil, "none"
    end
    Warmth.ask(player, now)
    if Warmth.remote and now - Warmth.remoteAt < STALE_MS then return Warmth.remote, "server" end
    if Warmth.firstAsk == nil then Warmth.firstAsk = now end
    return nil, (now - Warmth.firstAsk > STALE_MS) and "silent" or "waiting"
end

function Warmth.coverage(player)
    local covered = {}
    for i = 0, Figure.PARTS - 1 do covered[i] = {} end
    for _, item in ipairs(Protection.wornClothing(player)) do
        if not item:isHidden() then
            local visual = item:getVisual()
            for _, part in ipairs(Protection.covering(item)) do
                table.insert(covered[part:index()], {
                    item = item, name = item:getDisplayName(), warmth = item:getInsulation(), wind = item:getWindresistance(),
                    wet = item:getWetness() / 100, hole = visual ~= nil and visual:getHole(part) > 0,
                })
            end
        end
    end
    return covered
end

-- As the game adds it up (Thermoregulator, 42.23): each layer without a hole there, less when wet or worn out, a little for every layer,
-- and then as a share of what it reckons with for that part
local LAYER = 0.05
local SHARE = { [0] = 1, 1, 0.25, 0.25, 0.25, 0.25, 0.25, 0.25, 1, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5 }

local function addLayer(sums, item, sign)
    local visual = item:getVisual()
    if not visual or item:getInsulation() <= 0 and item:getWindresistance() <= 0 then return end
    local whole = Temperature.getTrueInsulationValue(item:getInsulation()) * (1 - 0.75 * math.min(1, item:getWetness() / 100))
        * (0.5 + 0.5 * math.max(0, math.min(1, item:getCurrentCondition() / 100)))
    for _, part in ipairs(Protection.covering(item)) do
        local i = part:index()
        sums[i] = sums[i] + sign * (LAYER + (visual:getHole(part) > 0 and 0 or whole))
    end
end

local function shares(sums)
    local out = {}
    for i = 0, Figure.PARTS - 1 do out[i] = math.max(0, math.min(1, sums[i] * SHARE[i])) end
    return out
end

function Warmth.sums(player)
    local sums = {}
    for i = 0, Figure.PARTS - 1 do sums[i] = 0 end
    for _, item in ipairs(Protection.wornClothing(player)) do addLayer(sums, item, 1) end
    return sums
end

local WARMER_BY, SEARCH_MS = 0.03, 2000

-- For each part the warmest thing you have for it, only when it leaves you warmer as a whole
function Warmth.warmer(player)
    local sums, best = Warmth.sums(player), {}
    local now = shares(sums)
    for _, c in ipairs(Protection.carriedClothing(player)) do
        local after, gain = {}, 0
        for i = 0, Figure.PARTS - 1 do after[i] = sums[i] end
        for item in pairs(Protection.comesOff(player, c.item)) do if instanceof(item, "Clothing") then addLayer(after, item, -1) end end
        addLayer(after, c.item, 1)
        after = shares(after)
        for i = 0, Figure.PARTS - 1 do gain = gain + after[i] - now[i] end
        if gain > 0 then
            for i = 0, Figure.PARTS - 1 do
                if after[i] >= now[i] + WARMER_BY and (not best[i] or after[i] > best[i].warmth) then
                    best[i] = { item = c.item, name = c.item:getDisplayName(), warmth = after[i], mine = c.mine }
                end
            end
        end
    end
    return best
end

function Warmth.search(player)
    return { worn = shares(Warmth.sums(player)), better = Warmth.warmer(player), pieces = Warmth.pieces(player) }
end

-- What you wear with how much warmth each piece adds, the warmest first
function Warmth.pieces(player)
    local sums, out = Warmth.sums(player), {}
    local now = shares(sums)
    for order, item in ipairs(Protection.wornClothing(player)) do
        local without, total = {}, 0
        for i = 0, Figure.PARTS - 1 do without[i] = sums[i] end
        addLayer(without, item, -1)
        without = shares(without)
        for i = 0, Figure.PARTS - 1 do total = total + now[i] - without[i] end
        if total > 0.01 and not item:isHidden() then
            local parts = {}
            for _, part in ipairs(Protection.covering(item)) do parts[#parts + 1] = part:index() end
            out[#out + 1] = { item = item, name = item:getDisplayName(), warmth = total / Figure.PARTS, parts = parts, order = order }
        end
    end
    table.sort(out, function(a, b)
        if a.warmth ~= b.warmth then return a.warmth > b.warmth end
        return a.order < b.order
    end)
    return out
end

function Warmth.read(player, now)
    local bd = player:getBodyDamage()
    local moodles = player:getMoodles()
    local square = player:getCurrentSquare()
    local d = {
        core = player:getStats():get(CharacterStat.TEMPERATURE),
        cold = moodles:getMoodleLevel(MoodleType.HYPOTHERMIA),
        hot = moodles:getMoodleLevel(MoodleType.HYPERTHERMIA),
        vehicle = player:getVehicle() ~= nil,
        indoors = square ~= nil and square:isInARoom(),
        catch = bd:getCatchACold(),
        hasCold = bd:isHasACold(),
        coldStrength = bd:getColdStrength(),
        damage = bd:getColdDamageStage(),
        covered = Warmth.coverage(player),
        model = Warmth.model(),
        remoteGame = isClient(),
    }
    if d.model == "realistic" then
        d.rt = RT.read(player)
        if not d.rt then d.model = "unreadable" end
    end
    if d.model == "game" then
        local climate = getClimateManager()
        d.feels = climate:getAirTemperatureForCharacter(player, true)
        d.air = climate:getAirTemperatureForCharacter(player, false)
        d.wind = climate:getWindspeedKph()
    end
    d.thermal, d.source = Warmth.thermal(player, now)
    d.nodes = {}
    if d.thermal and d.thermal.nodes then
        for i = 0, Figure.PARTS - 1 do d.nodes[i] = d.thermal.nodes[i + 1] end
    end
    if d.model == "game" then
        d.risks, d.riskShare = Warmth.risks(d)
    else
        d.risks, d.riskShare = {}, {}
    end
    local history = Warmth.remember(player, d.core, d.catch)
    d.coreRate, d.catchRate = Warmth.rate(history, "core"), Warmth.rate(history, "catch")
    return d
end

function Warmth.thinSpots(d, count)
    local out = {}
    for i = 0, Figure.PARTS - 1 do
        local n = d.nodes[i]
        if n then out[#out + 1] = { index = i, node = n } end
    end
    table.sort(out, function(a, b)
        if a.node.warmth ~= b.node.warmth then return a.node.warmth < b.node.warmth end
        return a.index < b.index
    end)
    while #out > count do table.remove(out) end
    return out
end

function Warmth.averages(d)
    local warmth, wet, n = 0, 0, 0
    for i = 0, Figure.PARTS - 1 do
        local node = d.nodes[i]
        if node then
            warmth, wet, n = warmth + node.warmth, wet + node.bodyWet, n + 1
        end
    end
    if n == 0 then return nil end
    return warmth / n, wet / n
end

function Warmth.coldSpots(d)
    local out = {}
    for i = 0, Figure.PARTS - 1 do
        local n = d.nodes[i]
        if n and n.skin < COMFORT then out[#out + 1] = { index = i, node = n } end
    end
    table.sort(out, function(a, b)
        if a.node.skin ~= b.node.skin then return a.node.skin < b.node.skin end
        return a.index < b.index
    end)
    return out
end

local function partList(indices)
    return Protection.listNames(Figure.partNames(indices))
end

function Warmth.costs(d)
    local out = {}
    local t = d.thermal
    if d.damage > 0 then
        out[#out + 1] = { text = "The cold caps your health at " .. math.floor((1 - d.damage) * 100) .. "%", c = C.warn }
    end
    local level = d.hot >= 2 and d.hot or d.cold
    if level == 4 then
        out[#out + 1] = { text = (d.hot == 4 and "Too hot" or "Too cold") .. " to walk or run", c = C.warn }
    elseif Warmth.MOVE[level] then
        out[#out + 1] = { text = "Walking and running x" .. string.format("%.2f", Warmth.MOVE[level]), c = C.warn }
    end
    if Warmth.SWING[level] then
        out[#out + 1] = { text = "Swings x" .. string.format("%.2f", Warmth.SWING[level]) .. " (never below the game's slowest swing)", c = C.warn }
    end
    local rt = d.rt
    if rt and rt.damageStage and d.cold >= rt.damageStage - 1 then
        local amount = (rt.damagePerMinute and not d.remoteGame) and ("about " .. string.format("%.1f", rt.damagePerMinute) .. " health a game minute") or "health"
        if d.cold >= rt.damageStage then
            out[#out + 1] = { text = "Losing " .. amount .. " while your core is not rising", c = C.warn }
        else
            out[#out + 1] = { text = "At Cold " .. rt.damageStage .. " you lose " .. amount .. " while your core is not rising", c = C.accent }
        end
    end
    if t and d.model == "game" then
        if t.energy > 1.005 then
            out[#out + 1] = { text = "Calories burnt at rest and asleep x" .. string.format("%.2f", t.energy), c = C.accent }
        end
        if t.fluids > 1.005 then
            out[#out + 1] = { text = "Thirst x" .. string.format("%.2f", t.fluids), c = C.accent }
        end
        if t.fatigue > 1.005 then
            out[#out + 1] = { text = "Tiredness x" .. string.format("%.2f", t.fatigue), c = C.accent }
        end
    end
    if #out == 0 then
        local waiting = not t
        out[#out + 1] = waiting and { text = Warmth.waitingText(d.source), c = C.faint } or { text = "Nothing right now", c = C.good }
    end
    return out
end

local function warmestWorn(d)
    local best
    for i = 0, Figure.PARTS - 1 do
        for _, it in ipairs(d.covered[i]) do
            if not best or it.warmth > best.warmth then best = it end
        end
    end
    return best
end

local function mainRisks(d)
    local groups, byKey = {}, {}
    for _, r in ipairs(d.risks) do
        local other = Figure.PARTNER[r.index]
        local key = (other and d.riskShare[other]) and math.min(r.index, other) or r.index
        local g = byKey[key]
        if not g then
            g = { key = key, share = 0, parts = {} }
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.share = g.share + r.share
        g.parts[#g.parts + 1] = r.index
    end
    table.sort(groups, function(a, b)
        if a.share ~= b.share then return a.share > b.share end
        return a.key < b.key
    end)
    local main, share, open, taken = {}, 0, true, 0
    for _, g in ipairs(groups) do
        if share >= Warmth.MAIN_SHARE or taken == 3 then break end
        taken = taken + 1
        share = share + g.share
        for _, i in ipairs(g.parts) do
            main[#main + 1] = i
            open = open and #d.covered[i] == 0
        end
    end
    return main, share, open
end

local function riskTip(d)
    local main, share, open = mainRisks(d)
    local names = Figure.partNames(main)
    local one = #main == 1
    local fix = open and (one and "cover it" or "cover them") or "add a warmer layer there"
    return "Your " .. Protection.listNames(names) .. (one and " makes " or " make ") .. Protection.percent(share) .. " of your cold risk: " .. fix .. "."
end

local function wetTip(d)
    local wet, most = {}, 1
    for _, r in ipairs(d.risks) do
        local f = Warmth.wetFactor(d.nodes[r.index])
        if f > 1.05 then
            wet[#wet + 1] = r.index
            most = math.max(most, f)
        end
    end
    if #wet == 0 then return nil end
    local times = string.format("%.1f", most)
    if #wet == 1 then
        return "Dry off: being wet makes your " .. partList(wet) .. "'s cold risk x" .. times .. ", and wet clothes keep in less heat."
    end
    return "Dry off: being wet makes the cold risk of your " .. partList(wet) .. " up to x" .. times .. ", and wet clothes keep in less heat."
end

local function holeTip(d)
    for _, r in ipairs(d.risks) do
        for _, it in ipairs(d.covered[r.index]) do
            if it.hole then
                return "Patch the hole in " .. it.name .. " at your " .. Figure.partName(r.index):lower() .. ": it keeps no warmth in there."
            end
        end
    end
    return nil
end

local function realisticTips(d, add)
    local falling = d.coreRate ~= nil and d.coreRate <= -Warmth.STEADY_PER_HOUR
    if d.cold > 0 and falling then
        add("Your core is still dropping: get indoors, into a heated vehicle or next to a heater or fire.")
    end
    if d.cold == 0 and not falling then return end
    local avgWarmth, avgWet = Warmth.averages(d)
    local thin = Warmth.thinSpots(d, 1)[1]
    if thin and avgWarmth and avgWarmth - thin.node.warmth >= Warmth.THIN_GAP then
        local pull = d.rt and d.rt.bias and (" Realistic Temperature pulls your clothing's warmth " .. Protection.percent(d.rt.bias) .. " of the way toward your thinnest spot.") or ""
        add("Cover your " .. Figure.partName(thin.index):lower() .. " first: it is your thinnest spot." .. pull)
    end
    if avgWet and avgWet > 0.01 and d.rt and d.rt.wetCooling then
        add("Dry off: wet skin makes you lose heat x" .. string.format("%.1f", 1 + d.rt.wetCooling * math.min(1, avgWet)) .. " faster.")
    end
end

local function gameTips(d, add)
    local trend = Warmth.trend(d.thermal)
    if d.cold > 0 and trend and trend:find("falling", 1, true) then
        add("Your core is still dropping: get indoors, into a heated vehicle or next to a fire, or add layers.")
    end
    if Warmth.rising(d) then add(riskTip(d)) end
    add(wetTip(d))
    if not d.vehicle and not d.indoors and d.feels < d.air - 1 and (d.cold > 0 or #d.risks > 0) then
        add("The wind makes it feel colder than the air: wind-blocking outer layers help.")
    end
    add(holeTip(d))
end

function Warmth.tips(d)
    local out = {}
    local function add(text)
        if text then out[#out + 1] = { text = text, c = C.accent } end
    end
    if d.hot > 0 then
        local warm = warmestWorn(d)
        add("Too warm: take a layer off" .. (warm and (" (warmest: " .. warm.name .. ")") or "") .. ".")
    end
    if d.model == "game" then gameTips(d, add) else realisticTips(d, add) end
    if #out == 0 then out[#out + 1] = { text = "Nothing to change right now", c = C.good } end
    return out
end

function Warmth.coldText(d)
    if d.hasCold then return "You have a cold (strength " .. math.floor(d.coldStrength + 0.5) .. ")", C.warn end
    local text = "Catching a cold: " .. math.floor(d.catch + 0.5) .. " of 100"
    if d.model ~= "game" then
        local r = d.catchRate
        if not r then return text, C.dim end
        if r >= Warmth.METER_STEADY_PER_HOUR then return text .. ", rising", C.accent end
        return text .. (r <= -Warmth.METER_STEADY_PER_HOUR and ", falling" or ", steady"), C.dim
    end
    local rising = Warmth.rising(d)
    local way = d.thermal and (rising and ", rising" or ", falling") or ""
    return text .. way, rising and C.accent or C.dim
end

function Warmth.feelsText(d)
    if d.vehicle then return "Feels like " .. Warmth.temp(d.feels) .. " in the vehicle" end
    if d.indoors then return "Feels like " .. Warmth.temp(d.feels) .. " indoors" end
    local text = "Feels like " .. Warmth.temp(d.feels) .. " outside"
    if d.feels < d.air - 0.5 then
        text = text .. " (air " .. Warmth.temp(d.air) .. ", wind " .. math.floor(d.wind + 0.5) .. " km/h)"
    end
    return text
end

function Warmth.colour(d, index)
    local n = d.nodes[index]
    if not n then return C.faint, 0.5 end
    if d.model ~= "game" then return Figure.mix(C.water, C.good, n.warmth / 0.6), 0.85 end
    if n.skin < COMFORT then return Figure.mix(C.good, C.water, (COMFORT - n.skin) / 5), 0.9 end
    if n.skin > 36 then return Figure.mix(C.good, C.warn, (n.skin - 36) / 4), 0.9 end
    return C.good, 0.6
end

function Warmth.waitingText(source)
    if source == "silent" then return "The server sends no body readings: it needs RVF UI 1.11.0 or newer too" end
    if source == "none" then return "Your body temperature could not be read" end
    return "Body readings come from the server in multiplayer; waiting for its first answer"
end

function Warmth.details(d, index)
    local n = d.nodes[index]
    local lines = {}
    if not n then
        lines[#lines + 1] = { text = Figure.partName(index), c = C.text }
        lines[#lines + 1] = { text = Warmth.waitingText(d.source), c = C.faint }
        return lines
    end
    if d.model == "game" then
        local c = n.skin < COMFORT and C.water or C.text
        lines[#lines + 1] = { text = Figure.partName(index) .. ": skin " .. Warmth.temp(n.skin), right = n.skin < COMFORT and ("cold below " .. Warmth.temp(COMFORT)) or "", c = c }
    else
        lines[#lines + 1] = { text = Figure.partName(index), right = "warmth " .. Protection.percent(n.warmth), c = C.text }
    end
    lines[#lines + 1] = { text = "Clothing warmth " .. Protection.percent(n.warmth) .. ", wind block " .. Protection.percent(n.wind), c = C.dim }
    if n.bodyWet > 0.01 or n.clothWet > 0.01 then
        lines[#lines + 1] = { text = "Wet: skin " .. Protection.percent(n.bodyWet) .. ", clothes " .. Protection.percent(n.clothWet), c = C.water }
    end
    local share = d.riskShare[index]
    if share and share >= 0.005 then
        local wet = Warmth.wetFactor(n)
        lines[#lines + 1] = { text = "Cold risk: " .. Protection.percent(share) .. " of yours" .. (wet > 1.05 and (", x" .. string.format("%.1f", wet) .. " from being wet") or ""),
            c = Warmth.rising(d) and C.accent or C.dim }
    end
    local covered = d.covered[index]
    if #covered == 0 then
        lines[#lines + 1] = { text = "Nothing covers it", c = C.warn }
    end
    for _, it in ipairs(covered) do
        local right = "warmth " .. math.floor(it.warmth * 100 + 0.5) .. "  wind " .. math.floor(it.wind * 100 + 0.5)
        if it.wet > 0.01 then right = right .. "  wet " .. Protection.percent(it.wet) end
        lines[#lines + 1] = { text = it.name, right = it.hole and "hole: no warmth here" or right, c = it.hole and C.warn or C.dim }
    end
    return lines
end

local function coreLines(d, out, trend)
    out[#out + 1] = { kind = "head", text = "Core temperature" }
    local bandText, bandColour = Warmth.bandText(d)
    out[#out + 1] = { kind = "band", text = Warmth.temp(d.core) .. (trend and (", " .. trend) or ""), right = bandText, value = d.core,
        c = bandColour, bands = Warmth.BANDS, min = Warmth.BAND_MIN, max = Warmth.BAND_MAX }
    local ahead = Warmth.aheadText(d)
    if ahead then out[#out + 1] = { kind = "note", text = ahead, c = C.accent } end
end

local function closingLines(d, out)
    out[#out + 1] = { kind = "head", text = "What it costs now" }
    for _, cost in ipairs(Warmth.costs(d)) do out[#out + 1] = { kind = "note", text = cost.text, c = cost.c } end
    if d.thermal or d.model ~= "game" then
        out[#out + 1] = { kind = "head", text = "What helps" }
        for _, tip in ipairs(Warmth.tips(d)) do out[#out + 1] = { kind = "note", text = tip.text, c = tip.c } end
    end
end

local function realisticLines(d)
    local out = {}
    coreLines(d, out, Warmth.measuredTrend(d.coreRate))
    if d.rt then
        out[#out + 1] = { kind = "note", text = "Air at you " .. Warmth.temp(d.rt.air) .. " (Realistic Temperature counts rooms, heaters and vehicles)", c = C.text }
    end
    local coldText, coldColour = Warmth.coldText(d)
    out[#out + 1] = { kind = "note", text = coldText, c = coldColour }
    out[#out + 1] = { kind = "head", text = "Clothing" }
    if d.rt then
        local c = d.rt.cooling < 0.5 and C.good or (d.rt.cooling < 0.8 and C.accent or C.warn)
        out[#out + 1] = { kind = "note", text = "You lose heat at " .. Protection.percent(d.rt.cooling) .. " of the bare-skin rate", c = c }
    else
        out[#out + 1] = { kind = "note", text = "Realistic Temperature runs your body heat, but this page could not read it (its version may have changed)", c = C.faint }
    end
    if not d.thermal then
        out[#out + 1] = { kind = "note", text = Warmth.waitingText(d.source), c = C.faint }
    end
    for _, s in ipairs(Warmth.thinSpots(d, 6)) do
        out[#out + 1] = { kind = "bar", part = s.index, text = Figure.partName(s.index), value = s.node.warmth,
            right = "warmth " .. Protection.percent(s.node.warmth), c = C.water }
    end
    closingLines(d, out)
    return out
end

function Warmth.lines(d)
    if d.model ~= "game" then return realisticLines(d) end
    local out = {}
    coreLines(d, out, Warmth.trend(d.thermal))
    out[#out + 1] = { kind = "note", text = Warmth.feelsText(d), c = C.text }
    local coldText, coldColour = Warmth.coldText(d)
    out[#out + 1] = { kind = "note", text = coldText, c = coldColour }
    out[#out + 1] = { kind = "head", text = "Cold spots" }
    if not d.thermal then
        out[#out + 1] = { kind = "note", text = Warmth.waitingText(d.source), c = C.faint }
    else
        local spots = Warmth.coldSpots(d)
        if #spots == 0 then out[#out + 1] = { kind = "note", text = "None: all skin is at " .. Warmth.temp(COMFORT) .. " or warmer", c = C.good } end
        local rising = Warmth.rising(d)
        for _, s in ipairs(spots) do
            out[#out + 1] = { kind = "bar", part = s.index, text = Figure.partName(s.index), value = (COMFORT - s.node.skin) / 13,
                right = Warmth.temp(s.node.skin), sub = rising and Warmth.shareText(d.riskShare[s.index]) or nil, c = C.water }
        end
    end
    closingLines(d, out)
    return out
end

function Warmth.badge(player)
    local moodles = player:getMoodles()
    local level = math.max(moodles:getMoodleLevel(MoodleType.HYPOTHERMIA), moodles:getMoodleLevel(MoodleType.HYPERTHERMIA))
    if level >= 3 or player:getBodyDamage():getColdDamageStage() > 0 then return "bad" end
    return level == 2 and "soon" or nil
end

function Warmth.page()
    return {
        id = "warmth",
        title = "Warmth",
        badge = Warmth.badge,
        hint = "Point at a part for its warmth and what covers it",
        empty = "Point at a part for its warmth",
        read = function(player, state)
            local now = getTimestampMs()
            local d = Warmth.read(player, now)
            if UI.WarmthBoard and now >= (state.searchAt or 0) then
                state.warm = UI.guard("warmer clothes", Warmth.search, player) or { worn = {}, better = {}, pieces = {} }
                state.searchAt = now + SEARCH_MS
            end
            d.warm = state.warm
            return d
        end,
        colour = Warmth.colour,
        label = function(d, index)
            local n = d.nodes[index]
            if not n then return Figure.partName(index) end
            if d.model ~= "game" then return Figure.partName(index) .. "  warmth " .. Protection.percent(n.warmth) end
            return Figure.partName(index) .. "  " .. Warmth.temp(n.skin)
        end,
        lines = Warmth.lines,
        details = Warmth.details,
        strip = function(d) return UI.WarmthBoard.strip(d) end,
        board = function(ui, d) UI.WarmthBoard.draw(ui, d) end,
        act = function(ui, data) UI.WarmthBoard.act(ui, data) end,
    }
end

Events.OnServerCommand.Add(Warmth.onServerCommand)
Events.EveryOneMinute.Add(Warmth.onMinute)

return Warmth
