local G = dofile("tools/lua-tests/game.lua")
local CLIENT = "mods/Interface/RVFUI/42/media/lua/client/"
local SHARED = "mods/Interface/RVFUI/42/media/lua/shared/"
local SERVER = "mods/Interface/RVFUI/42/media/lua/server/"

local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFUI/") then return end
    loaded[name] = true
    local path = CLIENT .. name .. ".lua"
    local file = io.open(path)
    if file then file:close() else path = SHARED .. name .. ".lua" end
    dofile(path)
end

local Base = {}
Base.__index = Base
function Base:derive(name)
    local cls = setmetatable({}, self)
    cls.__index = cls
    cls.Type = name
    return cls
end
function Base.new(cls, x, y, w, h)
    local o = setmetatable({}, cls)
    o.x, o.y, o.width, o.height, o.visible = x or 0, y or 0, w or 0, h or 0, true
    return o
end
function Base:initialise() end
function Base:instantiate() self.javaObject = {} end
function Base:getIsVisible() return self.visible end
function Base:setVisible(v) self.visible = v end
function Base:getMouseX() return G.mouseX or -100 end
function Base:getMouseY() return G.mouseY or -100 end
function Base:getAbsoluteX() return 0 end
function Base:getAbsoluteY() return 0 end
for _, f in ipairs({ "drawRect", "drawRectBorder", "setStencilRect", "clearStencilRect" }) do Base[f] = function() end end
G.texts = {}
function Base:drawText(t) G.texts[#G.texts + 1] = t end
Base.drawTextRight = Base.drawText
G.tints = {}
function Base:drawTextureScaledUniform(tex, x, y, scale, a, r, g, b) G.tints[tex.path] = { a = a, r = r, g = g, b = b } end
ISPanel = Base:derive("ISPanel")
ISUIElement = Base
UIFont = { Small = "S", Medium = "M", Large = "L" }
Keyboard = { KEY_TAB = 15 }
function getTextManager() return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
G.celsius = true
function getCore()
    return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end,
        getOptionTemperatureDisplayCelsius = function() return G.celsius end }
end
G.hours = 100
function getGameTime() return { getWorldAgeHours = function() return G.hours end } end
G.mods = {}
function getActivatedMods() return { contains = function(_, id) return G.mods[id] == true end } end
G.now = 100000
function getTimestampMs() return G.now end
function instanceof(o, cls) return o.classes ~= nil and o.classes[cls] == true end

local TEX = {}
function getTexture(path)
    local at = TEX[path] or { x = 0, y = 0, w = 0, h = 0 }
    return { path = path, getOffsetX = function() return at.x end, getOffsetY = function() return at.y end,
        getWidth = function() return at.w end, getHeight = function() return at.h end }
end

local NAMES = { [0] = "Left Hand", "Right Hand", "Left Forearm", "Right Forearm", "Left Upper Arm", "Right Upper Arm", "Upper Torso",
    "Lower Torso", "Head", "Neck", "Groin", "Left Thigh", "Right Thigh", "Left Shin", "Right Shin", "Left Foot", "Right Foot" }
BodyPartType = { FromIndex = function(i) return { index = i } end, getDisplayName = function(t) return NAMES[t.index] end }
ItemBodyLocation = { SHOES = "shoes" }
MoodleType = { HYPOTHERMIA = "hypo", HYPERTHERMIA = "hyper" }
CharacterStat = { TEMPERATURE = "temp" }
Temperature = { getTemperatureString = function(c) return string.format("%.1f C", c) end, getTemperaturePostfix = function() return G.celsius and "C" or "F" end }
G.climate = { feels = -6, air = -1, wind = 24 }
function getClimateManager()
    return {
        getAirTemperatureForCharacter = function(_, _, wind) return wind and G.climate.feels or G.climate.air end,
        getWindspeedKph = function() return G.climate.wind end,
    }
