local ROOT = "mods/Body/RVFBody/42/media/lua/"
local failed = 0
local function check(ok, name)
    print((ok and "ok    " or "FAIL  ") .. name)
    if not ok then failed = failed + 1 end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end
function getModInfoByID() return nil end
SandboxVars = { RVFBody = {} }
local loaded = {}
function require(name)
    if loaded[name] then return loaded[name] end
    loaded[name] = true
    dofile(ROOT .. "shared/" .. name .. ".lua")
    return RVFBody
end
require "RVFBody/Content"
local B = RVFBody

local texts = io.open(ROOT .. "shared/Translate/EN/UI.json"):read("*a")
local function hasText(key) return texts:find('"' .. key .. '":', 1, true) ~= nil end
local function record(slots) return { heritage = "human", slots = slots, organs = {}, genes = { level = 1, xp = 0 } } end
local function part(item, tier, extra)
    local e = { item = "RVFBody." .. item, tier = tier, cond = 100, power = 100, q = 1 }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
end
BodyPartType = setmetatable({}, { __index = function(_, k) return k end })
local wholePart = setmetatable({}, { __index = function(_, k) return function() return k == "getHealth" and 100 or 0 end end })
local body = { getBodyDamage = function() return { getBodyPart = function() return wholePart end } end }

local last = 0
for i, id in ipairs(B.TIER_ORDER) do
    check(B.TIERS[id].eff > last and B.TIERS[id].order == i and hasText("UI_rvfbody_tier_" .. id), id .. " is stronger than the grade below and has a name")
    last = B.TIERS[id].eff
end
check(hasText("UI_rvfbody_tier_grown"), "living grafts have their own word")

local heart, chip = B.implants["RVFBody.SyntheticHeart"], B.implants["RVFBody.MemoryChip"]
check(B.tierOf(heart, "replacement") == "replacement" and B.tierOf(chip, "replacement") == "medical", "only a part that does an organ's work can be a plain replacement")
check(B.tierOf(chip, "crude") == "medical", "a part whose only point is a trait starts at medical")
check(B.tierOf(heart, nil) == "medical" and B.tierOf(heart, "legendary") == "medical", "an ordinary part never turns legendary by its mark")
check(B.tierOf({ kind = "cyber", legend = true }, "crude") == "legendary", "a legend is always legendary")

for _, want in ipairs({ { "crude", 80 }, { "replacement", 100 }, { "medical", 110 }, { "military", 125 }, { "prototype", 140 } }) do
    local caps = B.capacities(body, record({ heart = part("SyntheticHeart", want[1]) }), nil)
    check(near(caps.pumping, want[2]) and near(caps.sight, 100), want[1] .. " heart pumps at " .. want[2])
end
check(near(B.capacities(body, record({ heart = part("SyntheticHeart", "military", { power = 0 }) }), nil).pumping, 40), "a heart without power is a missing heart")
check(near(B.capacities(body, record({ liver = part("FiltrationLiver", "prototype"), kidneys = part("DialysisKidneys", "crude") }), nil).filtering, 100 * 1.24 * 0.92),
    "liver and kidneys share the filtering")

check(B.collect(record({ heart = part("SyntheticHeart", "replacement") })).endurance == nil, "a replacement brings no gift")
check(B.collect(record({ heart = part("SyntheticHeart", "medical") })).enduranceLow == nil, "medical has one gift")
local gifts = B.collect(record({ heart = part("SyntheticHeart", "prototype") }))
check(near(gifts.endurance, 0.003 * 1.4) and near(gifts.enduranceLow, 0.003 * 1.4), "prototype has two")

local strain = {}
for _, id in ipairs(B.TIER_ORDER) do table.insert(strain, B.strain(heart, id)) end
check(table.concat(strain, " ", 1, 5) == "8 6 6 5 4", "a better heart strains the body less (" .. table.concat(strain, " ", 1, 5) .. ")")
check(B.strain({ kind = "cyber", legend = true, load = 6 }) == 0, "a legend doesn't strain it at all")

local missing
for fullType, def in pairs(B.implants) do
    for _, id in ipairs(B.TIER_ORDER) do
        local keys = B.giftTexts(fullType, id)
        if #keys == 0 then missing = fullType end
        for _, key in ipairs(keys) do if not hasText(key) then missing = key end end
    end
    if def.kind == "cyber" and not def.source and not def.second then missing = fullType .. " has no second gift" end
