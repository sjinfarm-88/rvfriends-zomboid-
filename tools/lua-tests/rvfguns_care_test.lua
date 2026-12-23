local ROOT = "mods/Weapons/RVFGuns/42/media/lua/shared/RVFGuns/"
local Catalog, Care = dofile(ROOT .. "Catalog.lua"), dofile(ROOT .. "Care.lua")
local failed = 0

local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

local M9, M16 = Catalog.of("Base.Pistol"), Catalog.of("Base.AssaultRifle")
check("the two guns have the lives and jam rates of the spec",
    M9.life == 25000 and M16.life == 15000 and near(M9.jamBase, 1 / 5000) and near(M16.jamBase, 1 / 1000))

local function fired(gun, rounds, shot)
    local care = Care.new()
    for _ = 1, rounds do Care.fire(care, gun, shot or {}) end
    return care
end

check("a new gun looks new", Care.look(Care.new()) == Care.LOOK_A)
local at600 = fired(M9, 600)
check("600 rounds: half dirty and out of oil", near(at600.dirt, 50) and near(at600.oil, 0))
check("half dirty shows as look B", Care.look(at600) == Care.LOOK_B)
local at1200 = fired(M9, 1200)
check("1,200 rounds: fully dirty, look C", near(at1200.dirt, 100) and Care.look(at1200) == Care.LOOK_C)
check("a suppressor doubles the dirt", near(fired(M9, 300, { suppressed = true }).dirt, 50))

local function lifeInRounds(gun)
    local care, rounds = Care.new(), 0
    while care.parts > 0 do
        care.dirt = 0
        Care.fire(care, gun, {})
        rounds = rounds + 1
    end
    return rounds
end
check("a clean M9 lasts 25,000 rounds and an M16A2 15,000",
    math.abs(lifeInRounds(M9) - 25000) < 30 and math.abs(lifeInRounds(M16) - 15000) < 30)

local function after(exposure, change)
    local care = Care.new()
    for key, value in pairs(change or {}) do care[key] = value end
    Care.passTime(care, exposure)
    return care
end
local DAYS90 = 90 * 24
check("90 days stored dries the oil without rust", near(after({ hours = DAYS90 }).oil, 0) and near(after({ hours = DAYS90 }).rust, 0))
check("180 days stored gives 25 rust", near(after({ hours = 2 * DAYS90 }).rust, 25))
check("dry in a car 50, dry on open ground 100",
    near(after({ hours = DAYS90, place = "car" }, { oil = 0 }).rust, 50)
    and near(after({ hours = DAYS90, place = "ground" }, { oil = 0 }).rust, 100))
local rainy = { hours = 24, rainHours = 24 }
check("a day in the rain dry gives 25 rust, a quarter in a bag",
    near(after(rainy, { oil = 0 }).rust, 25) and near(after({ hours = 24, rainHours = 24, inBag = true }, { oil = 0 }).rust, 6.25))
check("an oiled gun doesn't rust in a day of rain", near(after(rainy).rust, 0) and after(rainy).oil < 66)
check("corrosive salts rust an oiled gun by 10 a day", near(after({ hours = 24 }, { salts = true }).rust, 10))
local inOneGo, inSteps = after({ hours = 3000 }), Care.new()
for _ = 1, 3000 do Care.passTime(inSteps, { hours = 1 }) end
check("many short looks add up to one long one", near(inOneGo.rust, inSteps.rust) and near(inOneGo.oil, inSteps.oil))

check("jam chance: clean is the base, fully dirty is 1 in 100",
    near(Care.jamChance(Care.new(), M9, 1), 1 / 5000) and near(Care.jamChance({ dirt = 100, rust = 0, parts = 100 }, M16, 1), 0.01))
local ruined = { dirt = 100, rust = 100, parts = 0 }
check("jam chance never passes 0.08, nor 0.002 for hand worked guns",
    near(Care.jamChance(ruined, M9, 3), 0.08) and near(Care.jamChance(ruined, { jamBase = 0 }, 1), 0.002))
check("jams switched off means none", Care.jamChance(ruined, M9, 0) == 0)

check("condition follows parts", Care.condition({ parts = 100 }) == 10 and Care.condition({ parts = 1 }) == 1 and Care.condition({ parts = 0 }) == 0)
local repaired = Care.new()
repaired.parts = 32
Care.takeOverCondition(repaired, 4)
local untouched = repaired.parts
Care.takeOverCondition(repaired, 7)
check("a base game repair is taken over, an unchanged condition is not", untouched == 32 and repaired.parts == 70)
local old = Care.fromOldGun(5, 10)
check("an old gun starts at dirt 30, oil 50, parts from condition", old.dirt == 30 and old.oil == 50 and old.parts == 50)

local seen, wrong = {}, 0
for look = 0, 2 do
    for _, open in ipairs({ false, true }) do
        for _, magazine in ipairs({ true, false }) do
            local index = Care.modelIndex(look, open, magazine)
            if seen[index] or index < 0 or index > 11 or Care.lookOfModelIndex(index) ~= look then wrong = wrong + 1 end
            seen[index] = true
        end
    end
end
check("the twelve pictures have twelve numbers in the agreed order",
    wrong == 0 and Care.modelIndex(0, false, true) == 0 and Care.modelIndex(1, true, false) == 7)
check("a worn barrel loses up to a third of its hit chance",
    Care.hitChanceFactor({ parts = 35 }) == 1 and near(Care.hitChanceFactor({ parts = 0 }), 2 / 3))

local letterOf = { [Care.LOOK_A] = "A", [Care.LOOK_B] = "B", [Care.LOOK_C] = "C" }
local counts, rolls = { A = 0, B = 0, C = 0 }, 5000
local seed = 7
local function random(low, high)
    seed = (seed * 16807) % 2147483647
    return low + (high - low) * seed / 2147483647
end
for _ = 1, rolls do
    local letter = letterOf[Care.look(Care.found({ A = 50, B = 40, C = 10 }, random))]
    counts[letter] = counts[letter] + 1
end
check("found guns look worn as often as their place says",
    math.abs(counts.A / rolls - 0.5) < 0.03 and math.abs(counts.B / rolls - 0.4) < 0.03 and math.abs(counts.C / rolls - 0.1) < 0.03)

print(failed == 0 and "RVF Guns care: all passed" or ("RVF Guns care: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