end
G.sent = {}
function sendClientCommand(_, module, command, args) G.sent[#G.sent + 1] = { module = module, command = command, args = args } end
G.replies = {}
function sendServerCommand(player, module, command, args) G.replies[#G.replies + 1] = { player = player, module = module, command = command, args = args } end

require "RVFUI/PartPage"
local UI = RVFUI
local P, W, S, F, T = UI.Protection, UI.Warmth, UI.PartPage, UI.Figure, UI.Thermal

local function near(a, b, tol) return math.abs(a - b) <= (tol or 1e-9) end

-- the game's target pick, copied branch for branch from BodyDamage.AddRandomDamageFromZombie (42.23)
local seed = 42
local function roll(n)
    seed = seed * 16807
    seed = seed - math.floor(seed / 2147483647) * 2147483647
    return math.floor(seed / 2147483647 * n)
end
local function next1(n) return roll(n) end
local function next2(a, b) return a + roll(b - a) end
local function gameTarget(crawling, dot, attackers)
    local behind, side = dot == "behind", dot == "side"
    local part
    if not crawling then
        if next1(10) == 0 then part = next2(0, 11) else part = next2(0, 10) end
        local chanceToGetNeck = 10 * attackers
        if behind then chanceToGetNeck = chanceToGetNeck + 5 end
        if side then chanceToGetNeck = chanceToGetNeck + 2 end
        if behind and next1(100) < chanceToGetNeck then part = 9 end
        if part == 8 or part == 9 then
            local keep = 70
            if behind then keep = 90 end
            if side then keep = 80 end
            if next1(100) > keep then
                repeat part = next1(8) until part ~= 8 and part ~= 9 and part ~= 10
            end
        end
        return part
    end
    if next1(2) ~= 0 then return nil end
    if next1(10) == 0 then return next2(10, 17) end
    return next2(11, 17)
end

local RUNS = 200000
for _, case in ipairs({ { "front", false, 1 }, { "behind", false, 1 }, { "behind", false, 3 }, { "side", false, 1 }, { "crawler", true, 1 } }) do
    local from, crawling, attackers = case[1], case[2], case[3]
    local counts, attacks = {}, 0
    for i = 0, 16 do counts[i] = 0 end
    for _ = 1, RUNS do
        local part = gameTarget(crawling, from, attackers)
        if part then
            counts[part] = counts[part] + 1
            attacks = attacks + 1
        end
    end
    local odds = P.zombieOdds(from, attackers)
    local worst, sum = 0, 0
    for i = 0, 16 do
        worst = math.max(worst, math.abs(counts[i] / attacks - odds[i]))
        sum = sum + odds[i]
    end
    G.check(worst < 0.004, "zombie target odds " .. from .. " x" .. attackers .. " match the game's own pick over " .. RUNS .. " attacks (worst gap " .. string.format("%.4f", worst) .. ")")
    G.check(near(sum, 1, 1e-9), "zombie target odds " .. from .. " x" .. attackers .. " add up to 1")
end
local front, behind1, behind3, crawler = P.zombieOdds("front", 1), P.zombieOdds("behind", 1), P.zombieOdds("behind", 3), P.zombieOdds("crawler")
G.same(string.format("%.3f %.3f %.3f %.3f %.3f", front[0], front[8], front[9], front[10], front[11]), "0.106 0.070 0.070 0.009 0.000",
    "a standing zombie from the front: arms and torso 10.6% each, head and neck 7%, groin 0.9%, legs never")
G.same(string.format("%.3f %.3f", behind1[9], behind3[9]), "0.213 0.377", "from behind the neck takes 21% of hits, 38% with three zombies")
G.same(string.format("%.3f %.3f %.3f", crawler[10], crawler[11], crawler[0]), "0.014 0.164 0.000", "crawlers go for the legs and feet")
G.same(string.format("%.4f", P.personOdds()[5]), string.format("%.4f", 1 / 17), "a person's weapon hits any of the 17 parts alike")

local function gameStops(def)
    local n = 0
    for r = 0, 99 do if r < def then n = n + 1 end end
    return n / 100
end
for _, def in ipairs({ 0, 0.3, 37, 37.2, 99.5, 100, 150 }) do
    G.same(P.stopChance(math.min(100, def)), gameStops(math.min(100, def)), "stop chance for defence " .. def .. " is the game's Rand.Next(100) < defence")
end
for _, def in ipairs({ 0, 40, 75.5, 105 }) do
    G.same(P.tearChance(def), gameStops(math.max(30, 100 - def / 1.5)), "tear chance after a stopped hit for defence " .. def)
end

local function part(i) return { i = i, index = function(self) return self.i end } end

local function clothing(spec)
    local item = { classes = { Clothing = true }, spec = spec }
    function item:getDisplayName() return spec.name end
    function item:isHidden() return spec.hidden == true end
    function item:isBroken() return spec.broken == true end
    function item:getCanHaveHoles() return spec.canTear ~= false end
    function item:getCoveredParts()
        local list = {}
        for _, i in ipairs(spec.parts) do list[#list + 1] = part(i) end
        if spec.twice then list[#list + 1] = part(spec.parts[1]) end
        return G.list(list)
    end
    function item:getVisual() return { getHole = function(_, p) return (spec.holes and spec.holes[p.i]) and 1 or 0 end } end
    function item:getDefForPart(p, bite, bullet)
        if spec.holes and spec.holes[p.i] then return 0 end
        if bullet then return spec.bullet or 0 end
        return bite and (spec.bite or 0) or (spec.scratch or 0)
    end
    function item:getPatchType(p) return spec.patched and spec.patched[p.i] or nil end
    function item:getCombatSpeedModifier() return spec.swing or 1 end
    function item:getVisionModifier() return spec.vision or 1 end
    function item:getHearingModifier() return spec.hearing or 1 end
    function item:getDiscomfortModifier() return spec.discomfort or 0 end
    function item:getInsulation() return spec.warmth or 0 end
    function item:getWindresistance() return spec.wind or 0 end
    function item:getCondition() return spec.condition or 10 end
    function item:getWetness() return spec.wet or 0 end
    function item:getCurrentCondition() return spec.kept or 100 end
    return item
end

local TORSO_ARMS = { 2, 3, 4, 5, 6, 7 }
local shirt = clothing({ name = "T-shirt", parts = { 6, 7 }, bite = 0, scratch = 10, warmth = 0.2, wind = 0.1 })
local jacket = clothing({ name = "Leather Jacket", parts = TORSO_ARMS, bite = 30, scratch = 60, holes = { [2] = true }, warmth = 0.6, wind = 0.7, twice = true })
local helmet = clothing({ name = "Riot Helmet", parts = { 8 }, bite = 100, scratch = 100, bullet = 20, vision = 0.9, hearing = 0.8, swing = 0.97, canTear = false })
local mesh = clothing({ name = "Face Mesh", parts = {}, hidden = true })
local worn = { shirt, jacket, helmet, mesh }

local function wornList(items)
    local entries = {}
    for _, it in ipairs(items) do entries[#entries + 1] = { getItem = function() return it end } end
    return G.list(entries)
end

local function gameDefence(items, index, bite, bullet)
    local sum = 0
    for _, it in ipairs(items) do
        for _, i in ipairs(it.spec.parts) do
            if i == index then
                sum = sum + it:getDefForPart(part(i), bite, bullet)
                break
            end
        end
    end
    return math.min(100, sum)
end

local function makePlayer(items, o)
    o = o or {}
    local p = { items = items }
    function p:getWornItems() return wornList(self.items) end
    function p:getWornItem(loc) return loc == "shoes" and o.shoes or nil end
    function p:getBodyPartClothingDefense(i, bite, bullet) return gameDefence(self.items, i, bite, bullet) end
    function p:getWornItemsVisionMultiplier()
        local m = 1
        for _, it in ipairs(self.items) do m = m * it:getVisionModifier() end
        return m
    end
    function p:getWornItemsHearingMultiplier()
        local m = 1
        for _, it in ipairs(self.items) do m = m * it:getHearingModifier() end
        return m
    end
    function p:getClothingDiscomfortModifier()
        local m = 0
        for _, it in ipairs(self.items) do m = m + it:getDiscomfortModifier() end
        return m
    end
    function p:isFemale() return false end
    function p:isDead() return false end
    function p:getStats() return { get = function(_, stat) return stat == "temp" and (o.core or 36.4) or 0 end } end
    function p:getMoodles() return { getMoodleLevel = function(_, t) return (o.moodles or {})[t] or 0 end } end
    function p:getCurrentSquare() return { isInARoom = function() return o.indoors == true end } end
    function p:getVehicle() return nil end
    function p:getOnlineID() return o.id or 1 end
    function p:getPlayerNum() return o.num or 0 end
    function p:getBodyDamage()
        return {
            getThermoregulator = function() return o.thermos end,
            getCatchACold = function() return o.catch or 34 end,
            isHasACold = function() return o.hasCold == true end,
            getColdStrength = function() return 20 end,
            getColdDamageStage = function() return o.damage or 0 end,
        }
    end
    return p
end

local player = makePlayer(worn)
local d = P.read(player, "bite")
G.same(d.parts[6].def .. " " .. d.parts[2].def .. " " .. d.parts[8].def .. " " .. d.parts[0].def, "30 0 100 0",
    "each part's number is the game's own clothing defence for bites (the holed forearm counts 0)")
G.same(#d.parts[6].items .. " " .. d.parts[6].items[1].name .. " " .. d.parts[6].items[2].name, "2 Leather Jacket T-shirt",
    "a part lists every item over it, outermost first, and an item covering a part twice is listed once")
local wantFront = 0
for i = 0, 16 do wantFront = wantFront + front[i] * gameStops(gameDefence(worn, i, true, false)) end
G.check(near(d.stats[1].value, wantFront), "the front number weighs each part's stop chance by where standing zombies aim")
G.same(d.stats[1].text .. " | " .. d.stats[3].text .. " | " .. d.stats[4].text, "Zombie bite from the front | Crawler bite | Blade hit from a person",
    "bites view: zombie front, behind, crawler and a person's blade")
local warnings = P.warnings(d)
local warnText = {}
for _, w in ipairs(warnings) do warnText[#warnText + 1] = w.text end
warnText = table.concat(warnText, " || ")
G.check(warnText:find("Open to standing zombies: neck, left forearm, both hands and groin (40% of their bites land there)", 1, true) ~= nil,
    "parts that stop nothing, holed ones too, are named with the share of standing bites that land on them: " .. warnText)
G.check(warnText:find("Open to crawlers: groin, both thighs, both shins and both feet (100% of their bites land there)", 1, true) ~= nil,
    "and the same for crawlers, with left and right folded into both")
G.check(warnText:find("Every hit stopped there tears the layer under it", 1, true) == nil, "no tearing warning when nothing whole lies under the hole")
G.check(warnText:find("Hole in Leather Jacket at left forearm: it gives no protection or warmth there.", 1, true) ~= nil, "a hole is named with the item and part")
G.check(warnText:find("From behind the neck takes 21% of hits, 38% with three zombies on you. Your neck stops 0%.", 1, true) ~= nil,
    "a weak neck brings the from-behind numbers")

local sleeve = clothing({ name = "Arm Guard", parts = { 2 }, bite = 50, scratch = 50 })
local layered = makePlayer({ sleeve, shirt, jacket, helmet })
local d2 = P.read(layered, "bite")
local w2 = {}
for _, w in ipairs(P.warnings(d2)) do w2[#w2 + 1] = w.text end
G.check(table.concat(w2, " || "):find("Every hit stopped there tears the layer under it.", 1, true) ~= nil,
    "a hole in the outer layer warns that every stopped hit tears the layer under it")
local target, chance = P.tearTarget(d2.parts[2].items)
G.same(target.name .. " " .. chance, "Arm Guard 1", "the tear goes to the first whole layer, always, when the outer one has a hole there")
target, chance = P.tearTarget(d2.parts[6].items)
G.same(target.name .. " " .. chance, "Leather Jacket 0.8", "otherwise the outer layer tears max(30, 100 - defence / 1.5) percent of the time")

local details = P.details(d, 8)
G.same(details[1].text .. " | " .. details[2].text .. " | " .. details[3].text, "Head: stops 100% of bites and blades | Riot Helmet  (can't tear) | Riot Helmet can't tear; a stopped bite may wear it down instead",
    "a part's card names what covers it and what a stopped hit does to it")
local bullets = P.read(player, "bullet")
G.same(#bullets.stats .. " " .. bullets.stats[1].text .. " " .. bullets.parts[8].def, "1 Bullet from a person 20", "bullets view: one number, for a person's shot")

local costs = {}
for _, c in ipairs(P.costs(player)) do costs[#costs + 1] = c.text end
G.same(table.concat(costs, " | "), "No shoes: walking and running 15% slower | Sight 90% (Riot Helmet) | Hearing 80% (Riot Helmet) | Clothes slow your swing: x0.97 (Riot Helmet)",
    "gear costs: bare feet, sight, hearing and swing, each with the items behind it")
SandboxVars = { FirearmHeadGearEffect = true }
G.check(P.costs(player)[2].text:find("guns hit less often", 1, true) ~= nil, "with headgear aim on in the sandbox, sight also costs gun aim")
SandboxVars = nil
local shod = makePlayer({ shirt }, { shoes = { getCondition = function() return 5 end } })
G.same(P.costs(shod)[1].text, "Nothing: no sight, hearing, swing or comfort cost, and you have shoes on", "no costs says so")

G.same(W.skinFactor(33) .. " " .. W.skinFactor(40), "0 0", "skin at 33 or warmer costs nothing")
local SURFACE = { [0] = 0.01, 0.01, 0.035, 0.035, 0.045, 0.045, 0.18, 0.12, 0.08, 0.02, 0.06, 0.09, 0.09, 0.07, 0.07, 0.02, 0.02 }

local function fakeThermos(skins, wet, warm)
    wet = wet or {}
    local t = { nodes = {} }
    for i = 0, 16 do
        t.nodes[i] = { skin = skins[i] or 34, surface = SURFACE[i], bodyWet = (wet.body or {})[i] or 0, clothWet = (wet.cloth or {})[i] or 0,
            warmth = (warm or {})[i] or 0.4 }
    end
    function t:getNodeForType(bpt)
        local n = self.nodes[bpt.index]
        return {
            getSkinCelcius = function() return n.skin end, getInsulationUI = function() return n.warmth end, getWindresistUI = function() return 0.3 end,
            getBodyWetness = function() return n.bodyWet end, getClothingWetness = function() return n.clothWet end,
            getSkinSurface = function() return n.surface end,
        }
    end
    local function factor(skin)
        local s = 0
        if skin < 33 then
            s = (skin - 20) / 13
            s = 1 - s
            s = s * s
        end
        return s
    end
    function t:getTimedActionTimeModifier()
        local mod = 1
        for i = 0, 16 do
            local n = self.nodes[i]
            local penalty = 0.25 * factor(n.skin) * n.surface
            if i == 0 or i == 1 then mod = mod + 0.3 * penalty
            elseif i == 2 or i == 3 then mod = mod + 0.15 * penalty
            elseif i == 4 or i == 5 then mod = mod + 0.1 * penalty end
        end
        return mod
    end
    function t:getCatchAColdDelta()
        local delta = 0
        for i = 0, 16 do
            local n = self.nodes[i]
            local add = 0.25 * factor(n.skin) * n.surface
            if n.bodyWet > 0 then add = add * (1 + n.bodyWet * 1) end
            if n.clothWet > 0.5 then add = add * (1 + (n.clothWet - 0.5) * 2) end
            if i == 9 then add = add * 8 elseif i == 6 then add = add * 16 elseif i == 8 then add = add * 4 end
            delta = delta + add
        end
        return delta
    end
    function t:getEnergyMultiplier() return 1.08 end
    function t:getFluidsMultiplier() return 1 end
    function t:getFatigueMultiplier() return 1.3 end
    function t:thermalChevronCount() return 2 end
    function t:thermalChevronUp() return false end
    return t
end

local surfaceSum = 0
for i = 0, 16 do surfaceSum = surfaceSum + SURFACE[i] end
G.check(near(surfaceSum, 1, 1e-9), "the game's skin shares per part (BodyPartType) add up to the whole body")
local frozen = {}
for i = 0, 16 do frozen[i] = 20 end
G.check(fakeThermos(frozen):getTimedActionTimeModifier() - 1 < 0.0065,
    "even frozen arms and hands slow actions by under 0.65%, because each part counts by its share of skin, so the page leaves it out")

local cold = fakeThermos({ [0] = 27, [1] = 26, [2] = 31, [6] = 30, [9] = 31.5 }, { body = { [6] = 0.3 }, cloth = { [6] = 0.8 } })
local sample = T.sample(cold)
local risk = 0
for i = 0, 16 do risk = risk + W.chill(i, sample.nodes[i + 1]) end
G.check(near(risk, cold:getCatchAColdDelta()), "the per-part chill adds up to the game's catch-a-cold delta")
G.check(cold:getCatchAColdDelta() < W.COLD_LINE, "this body stays under the game's 0.1 line, so its cold meter falls")

local chilled = makePlayer({ shirt, jacket }, { thermos = cold, moodles = { hypo = 1 }, core = 36.2 })
G.client = false
local wd = W.read(chilled, G.now)
G.same(wd.source .. " " .. #G.sent, "here 0", "in single player the readings come straight from the body, nothing is sent")
local spots = W.coldSpots(wd)
G.same(spots[1].index .. " " .. spots[2].index .. " " .. spots[3].index .. " " .. spots[4].index .. " " .. spots[5].index, "1 0 6 2 9", "cold spots come coldest first")
local function linesText(data)
    local out = {}
    for _, line in ipairs(W.lines(data)) do out[#out + 1] = (line.text or "") .. (line.right and ("=" .. line.right) or "") .. (line.sub and ("[" .. line.sub .. "]") or "") end
    return table.concat(out, " | ")
end
local lineText = linesText(wd)
G.check(lineText:find("36.2 C, falling=Cold 1", 1, true) ~= nil, "core line: temperature, the game's own trend and the moodle band: " .. lineText)
G.check(lineText:find("Feels like -6.0 C outside (air -1.0 C, wind 24 km/h)", 1, true) ~= nil, "feels like names the air and the wind")
G.check(lineText:find("Catching a cold: 34 of 100, falling", 1, true) ~= nil, "under the 0.1 line the hidden catch-a-cold meter is shown falling")
G.check(lineText:find("Upper Torso=30.0 C |", 1, true) ~= nil, "while the meter falls a cold spot shows only its temperature")
G.check(lineText:find("Calories burnt at rest and asleep x1.08", 1, true) ~= nil and lineText:find("Tiredness x1.30", 1, true) ~= nil,
    "costs: the cold's calorie and tiredness multipliers")
G.check(lineText:find("Thirst x", 1, true) == nil and lineText:find("Walking", 1, true) == nil and lineText:find("Swings", 1, true) == nil,
    "a multiplier at 1 is left out, and cold 1 costs no speed")
G.check(lineText:find("Your core is still dropping: get indoors, into a heated vehicle or next to a fire, or add layers.", 1, true) ~= nil,
    "a cold, still dropping core brings the ways the game warms you")
G.check(lineText:find("Dry off: being wet makes your upper torso's cold risk x2.1, and wet clothes keep in less heat.", 1, true) ~= nil,
    "a wet cold part brings a dry-off tip with the game's wetness multiplier")
G.check(lineText:find("The wind makes it feel colder than the air: wind-blocking outer layers help.", 1, true) ~= nil, "wind chill outside brings a wind tip")
G.check(lineText:find("Patch the hole in Leather Jacket at your left forearm: it keeps no warmth in there.", 1, true) ~= nil, "a hole over a cold part brings a patch tip")
G.check(lineText:find("of your cold risk:", 1, true) == nil, "no cover tip while the meter falls")
local wdetails = W.details(wd, 6)
G.same(wdetails[1].text .. "=" .. wdetails[1].right .. " | " .. wdetails[3].text .. " | " .. wdetails[4].text .. " | " .. wdetails[5].text .. "=" .. wdetails[5].right,
    "Upper Torso: skin 30.0 C=cold below 33.0 C | Wet: skin 30%, clothes 80% | Cold risk: 98% of yours, x2.1 from being wet | Leather Jacket=warmth 60  wind 70",
    "a part's card: skin, wetness, its share of the cold risk and each layer's warmth")
local forearm = W.details(wd, 2)
G.same(forearm[#forearm].text .. "=" .. forearm[#forearm].right, "Leather Jacket=hole: no warmth here", "a holed layer is shown as giving no warmth there")

local colder = fakeThermos({ [0] = 27, [1] = 26, [2] = 31, [6] = 28, [9] = 31.5 }, { body = { [6] = 0.3 }, cloth = { [6] = 0.8 } })
G.check(colder:getCatchAColdDelta() > W.COLD_LINE, "a colder wet chest passes the 0.1 line")
local rd = W.read(makePlayer({ shirt, jacket }, { thermos = colder, moodles = { hypo = 1 }, core = 36.2 }), G.now)
local risingText = linesText(rd)
G.check(risingText:find("Catching a cold: 34 of 100, rising", 1, true) ~= nil, "over the line the meter is shown rising")
G.check(risingText:find("Upper Torso=28.0 C[99% of cold risk]", 1, true) ~= nil, "while it rises each cold spot shows its share of the risk: " .. risingText)
G.check(risingText:find("Right Hand=26.0 C |", 1, true) ~= nil, "a share under 1% is left out")
G.check(risingText:find("Your upper torso makes 99% of your cold risk: add a warmer layer there.", 1, true) ~= nil, "the tip names the part that fills the meter")
local bareChest = W.read(makePlayer({}, { thermos = colder, moodles = { hypo = 1 }, core = 36.2 }), G.now)
G.check(linesText(bareChest):find("Your upper torso makes 99% of your cold risk: cover it.", 1, true) ~= nil, "and says to cover it when nothing does")
local legs = fakeThermos({ [11] = 20, [12] = 20, [13] = 20, [14] = 20, [7] = 22 })
local ld = W.read(makePlayer({}, { thermos = legs, core = 36.6 }), G.now)
G.check(linesText(ld):find("Your thighs and shins make 79% of your cold risk: cover them.", 1, true) ~= nil,
    "left and right count together, and parts are named until they make three quarters of the risk: " .. linesText(ld))

local hot = makePlayer({ shirt, jacket }, { thermos = fakeThermos({}), moodles = { hyper = 2 }, core = 39.2, damage = 0 })
local hotText = linesText(W.read(hot, G.now))
G.check(hotText:find("Walking and running x0.66", 1, true) ~= nil, "heat at level 2 slows walking and running like the game does")
G.check(hotText:find("Swings x0.66 (never below the game's slowest swing)", 1, true) ~= nil, "and swings, down to the game's floor")
G.check(hotText:find("Too warm: take a layer off (warmest: Leather Jacket).", 1, true) ~= nil, "too warm names the warmest layer")
G.check(hotText:find("None: all skin is at 33.0 C or warmer", 1, true) ~= nil, "no cold spots says so")
G.check(hotText:find("Dry off", 1, true) == nil and hotText:find("The wind makes", 1, true) == nil, "no cold tips when nothing is cold")
local frozenText = linesText(W.read(makePlayer({}, { thermos = fakeThermos({}), moodles = { hypo = 4 }, core = 24 }), G.now))
G.check(frozenText:find("Too cold to walk or run", 1, true) ~= nil and frozenText:find("Swings x0.10", 1, true) ~= nil, "cold 4 stops walking, as the game's x0 does")

W.history = {}
local walker = makePlayer({ shirt, jacket }, { thermos = fakeThermos({}), core = 36.6, moodles = { hypo = 0 } })
G.same(W.rate(W.remember(walker, 36.6, 10), "core"), nil, "one reading gives no trend yet")
G.hours = 100.1
G.same(W.rate(W.remember(walker, 36.5, 10), "core"), nil, "nor six game minutes of readings")
G.hours = 100.5
local history = W.remember(walker, 36.2, 12)
G.same(string.format("%.2f %.1f", W.rate(history, "core"), W.rate(history, "catch")), "-0.80 4.0", "half a game hour of readings gives the core's rate per game hour")
G.same(W.measuredTrend(W.rate(history, "core")), "falling 0.8 C an hour", "the trend says how fast")
G.celsius = false
G.same(W.measuredTrend(-0.8), "falling 1.4 F an hour", "in Fahrenheit the rate is converted, not just relabelled")
G.celsius = true
G.same(W.measuredTrend(0.01), "steady", "a tiny change reads steady")
G.same(W.aheadText({ core = 36.2, coreRate = -0.8 }), "At this rate: Cold 2 in about 1.5 hours of game time", "a falling core says when the next cold level comes")
G.same(W.aheadText({ core = 36.8, coreRate = -0.9 }), "At this rate: Cold 1 in about 20 minutes of game time", "short waits are in minutes")
G.same(W.aheadText({ core = 36.2, coreRate = 0.3 }), nil, "a rising core gives no warning")
G.same(W.aheadText({ core = 36.2, coreRate = -0.01 }), nil, "nor a steady one")
G.hours = 100.51
G.same(#W.remember(walker, 36.2, 12), 3, "readings closer than a game minute are not stored twice")
G.hours = 101.4
G.same(#W.remember(walker, 36.0, 12), 2, "readings older than a game hour are dropped")
G.same(#W.remember(makePlayer({}), 37, 0), 1, "a new character starts a new history")
G.hours = 90
G.same(#W.remember(walker, 37, 0), 1, "and so does time going backwards (a new game)")
local sampled = makePlayer({}, { core = 36.9 })
function getNumActivePlayers() return 1 end
function getSpecificPlayer() return sampled end
W.history = {}
G.fire("EveryOneMinute")
G.same(W.history[0] and W.history[0][1].core, 36.9, "every game minute the page notes each player's core, so the trend is ready when the tab opens")
G.hours = 100

G.mods = { RC_RealisticColdMod = true }
RC_TempSim = nil
W.history = {}
local rtThermos = fakeThermos({ [0] = 25 }, { body = { [6] = 1, [7] = 1, [9] = 1, [8] = 1, [10] = 1 } }, { [0] = 0, [1] = 0.05, [6] = 0.7, [7] = 0.6 })
local rtPlayer = makePlayer({ shirt, jacket }, { thermos = rtThermos, moodles = { hypo = 1 }, core = 36.2 })
local unread = W.read(rtPlayer, G.now)
G.same(unread.model, "unreadable", "Realistic Temperature on but its functions missing is named, not hidden")
G.check(linesText(unread):find("could not read it", 1, true) ~= nil, "and the page says it could not read it")
RC_TempSim = {
    getTemperaturePanelData = function(p) return { airC = 4, coreC = 36.2, bodyHeatNormalized = 0.2 } end,
    clothingCoolingMultiplier = function(p, air) G.rtAir = air return 0.31, {} end,
    INSULATION_COLD_SPREAD_BIAS = 0.3, BODY_WETNESS_COLD_COOLING_MULT = 0.75,
    HYPOTHERMIA_DAMAGE_STAGE_THRESHOLD = 4, HYPOTHERMIA_DAMAGE_PER_TICK = 0.2, HYPOTHERMIA_DAMAGE_INTERVAL_MIN = 0.2,
}
G.client = true
G.sent = {}
W.remote, W.remoteAt, W.nextAsk, W.firstAsk = nil, 0, 0, nil
local rd2 = W.read(rtPlayer, G.now)
G.same(rd2.model .. " " .. rd2.rt.air .. " " .. rd2.rt.cooling .. " " .. G.rtAir .. " " .. #G.sent .. " " .. rd2.source, "realistic 4 0.31 4 1 waiting",
    "with Realistic Temperature the page reads its air at you and its clothing multiplier for that air, and asks the server for each part's clothing")
G.check(linesText(rd2):find("Clothing | You lose heat at 31% of the bare-skin rate | Body readings come from the server in multiplayer; waiting for its first answer", 1, true) ~= nil,
    "until the server answers, the parts list says it is waiting")
W.onServerCommand("RVFUI", "warmth", T.sample(rtThermos))
G.check(linesText(W.read(rtPlayer, G.now + 100)):find("Left Hand=warmth 0% | Right Hand=warmth 5%", 1, true) ~= nil,
    "then the parts come from the server, since a client's copy of them never updates in multiplayer")
W.remote, W.remoteAt, W.nextAsk, W.firstAsk = nil, 0, 0, nil
G.client = false
G.hours = 100.5
rtPlayer = makePlayer({ shirt, jacket }, { thermos = rtThermos, moodles = { hypo = 1 }, core = 35.8 })
W.history[0].owner = rtPlayer
local rd = W.read(rtPlayer, G.now)
local rtText = linesText(rd)
G.check(rtText:find("36.2 C", 1, true) == nil and rtText:find("35.8 C, falling 0.8 C an hour=Cold 1", 1, true) ~= nil,
    "the core line uses the measured trend, since this mod stops the game's own: " .. rtText)
G.check(rtText:find("At this rate: Cold 2 in about 1.0 hours of game time", 1, true) ~= nil, "and says when Cold 2 comes")
G.check(rtText:find("Air at you 4.0 C (Realistic Temperature counts rooms, heaters and vehicles)", 1, true) ~= nil, "the air line is the mod's own")
G.check(rtText:find("Catching a cold: 34 of 100, steady", 1, true) ~= nil, "the cold meter's direction is measured too")
G.check(rtText:find("You lose heat at 31% of the bare-skin rate", 1, true) ~= nil, "the clothing line is the mod's multiplier")
G.check(rtText:find("Cold spots", 1, true) == nil and rtText:find("25.0 C", 1, true) == nil, "no skin readings: this mod freezes them")
G.check(rtText:find("Clothing | You lose heat at 31% of the bare-skin rate | Left Hand=warmth 0% | Right Hand=warmth 5%", 1, true) ~= nil,
    "the thinnest parts are listed first")
G.check(rtText:find("Your core is still dropping: get indoors, into a heated vehicle or next to a heater or fire.", 1, true) ~= nil, "a dropping core brings the ways to warm up")
G.check(rtText:find("Cover your left hand first: it is your thinnest spot. Realistic Temperature pulls your clothing's warmth 30% of the way toward your thinnest spot.", 1, true) ~= nil,
    "the thinnest spot is named with the mod's own pull toward it")
G.check(rtText:find("Dry off: wet skin makes you lose heat x1.2 faster.", 1, true) ~= nil, "wet skin brings the mod's wetness multiplier")
G.check(rtText:find("What it costs now | Nothing right now", 1, true) ~= nil, "Cold 1 costs nothing")
G.check(rtText:find("Calories", 1, true) == nil, "the game's drain multipliers are left out, since this mod stops the game's thermoregulator")
local thinColour, warmColour = W.colour(rd, 0), W.colour(rd, 6)
G.check(thinColour.b > thinColour.g and warmColour.g > warmColour.b, "the figure tints thin parts blue and warm ones green")
G.same(W.page().label(rd, 0), "Left Hand  warmth 0%", "the figure label shows warmth, not skin")
local rtDetails = W.details(rd, 6)
G.same(rtDetails[1].text .. "=" .. rtDetails[1].right .. " | " .. rtDetails[2].text, "Upper Torso=warmth 70% | Clothing warmth 70%, wind block 30%",
    "a part's card shows its warmth, no skin reading")
local hypo3 = linesText(W.read(makePlayer({}, { thermos = rtThermos, moodles = { hypo = 3 }, core = 29 }), G.now))
G.check(hypo3:find("At Cold 4 you lose about 1.0 health a game minute while your core is not rising", 1, true) ~= nil, "Cold 3 warns of the mod's Cold 4 damage")
local hypo4 = linesText(W.read(makePlayer({}, { thermos = rtThermos, moodles = { hypo = 4 }, core = 24 }), G.now))
G.check(hypo4:find("Losing about 1.0 health a game minute while your core is not rising", 1, true) ~= nil and hypo4:find("Too cold to walk or run", 1, true) ~= nil,
    "Cold 4 shows the damage and the game's stop")
G.client = true
local mpHypo4 = linesText(W.read(makePlayer({}, { thermos = rtThermos, moodles = { hypo = 4 }, core = 24 }), G.now))
G.check(mpHypo4:find("Losing health while your core is not rising", 1, true) ~= nil, "in multiplayer the server caps that damage, so no number is given")
G.client = false
G.mods = {}
RC_TempSim = nil

G.client = true
G.sent = {}
W.remote, W.remoteAt, W.nextAsk, W.firstAsk = nil, 0, 0, nil
local mp = makePlayer({ shirt }, { thermos = cold })
local md = W.read(mp, G.now)
G.same(md.source .. " " .. #G.sent .. " " .. G.sent[1].module .. " " .. G.sent[1].command, "waiting 1 RVFUI warmth",
    "in multiplayer the page asks the server, because the game only updates skin temperatures there")
W.read(mp, G.now + 500)
G.same(#G.sent, 1, "and asks at most every two seconds")
local mpLines = {}
for _, line in ipairs(W.lines(md)) do mpLines[#mpLines + 1] = line.text or "" end
G.check(table.concat(mpLines, " | "):find("waiting for its first answer", 1, true) ~= nil, "until it answers the page says it is waiting")
W.onServerCommand("RVFUI", "warmth", T.sample(cold))
md = W.read(mp, G.now + 1000)
G.same(md.source .. " " .. string.format("%.1f", md.nodes[1].skin), "server 26.0", "the server's answer fills the figure")
md = W.read(mp, G.now + 7000)
G.same(md.source, "silent", "a server that stops answering is named")
G.client = false

G.replies = {}
dofile(SERVER .. "RVFUI/WarmthServer.lua")
local asker = makePlayer({}, { thermos = cold, id = 7 })
G.fire("OnClientCommand", "RVFUI", "warmth", asker, {})
G.fire("OnClientCommand", "RVFUI", "warmth", asker, {})
G.fire("OnClientCommand", "Other", "warmth", asker, {})
G.same(#G.replies, 1, "the server answers once per 0.9 s per player, and only its own command")
G.same(G.replies[1].player == asker and G.replies[1].args.nodes[2].skin, 26, "the answer goes to the asking player with that player's own readings")
G.now = G.now + 1000
G.fire("OnClientCommand", "RVFUI", "warmth", asker, {})
G.same(#G.replies, 2, "after the gap it answers again")

local tabs = {}
UI.registerTab({ id = "health", title = "Health", order = 45, create = function() end })
for _, def in ipairs(UI.pagesOf("health")) do tabs[#tabs + 1] = def.title end
G.same(table.concat(tabs, " "), "Protection Warmth", "Protection and Warmth are pages of Health, in that order")
G.same(#UI.visibleTabs(player), 1, "and get no tab of their own")
local badge = UI.byId.warmth.badge
G.same(tostring(badge(makePlayer({}, { moodles = { hypo = 1 } }))) .. " " .. tostring(badge(makePlayer({}, { moodles = { hyper = 2 } }))) .. " "
    .. tostring(badge(makePlayer({}, { moodles = { hypo = 3 } }))) .. " " .. tostring(badge(makePlayer({}, { damage = 0.1 }))), "nil soon bad bad",
    "Warmth is marked amber from level 2, when you get slower, and red from level 3 or while the cold caps your health")

for i = 0, 16 do TEX["media/ui/BodyParts/bps_male_" .. F.FILES[i]] = { x = i * 6, y = 0, w = 6, h = 300 } end
local function open(id, who)
    local def = UI.byId[id]
    local panel = def.create(who or player, 0, 0, 1200, 700)
    panel:initialise()
    panel:instantiate()
    def.onShow(panel)
    return panel
end
local function drawn(panel)
    G.texts = {}
    panel:render()
    return table.concat(G.texts, "|")
end
local panel = open("protection")
local text = drawn(panel)
G.check(text:find("Bites and blades|Scratches and blunt|Bullets", 1, true) == 1, "the page starts with the threat buttons")
G.check(text:find("Zombie bite from the front", 1, true) ~= nil and text:find("Open to standing zombies", 1, true) ~= nil, "then the protection numbers and warnings")
local bare = G.tints["media/ui/BodyParts/bps_male_left-hand"]
local helmeted = G.tints["media/ui/BodyParts/bps_male_head"]
G.check(bare.r > bare.g and helmeted.g > helmeted.r, "the figure tints bare parts red and well covered ones green")

local function click(kind, data)
    for _, h in ipairs(panel.hits) do
        if h.kind == kind and (data == nil or h.data == data) then
            panel:onMouseDown(h.x + 1, h.y + 1)
            return true
        end
    end
    return false
end
G.check(click("button", "scratch"), "the scratches button is clickable")
G.same(panel.state.threat .. " " .. panel.data.threat.id, "scratch scratch", "and switches the numbers to scratch defence")
G.check(click("row", 9), "a part row is clickable")
G.same(panel.state.part, 9, "and picks that part for the card")
G.check(drawn(panel):find("Neck: stops 0% of scratches and blunt", 1, true) ~= nil, "the card shows the picked part")
local f = panel.figure
panel:onMouseDown(f.x + (8 * 6 + 3) * f.scale, f.y + 10)
G.same(panel.state.part, 8, "clicking the figure picks the part under the mouse")
G.check(drawn(open("warmth", chilled)):find("Core temperature", 1, true) ~= nil, "the Warmth page draws its reading")

S.register({ id = "broken", title = "Broken", read = function() error("boom") end }, 99)
local broken = open("broken")
G.check(drawn(broken):find("This page stopped after an error", 1, true) ~= nil, "a page that fails says so once instead of failing every frame")
broken:rebuild()
G.same(G.logged("page broken stopped until the next start"), 1, "and logs the error once")

CharacterTrait = CharacterTrait or {}
CharacterTrait.WEIGHT_GAIN, CharacterTrait.WEIGHT_LOSS, CharacterTrait.ILLITERATE = "gains", "loses", "illiterate"
local function eater(weight, calories, carbs, fat, protein, trait)
    local n = { getWeight = function() return weight end, getCalories = function() return calories end, getCarbohydrates = function() return carbs end,
        getLipids = function() return fat end, getProteins = function() return protein end }
    local stats = { get = function(_, k) return k == "thirst" and THIRSTY or 0 end }
    local moodles = { getMoodleLevel = function(_, k) return k == "eaten" and EATEN or 0 end }
    return { getStats = function() return stats end, getMoodles = function() return moodles end, getPlayerNum = function() return 0 end,
        isKnownPoison = function(_, item) return item.known == true end, isRecipeActuallyKnown = function() return false end,
        getNutrition = function() return n end, hasTrait = function(_, t) return t == trait end, isDead = function() return false end, isFemale = function() return false end }
end
CharacterStat = { HUNGER = "hunger", THIRST = "thirst" }
MoodleType = { HUNGRY = "hungry", THIRST = "thirsty", FOOD_EATEN = "eaten" }
THIRSTY, EATEN = 0.4, 0
UI.Health = { busy = function() return false end }
dofile(CLIENT .. "RVFUI/Larder.lua")
dofile(CLIENT .. "RVFUI/Food.lua")
local Food, Larder = UI.Food, UI.Larder
local even = Food.read(eater(80, 500, 100, 100, 100))
G.same(even.gainAt .. " " .. even.loseAt .. " " .. even.perDay, "1000 0 0", "at 80 kg weight holds between 0 and 1000 calories")
G.same(Food.read(eater(80, 500, 0, 0, 0, "gains")).gainAt .. " " .. Food.read(eater(80, 500, 0, 0, 0, "loses")).gainAt, "700 1800", "the weight traits move the gaining mark")
G.same(Food.read(eater(60, -200, 0, 0, 0)).loseAt, -300, "a light body only loses below a deeper mark")
G.check(near(Food.read(eater(80, 2000, 0, 0, 0)).perDay, 1.3e-5 * 0.5 * 86400, 1e-6), "half the full rate at 2000 calories")
G.check(near(Food.read(eater(80, 2000, 401, 0, 0)).perDay, 1.3e-5 * 86400, 1e-6) and near(Food.read(eater(80, 2000, 0, 701, 0)).perDay, 1.3e-5 * 1.5 * 86400, 1e-6),
    "much carbohydrate or fat makes the gain two or three times as fast")
G.check(near(Food.read(eater(80, -1250, 900, 0, 0)).perDay, -8.5e-6 * 0.5 * 86400, 1e-6), "losing does not care about carbohydrates")
G.same(Food.weightClass(50).name .. "|" .. Food.weightClass(65).name .. "|" .. Food.weightClass(80).name .. "|" .. Food.weightClass(100).name, "Emaciated|Very underweight|Healthy weight|Obese",
    "weight classes change where the game changes the traits")
G.same(tostring(Food.badge(eater(80, 0, 0, 0, 0))) .. " " .. tostring(Food.badge(eater(101, 0, 0, 0, 0))), "nil bad", "only a weight far out marks the page")
text = drawn(open("food", eater(82.44, 640, 210, 180, 120)))
G.check(text:find("82.4 kg", 1, true) ~= nil and text:find("640", 1, true) ~= nil and text:find("Protein", 1, true) ~= nil and text:find("1.5 times as fast now", 1, true) ~= nil,
    "the Food page shows weight, calories and what was eaten")

local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function bag(kind, mine, t)
    return { getItems = function() return list(t) end, getType = function() return kind end, isInCharacterInventory = function() return mine end }
end
local function edible(name, o)
    local item = { cls = "Food", known = o.known }
    local values = { getDisplayName = name, getScriptItem = { isCantEat = function() return o.sealed == true end }, getOpeningRecipe = o.sealed and "OpenCannedFood" or false,
        isSpice = false, isBurnt = false, isRotten = o.rotten == true, isTainted = false, getHungerChange = (o.hunger or 0) / 100, getBaseHunger = (o.base or o.hunger or 0) / 100,
        getThirstChange = 0, getOffAgeMax = o.days and 10 or 1000000000, getAge = 10 - (o.days or 0), isFrozen = false, isFresh = true, isPackaged = o.packaged == true,
        getCustomMenuOption = false, getCalories = 100, getProteins = 5, isbDangerousUncooked = o.raw == true, isCooked = false, getUnhappyChange = 0 }
    for k, v in pairs(values) do item[k] = function() return v or nil end end
    for _, k in ipairs({ "isRotten", "isPackaged", "isbDangerousUncooked" }) do item[k] = function() return values[k] end end
    return item
end
local function bottle(amount, tainted)
    local fluids = { isEmpty = function() return amount == 0 end, isTaintedStatusKnown = function() return tainted == true end, isHiddenAmount = function() return false end,
        getCapacity = function() return 1 end, getAmount = function() return amount end,
        getPrimaryFluid = function() return { getFluidTypeString = function() return "Water" end, getTranslatedName = function() return "Water" end } end }
    return { getDisplayName = function() return "Bottle" end, getFluidContainer = function() return fluids end, isSealed = function() return false end }
end
local gameInstanceof = instanceof
function instanceof(o, c) return o.cls == c or gameInstanceof ~= nil and gameInstanceof(o, c) end
local opener, bags, done = false, {}, {}
getScriptManager = function() return { getCraftRecipe = function(_, name) return name end } end
HandcraftLogic = { new = function() return { setContainers = function() end, setRecipeFromContextClick = function() end, canPerformCurrentRecipe = function() return opener end } end }
ISInventoryPaneContextMenu = { getContainers = function() return list(bags) end,
    onEatItems = function(items, share, num, recipe, percent) done = { items[1], share, num, recipe, percent } end,
    onDrinkFluid = function(item, share) done = { item, share } end }

local apple, can, water = edible("Apple", { hunger = -15, days = 0.5 }), edible("Chili", { sealed = true, packaged = true }), bottle(1)
bags = { bag("none", true, { edible("Chips", { hunger = -15, packaged = true }), edible("Chips", { hunger = -15, packaged = true }), can, apple, water, bottle(1, true),
        edible("Old meat", { hunger = -20, rotten = true }), edible("Berry", { hunger = -5, known = true }), edible("Matches", {}) }),
    bag("fridge", false, { edible("Egg", { hunger = -8, days = 6, raw = true }) }) }
local eats = eater(80, 500, 100, 100, 100)
local larder = Larder.read(eats)
local function names(t)
    local out = {}
    for _, e in ipairs(t) do out[#out + 1] = e.name .. (e.count > 1 and " x" .. e.count or "") .. (e.rank == 3 and " later" or "") end
    return table.concat(out, ", ")
end
G.same(names(larder.foods), "Apple, Chips x2, Egg later, Chili later", "food that spoils soonest comes first, then what must be cooked or opened, and nothing rotten or known to be poison")
G.same(names(larder.drinks), "Bottle", "water known to be tainted is left out")
G.same(larder.foods[3].place .. ", " .. larder.foods[3].keep .. ", " .. larder.foods[3].gives, "in the fridge, 6 days left, cook it first", "a card says where it is and what stands in the way")
G.same(larder.foods[2].note .. "|" .. larder.foods[1].note, "100 kcal, 5 protein|", "calories show for packaged food only, unless the character knows nutrition")
G.same(names(Larder.pick(larder, 3, false)) .. " / " .. names(Larder.pick(larder, 3, true)), "Apple, Chips x2, Bottle / Bottle, Apple, Chips x2", "there is always a place for a drink, first when thirsty")
Larder.use(eats, larder.foods[1])
G.check(done[1] == apple and done[2] == 1 and done[3] == 0, "Eat eats all of it, the way the game does")
Larder.use(eats, larder.foods[1], true)
G.same(done[2] .. " " .. done[5], "0.5 50", "Half eats half")
Larder.use(eats, larder.drinks[1])
G.check(done[1] == water and near(done[2], 0.8, 1e-6), "Drink takes what the thirst asks for")
done = {}
G.check(not Larder.use(eats, larder.foods[4]) and done[1] == nil, "a can that can't be opened does nothing")
opener = true
G.now = G.now + 3000
larder = Larder.read(eats)
G.same(names(larder.foods), "Apple, Chips x2, Chili, Egg later", "with an opener the can is ready")
Larder.use(eats, larder.foods[3])
G.check(done[1] == can and done[4] == "OpenCannedFood" and done[5] == 100, "and is opened and eaten in one go")
G.same(tostring(Larder.usable(larder.foods[1], true)), "false", "nobody eats on a full stomach")

local function at(item, location)
    item.getBodyLocation = function() return location end
    return item
end
local wornNow = { at(shirt, "tshirt"), at(jacket, "jacket"), at(helmet, "hat") }
local dresser = makePlayer(wornNow)
function dresser:getWornItems()
    local entries = {}
    for _, it in ipairs(wornNow) do entries[#entries + 1] = { getItem = function() return it end, getLocation = function() return it:getBodyLocation() end } end
    local all = G.list(entries)
    all.getBodyLocationGroup = function() return { isExclusive = function(_, a, b) return a == "coat" and b == "jacket" end } end
    return all
end
function dresser:isEquippedClothing(item)
    for _, it in ipairs(wornNow) do if it == item then return true end end
    return false
end
local gloves = at(clothing({ name = "Leather Gloves", parts = { 0, 1 }, bite = 40, scratch = 60 }), "hands")
local thinCoat = at(clothing({ name = "Thin Coat", parts = { 2, 3, 4, 5, 6, 7 }, bite = 5, scratch = 5 }), "coat")
local vest = at(clothing({ name = "Thick Shirt", parts = { 6, 7 }, bite = 20, scratch = 20 }), "tshirt")
bags = { bag("none", true, { gloves, thinCoat, shirt }), bag("floor", false, { vest }) }
local reading = P.read(dresser, "bite")
local better = P.better(dresser, reading)
G.same(better[0].name .. " " .. better[0].stop .. " " .. tostring(better[0].mine), "Leather Gloves 0.4 true", "bare hands are offered the gloves from the bag")
G.check(better[2] == nil and better[3] == nil, "a coat that closes one gap but takes the better jacket off is not offered")
G.same(better[6].name .. " " .. better[6].stop .. " " .. tostring(better[6].mine), "Thick Shirt 0.5 false", "a shirt lying near counts together with the jacket kept on over it")
G.same(tostring(better[8]), "nil", "what you wear already is never offered")

require "RVFUI/ProtectionBoard"
require "RVFUI/FoodBoard"
reading.better, reading.burden = better, P.burden(dresser)
local gaps = UI.ProtectionBoard.weakest(reading)
G.same(gaps[1].name .. ", " .. gaps[1].stop, "Both hands, 0", "the widest gap comes first, left and right together")
local strip = UI.ProtectionBoard.strip(reading)
G.same(#strip .. " " .. strip[5][1] .. " " .. strip[5][2], "6 Swing speed x 0.97", "the row on top: four kinds of hits, then what the gear costs")

for _, f in ipairs({ "drawItemIcon", "drawLine2", "drawTextureAllPoint", "drawTextureScaled", "drawTextZoomed", "drawTextureScaledAspect" }) do Base[f] = function() end end
apple.getJobDelta, water.getJobDelta = function() return 0 end, function() return 0 end
for _, b in ipairs(bags) do for i = 0, b.getItems():size() - 1 do b.getItems():get(i).getJobDelta = function() return 0 end end end
local worn2
ISInventoryPaneContextMenu.onWearItems = function(items) worn2 = items[1] end
local function boarded(id, who)
    local def = UI.byId[id]
    local p = def.create(who, 0, 0, 1700, 900)
    p.parent = { board = function() return true end }
    p:initialise()
    p:instantiate()
    def.onShow(p)
    return p, drawn(p)
end
local function press(p, wanted)
    for _, h in ipairs(p.hits) do
        if h.kind == "act" and wanted(h.data) then return p:onMouseDown(h.x + 1, h.y + 1) end
    end
end
UI.stopped["better clothes"], UI.stopped["what you can eat"] = nil, nil
local page, written = boarded("protection", dresser)
G.check(UI.stopped["page layout protection"] == nil and written:find("Where you are weakest", 1, true) ~= nil and written:find("0% to 40%", 1, true) ~= nil, "the Protection page draws in the new look")
press(page, function(data) return data.wear == gloves end)
G.check(worn2 == gloves, "Wear puts the offered gloves on")
bags = { bag("none", true, { can, apple, water }) }
can.getJobDelta = function() return 0 end
page, written = boarded("food", eats)
G.check(UI.stopped["page layout food"] == nil and written:find("Good to eat now", 1, true) ~= nil and written:find("Open and eat", 1, true) ~= nil, "the Food page draws in the new look")
press(page, function(data) return data.entry and data.entry.item == apple and data.half end)
G.check(done[1] == apple and done[2] == 0.5, "its Half button eats half")

require "RVFUI/WarmthBoard"
Temperature.getTrueInsulationValue = function(v) return 2 * v + 0.5 * v * v * v end
Temperature.getTemperaturePostfix = Temperature.getTemperaturePostfix or function() return "C" end
local coat = at(clothing({ name = "Winter Coat", parts = { 2, 3, 4, 5, 6, 7 }, warmth = 0.9, wind = 0.8 }), "coat")
local mittens = at(clothing({ name = "Wet Mittens", parts = { 0, 1 }, warmth = 0.4, wet = 100, kept = 50 }), "hands")
shirt = at(clothing({ name = "Holed Shirt", parts = { 6, 7 }, warmth = 0.2, holes = { [6] = true } }), "tshirt")
jacket = at(clothing({ name = "Jacket", parts = { 2, 3, 4, 5, 6, 7 }, warmth = 0.6 }), "jacket")
wornNow[1], wornNow[2] = shirt, jacket
bags = { bag("none", true, { coat, mittens }) }
local sums = W.sums(dresser)
G.check(near(sums[6], 0.05 + 0.05 + 1.308, 1e-6) and near(sums[7] - sums[6], 0.404, 1e-6), "warmth adds up as in the game: a little for each layer, and nothing more from a layer with a hole there")
local found = W.search(dresser)
G.check(near(found.worn[6], sums[6] * 0.25, 1e-6), "and is a share of what the game reckons with for that part")
G.check(near(found.better[0].warmth, 0.05 + (0.8 + 0.032) * 0.25 * 0.75, 1e-6), "wet and worn mittens keep less")
G.check(found.better[6].item == coat and near(found.better[6].warmth, (0.05 + 0.05 + 1.8 + 0.3645) * 0.25, 1e-6), "a coat counts without the jacket the game takes off for it")
G.same(found.pieces[1].name .. ", " .. found.pieces[2].name, "Jacket, Holed Shirt", "what you wear is listed by the warmth it adds")
local off
ISInventoryPaneContextMenu.unequipItem = function(item) off = item end
local shivers = makePlayer(wornNow, { thermos = cold, moodles = { hypo = 1 }, core = 36.2 })
shivers.getWornItems, shivers.isEquippedClothing = dresser.getWornItems, dresser.isEquippedClothing
G.client, W.remote = false, nil
MoodleType.HYPOTHERMIA, MoodleType.HYPERTHERMIA, CharacterStat.TEMPERATURE = "hypo", "hyper", "temp"
page, written = boarded("warmth", shivers)
G.check(UI.stopped["page layout warmth"] == nil and UI.stopped["warmer clothes"] == nil and written:find("Where your clothes are thinnest", 1, true) ~= nil and written:find("Winter Coat", 1, true) ~= nil, "the Warmth page draws in the new look")
press(page, function(data) return data.wear == coat end)
G.check(worn2 == coat, "Wear puts the coat on")
G.same(#UI.WarmthBoard.strip(W.read(shivers, G.now)), 6, "with six readings on top")
local sweats = makePlayer(wornNow, { thermos = cold, moodles = { hyper = 2 }, core = 39.2 })
sweats.getWornItems, sweats.isEquippedClothing = dresser.getWornItems, dresser.isEquippedClothing
page, written = boarded("warmth", sweats)
G.check(written:find("What keeps you warm", 1, true) ~= nil, "when too hot it lists what to take off")
press(page, function(data) return data.off == jacket end)
G.check(off == jacket, "and Take off does that")
page = boarded("food", eats)
page.parent = nil
G.check(drawn(page):find("The white mark is where you are now", 1, true) ~= nil, "and the plain page is still there")

G.finish()