end
check(missing == nil, "every gift at every grade has a text" .. (missing and (", not " .. missing) or ""))
check(B.giftTexts("RVFBody.SyntheticHeart", "crude")[1] == "UI_rvfbody_fx_weak" and #B.giftTexts("RVFBody.SyntheticHeart", "prototype") == 2, "the card says weak, plain, one gift or two")

local script = io.open("mods/Body/RVFBody/42/media/scripts/rvfbody_workshop.txt"):read("*a")
local names = io.open(ROOT .. "shared/Translate/EN/Recipes.json"):read("*a")
local learned = script:match("LearnedRecipes = ([^,]+),")
local recipes, bad = 0, nil
for name, text in script:gmatch("craftRecipe (RVF_%w+)(.-)\n    }\n") do
    recipes = recipes + 1
    if not names:find('"' .. name .. '"', 1, true) then bad = name .. " has no text" end
    local makes = text:match("item 1 (RVFBody%.%w+),")
    if text:find("onImplantBuilt") and not (B.implants[makes] and B.implants[makes].replaces and learned:find(name, 1, true)) then bad = name end
end
check(recipes == 15 and bad == nil, "seven organs in two grades and the rebuild, all taught by the handbook" .. (bad and (", not " .. bad) or ""))
local machines, listed = 0, 0
for fullType, def in pairs(B.implants) do
    if def.kind == "cyber" and not def.legend then
        machines = machines + 1
        if script:find(fullType .. " = " .. fullType .. ",", 1, true) then listed = listed + 1 end
    end
end
check(machines == listed, "every machine can be rebuilt from two (" .. listed .. ")")

Perks = { Electricity = "Electricity", Doctor = "Doctor" }
function isServer() return false end
function ZombRand() return 5 end
function B.markTier(item, tier) item.tier = B.tierOf(B.implants[item.ft], tier) end
local function newItem(ft, cond, tier)
    return { ft = ft, cond = cond, tier = tier, getFullType = function(s) return s.ft end, getCondition = function(s) return s.cond end,
        setCondition = function(s, v) s.cond = v end, getModData = function(s) return { [B.TIER_ITEM_KEY] = s.tier } end }
end
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local maker = { getPerkLevel = function() return 5 end }
local function craft(recipe, out, used)
    return { getRecipe = function() return { getName = function() return recipe end } end, getAllCreatedItems = function() return list({ out }) end,
        getAllDestroyInputItems = function() return list(used or {}) end, getCharacter = function() return maker end }
end
require "RVFBody/Workshop"
local built = newItem("RVFBody.SyntheticHeart", 100)
B.onImplantBuilt(craft("RVF_MakeshiftHeart", built), maker)
check(built.tier == "crude" and built.cond == 70, "a makeshift heart comes out worn, less so with skill")
B.onImplantBuilt(craft("RVF_ReplacementHeart", built), maker)
check(built.tier == "replacement" and built.cond == 95, "a replacement comes out nearly new")
local a, b = newItem("RVFBody.MemoryChip", 20, "medical"), newItem("RVFBody.MemoryChip", 45, "medical")
B.onImplantRebuilt(craft("RVF_RebuildImplant", built, { a, b, newItem("Base.Screws", 100) }), maker)
check(built.tier == "medical" and built.cond == 85, "two worn parts make one good medical one")
check(B.canRebuild(a) and B.canRebuild(newItem("Base.Screwdriver", 50)) and not B.canRebuild(newItem("RVFBody.SyntheticHeart", 50, "military")), "a military part is never taken for a rebuild")

local function read(name) return io.open("mods/Body/RVFBody/42/media/scripts/" .. name):read("*a") end
local items, models = read("rvfbody_items.txt"), read("rvfbody_implant_models.txt")
local function split(text) local t = {} for v in (text or ""):gmatch("[^;]+") do table.insert(t, v) end return t end
local function exists(path) local f = io.open("mods/Body/RVFBody/42/media/" .. path) if f then f:close() end return f ~= nil end
local missing, packed = {}, 0
for ft in pairs(B.implants) do
    local name = ft:match("%.(.+)$")
    local block = items:match("item " .. name .. "%s*(%b{})") or ""
    local shapes, icons = split(block:match("WorldStaticModelsByIndex = ([^,]+),")), split(block:match("IconsForTexture = ([^,]+),"))
    if #shapes > 0 then
        packed = packed + 1
        if #shapes ~= 6 or #icons ~= 6 then table.insert(missing, name .. " has " .. #shapes .. " models and " .. #icons .. " icons") end
    else
        shapes, icons = split(block:match("WorldStaticModel = ([^,]+),")), split(block:match("Icon = ([^,]+),"))
        if #shapes ~= 1 then table.insert(missing, name .. " has no model") end
    end
    for _, shape in ipairs(shapes) do
        local id = shape:gsub("^RVFBody%.", "")
        local mesh = (models:match("model " .. id .. "%s*(%b{})") or ""):match("mesh = ([^,]+),")
        if not mesh or not exists("models_X/" .. mesh .. ".x") then table.insert(missing, id) end
    end
    for _, icon in ipairs(icons) do
        if not exists("textures/Item_" .. icon .. ".png") then table.insert(missing, icon) end
    end
end
check(#missing == 0 and packed == 22, "every implant has a model and an icon for each grade it comes in " .. table.concat(missing, ", "))

local boxed = { ft = "RVFBody.SyntheticHeart", pack = -1, getFullType = function(s) return s.ft end,
    md = { [B.TIER_ITEM_KEY] = "military" }, getModData = function(s) return s.md end, getModelIndex = function(s) return s.pack end, setModelIndex = function(s, i) s.pack = i end,
    getWorldStaticModelsByIndex = function(s) return s.shapes and { size = function() return s.shapes end } end, shapes = 6 }
B.dress(boxed)
check(boxed.pack == 4, "a military heart lies in its army case")
B.dress(boxed, true)
check(boxed.pack == 0, "one cut out of a body is bare")
boxed.pack = 3
B.dress(boxed)
check(boxed.pack == 0, "  and stays bare")
boxed.md = { [B.TIER_ITEM_KEY] = "crude" }
B.dress(boxed)
check(boxed.pack == 1, "an old save's part that lost its picture gets the one of its grade back")
boxed.ft, boxed.pack = "RVFBody.BioStomach", -1
B.dress(boxed)
check(boxed.pack == -1, "a living graft stays in its jar")

B.registerImplant("Test.HookArm", { slot = "arm_l", limb = true, tier = "replacement" })
check(B.tierOf(B.implants["Test.HookArm"], "prototype") == "replacement" and B.tierOf(B.implants["Test.HookArm"]) == "replacement", "a part made in one grade only always has it")
boxed.ft, boxed.shapes = "Test.HookArm", 1
B.dress(boxed)
check(boxed.pack == -1, "a part without packs of its own is left as it is")

print(failed == 0 and "all passed" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
