local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local Care = dofile(LUA .. "shared/RVFGuns/Care.lua")
local Catalog = dofile(LUA .. "shared/RVFGuns/Catalog.lua")
local Jobs = dofile(LUA .. "shared/RVFGuns/Jobs.lua")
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
check("it names what is missing", none == nil and missing == "RVFGuns.GunOil")

local texts = io.open(LUA .. "shared/Translate/EN/IG_UI.json"):read("*a")
local untold = 0
for _, job in ipairs(Jobs.list) do
    if not texts:find('"IGUI_RVFGuns_Job_' .. job.id .. '"', 1, true) then untold = untold + 1 end
end
check("every job has a name in English", untold == 0)

print(failed == 0 and "RVF Guns jobs: all passed" or ("RVF Guns jobs: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
