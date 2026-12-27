require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/PartPage"

local UI = RVFUI
local C = UI.Theme.color
if UI.Food then return end

local Food = {}
UI.Food = Food

local DAY = 86400
local GAIN, LOSS = 1.3e-5, 8.5e-6
local GAIN_FULL, LOSS_FULL = 4000, 2500
local CALORIES_MIN, CALORIES_MAX = -2200, 3700
local STORE_MIN, STORE_MAX = -500, 1000
local RICH, VERY_RICH = 400, 700
local WEIGHTS = {
    { to = 50, light = true, name = "Emaciated", c = C.warn }, { to = 65, light = true, name = "Very underweight", c = C.warn },
    { to = 75, light = true, name = "Underweight", c = C.amber },
    { to = 85, name = "Healthy weight", c = C.good }, { to = 100, name = "Overweight", c = C.amber }, { to = 1000, name = "Obese", c = C.warn },
}
local WEIGHT_MIN, WEIGHT_MAX = 40, 115
local STILL = 0.005
Food.WEIGHTS, Food.STILL = WEIGHTS, STILL

function Food.weightClass(weight)
    for _, class in ipairs(WEIGHTS) do
        if weight < class.to or class.light and weight == class.to then return class end
    end
    return WEIGHTS[#WEIGHTS]
end

-- The calorie marks where the body starts to gain and to lose, as the game's Nutrition.updateWeight has them
function Food.marks(weight, gainsEasily, losesEasily)
    local gain = 1000
    if gainsEasily and weight < 90 then gain = 700 end
    if losesEasily and weight > 70 then gain = 1800 end
    return gain + (weight - 80) * 40, math.min(0, (weight - 70) * 30)
end

function Food.richness(d)
    local most = math.max(d.carbs, d.fat)
    return most > VERY_RICH and 3 or most > RICH and 2 or 1
end

function Food.perDay(d)
    if d.calories > d.gainAt then return GAIN * Food.richness(d) * math.min(1, d.calories / GAIN_FULL) * DAY end
    if d.calories < d.loseAt then return -LOSS * math.min(1, math.abs(d.calories) / LOSS_FULL) * DAY end
    return 0
end

function Food.read(player)
    local n = player:getNutrition()
    local d = { weight = n:getWeight(), calories = n:getCalories(), carbs = n:getCarbohydrates(), fat = n:getLipids(), protein = n:getProteins() }
    d.gainAt, d.loseAt = Food.marks(d.weight, player:hasTrait(CharacterTrait.WEIGHT_GAIN), player:hasTrait(CharacterTrait.WEIGHT_LOSS))
    d.perDay = Food.perDay(d)
    return d
end

local function whole(v) return tostring(math.floor(v + 0.5)) end

local function weightBands()
    local bands, from = {}, WEIGHT_MIN
    for _, class in ipairs(WEIGHTS) do
        bands[#bands + 1] = { from = from, to = math.min(class.to, WEIGHT_MAX), c = class.c }
        from = class.to
    end
    return bands
end

function Food.trendText(d)
    if d.perDay > STILL then return "Gaining about " .. string.format("%.2f", d.perDay) .. " kg a day at this level", C.amber end
    if d.perDay < -STILL then return "Losing about " .. string.format("%.2f", -d.perDay) .. " kg a day at this level", C.water end
    return "Holding your weight", C.good
end

function Food.lines(d)
    local class = Food.weightClass(d.weight)
    local trend, trendColour = Food.trendText(d)
    return {
        { kind = "head", text = "Weight" },
        { kind = "band", text = class.name, right = string.format("%.1f kg", d.weight), c = class.c, value = d.weight, min = WEIGHT_MIN, max = WEIGHT_MAX, bands = weightBands() },
        { kind = "note", text = "75 to 85 kg is healthy. Above or below it you get the game's weight traits until you are back." },
        { kind = "head", text = "Energy" },
        { kind = "band", text = "Calories in store", right = whole(d.calories), c = trendColour, value = d.calories, min = CALORIES_MIN, max = CALORIES_MAX, bands = {
            { from = CALORIES_MIN, to = d.loseAt, c = C.water }, { from = d.loseAt, to = d.gainAt, c = C.good }, { from = d.gainAt, to = CALORIES_MAX, c = C.amber } } },
        { kind = "note", text = trend, c = trendColour },
        { kind = "note", text = "You gain above " .. whole(d.gainAt) .. " and lose below " .. whole(d.loseAt) .. ". Walking burns about 5 times as much as standing still, running 8 times, sleep a fifth." },
    }
end

local function richBands()
    return { { from = STORE_MIN, to = RICH, c = C.good }, { from = RICH, to = VERY_RICH, c = C.amber }, { from = VERY_RICH, to = STORE_MAX, c = C.warn } }
end

local function richColour(v) return v > VERY_RICH and C.warn or v > RICH and C.amber or C.good end

function Food.strengthRate(protein)
    return protein > 50 and protein < 300 and 1.5 or protein < -300 and 0.7 or 1
end

local function proteinText(v)
    if v > 50 and v < 300 then return "Strength XP is 1.5 times as fast now", C.good, "Strength XP x1.5" end
    if v < -300 then return "Too little: Strength XP is down to 0.7 times", C.warn, "Strength XP x0.7" end
    return "Between 50 and 300 Strength XP is 1.5 times as fast", C.dim, "50 to 300: Strength XP x1.5"
end
Food.proteinText = proteinText

function Food.stores(d)
    local rich = Food.richness(d)
    local strength, strengthColour = proteinText(d.protein)
    return {
        { kind = "head", text = "What you ate" },
        { kind = "band", text = "Carbohydrates", right = whole(d.carbs), c = richColour(d.carbs), value = d.carbs, min = STORE_MIN, max = STORE_MAX, bands = richBands() },
        { kind = "band", text = "Fat", right = whole(d.fat), c = richColour(d.fat), value = d.fat, min = STORE_MIN, max = STORE_MAX, bands = richBands() },
        { kind = "note", text = rich > 1 and "So much that any weight gain goes " .. rich .. " times as fast" or "Above 400 weight gain doubles, above 700 it triples", c = rich > 1 and C.amber or C.dim },
        { kind = "band", text = "Protein", right = whole(d.protein), c = strengthColour, value = d.protein, min = STORE_MIN, max = STORE_MAX, bands = {
            { from = STORE_MIN, to = -300, c = C.warn }, { from = -300, to = 50, c = C.faint }, { from = 50, to = 300, c = C.good }, { from = 300, to = STORE_MAX, c = C.faint } } },
        { kind = "note", text = strength, c = strengthColour },
    }
end

function Food.badge(player)
    local weight = player:getNutrition():getWeight()
    return (weight <= 65 or weight >= 100) and "bad" or nil
end

local function readPage(player)
    local d = Food.read(player)
    local stats, moodles = player:getStats(), player:getMoodles()
    d.hunger, d.thirst = stats:get(CharacterStat.HUNGER), stats:get(CharacterStat.THIRST)
    d.hungry, d.thirsty = moodles:getMoodleLevel(MoodleType.HUNGRY), moodles:getMoodleLevel(MoodleType.THIRST)
    d.eaten = moodles:getMoodleLevel(MoodleType.FOOD_EATEN)
    d.larder = UI.guard("what you can eat", UI.Larder.read, player) or { foods = {}, drinks = {} }
    return d
end

UI.PartPage.register({ id = "food", title = "Food", badge = Food.badge, read = readPage, lines = Food.lines, stores = Food.stores,
    strip = function(d) return UI.FoodBoard.strip(d) end,
    board = function(ui, d) UI.FoodBoard.draw(ui, d) end,
    act = function(ui, data) UI.FoodBoard.act(ui, data) end,
    hint = "The white mark is where you are now" }, 22)

return Food
