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

print(failed == 0 and "all passed" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
