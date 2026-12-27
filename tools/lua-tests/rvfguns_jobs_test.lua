local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded = {}
function require(name)
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end
local Care, Catalog, Jobs = require("RVFGuns/Care"), require("RVFGuns/Catalog"), require("RVFGuns/Jobs")
local M9 = Catalog.of("Base.Pistol")

local function after(jobId, change)
    local care = Care.new()
    for key, value in pairs(change) do care[key] = value end
    Jobs.byId[jobId].finish(care)
    return care
end

local wiped = after("wipe", { dirt = 60, oil = 0 })
check("wipe and oil: 35 less dirt, full oil", wiped.dirt == 25 and wiped.oil == 100)
local cleaned = after("clean", { dirt = 100, oil = 0, rust = 60, salts = true, rounds = 1300 })
check("full clean: no dirt, full oil, 50 less rust, salts gone, counter at 0",
    cleaned.dirt == 0 and cleaned.oil == 100 and cleaned.rust == 10 and not cleaned.salts and cleaned.rounds == 0)
check("a fully dirty gun looks new again after a full clean", Care.look(after("clean", { dirt = 100, oil = 0 })) == Care.LOOK_A)
local half = after("makeshift", { dirt = 80, oil = 0, rust = 30 })
check("makeshift does half of it", half.dirt == 40 and half.oil == 50 and half.rust == 5)
local scrubbed = after("rust", { rust = 70, parts = 60 })
check("taking off rust costs 3 parts", scrubbed.rust == 0 and scrubbed.parts == 57)
check("springs add 30 but never past 80, and never lower a gun",
    after("springs", { parts = 40 }).parts == 70 and after("springs", { parts = 65 }).parts == 80 and after("springs", { parts = 90 }).parts == 90)
check("an M9 takes 15 minutes to clean, 10 from Maintenance 4",
    Jobs.minutes(Jobs.byId.clean, M9, 0) == 15 and math.abs(Jobs.minutes(Jobs.byId.clean, M9, 4) - 10) < 1e-9)
check("a clean gun asks for no work", not Jobs.byId.clean.worth(Care.new()) and not Jobs.byId.wipe.worth(Care.new()))

local function inventoryWith(stock)
    return { getAllTypeRecurse = function(_, fullType)
        local found = stock[fullType] or {}
        return { size = function() return #found end, get = function(_, i) return found[i + 1] end }
    end }
end
local function drainable(uses) return { getCurrentUses = function() return uses end } end
local emptyOil, fullOil, rag = drainable(0), drainable(40), {}
local items = Jobs.gather(Jobs.byId.wipe, inventoryWith({ ["Base.RippedSheets"] = { rag }, ["RVFGuns.GunOil"] = { emptyOil, fullOil } }))
check("an empty bottle is passed over", items and items[1] == rag and items[2] == fullOil)
local none, missing = Jobs.gather(Jobs.byId.wipe, inventoryWith({ ["Base.RippedSheets"] = { rag } }))
check("it names what is missing", none == nil and missing[1] == "RVFGuns.GunOil")

local function pistol(parts, change)
    local item = { equipped = false, favorite = false, slot = -1, clip = false }
    for key, value in pairs(change or {}) do item[key] = value end
    function item:getFullType() return "Base.Pistol" end
    function item:hasModData() return true end
    function item:getModData() return { RVFGuns = { parts = parts } } end
    function item:isEquipped() return self.equipped end
    function item:isFavorite() return self.favorite end
    function item:getAttachedSlot() return self.slot end
    function item:isContainsClip() return self.clip end
    function item:isRoundChambered() return false end
    function item:getCurrentAmmoCount() return 0 end
    function item:getAllWeaponParts()
        return { isEmpty = function() return not self.scope end }
    end
    return item
end
local worn, good, better = pistol(30), pistol(60), pistol(90)
local function donorFor(jobId, ...)
    local found = Jobs.gather(Jobs.byId[jobId], inventoryWith({ ["Base.Pistol"] = { ... } }), worn)
    return found and found[1]
end
check("a barrel swap takes the best spare", donorFor("barrel", worn, good, better) == better)
check("never the gun itself, nor one in hand, on the belt, favourite or loaded",
    not donorFor("barrel", worn, pistol(90, { equipped = true }), pistol(90, { slot = 2 }), pistol(90, { favorite = true }), pistol(90, { clip = true })))
check("nor one with a sight still on it", not donorFor("barrel", worn, pistol(90, { scope = true })))
check("a spare with worse parts is no use for a barrel but gives springs",
    not donorFor("barrel", worn, pistol(20)) and donorFor("springs", worn, pistol(20)) ~= nil)
local swapped = Care.new()
swapped.parts = 30
Jobs.byId.barrel.finish(swapped, 90)
check("the gun gets the spare's parts", swapped.parts == 90)
local blued = after("refinish", { parts = 30, rust = 60 })
check("a refinish looks as issued without mending the parts", Care.look(blued) == Care.LOOK_A and blued.parts == 30)
blued.parts = blued.parts - 31
check("and wears off again", Care.look(blued) == Care.LOOK_B)
local knows = false
local reader = { getPerkLevel = function() return 6 end, isRecipeActuallyKnown = function(_, name) return knows and name == M9.manual end }
Perks = {}
local before = Jobs.skill(reader, M9)
knows = true
check("having read its manual counts as two levels", before == 6 and Jobs.skill(reader, M9) == 8)

local function isWorth(jobId, parts) return Jobs.isWorth(Jobs.byId[jobId], pistol(parts)) end
check("springs are worth it on a worn gun, not on one that just had them", isWorth("springs", 60) and not isWorth("springs", 80))

local texts = io.open(LUA .. "shared/Translate/EN/IG_UI.json"):read("*a")
local untold = 0
for _, job in ipairs(Jobs.list) do
    if not texts:find('"IGUI_RVFGuns_Job_' .. job.id .. '"', 1, true) then untold = untold + 1 end
end
check("every job has a name in English", untold == 0)

print(failed == 0 and "RVF Guns jobs: all passed" or ("RVF Guns jobs: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
