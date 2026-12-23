local Jobs = {}

local FASTER_FROM_SKILL, FASTER_TIME = 4, 2 / 3
local SPRINGS_ADD, SPRINGS_UP_TO = 30, 80

local function fullClean(care, share)
    care.dirt = care.dirt * (1 - share)
    care.rust = math.max(0, care.rust - 50 * share)
    care.oil = math.max(care.oil, 100 * share)
end

-- needs: each entry is a list of items that will do, and how many uses of a drainable one the job takes. keep = not used up.
Jobs.list = {
    {
        id = "wipe", minutes = 5, skill = 0,
        needs = { { "Base.RippedSheets" }, { "RVFGuns.GunOil", uses = 1 } },
        worth = function(care) return care.dirt >= 1 or care.oil < 95 end,
        finish = function(care) care.dirt, care.oil = math.max(0, care.dirt - 35), 100 end,
    },
    {
        id = "clean", minutes = "cleanMinutes", skill = 0,
        needs = { { "RVFGuns.CleaningKit", uses = 1 } },
        worth = function(care) return care.dirt >= 1 or care.oil < 95 or care.rust > 0 or care.salts end,
        finish = function(care)
            fullClean(care, 1)
            care.salts, care.rounds = false, 0
        end,
    },
    {
        id = "makeshift", minutes = "cleanMinutes", skill = 0,
        needs = { { "Base.Toothbrush", keep = true }, { "Base.RippedSheets" }, { "RVFGuns.GunOil", uses = 2 } },
        worth = function(care) return care.dirt >= 10 end,
        finish = function(care) fullClean(care, 0.5) end,
    },
    {
        id = "rust", minutes = 60, skill = 0,
        needs = { { "Base.SteelWool", uses = 1 }, { "RVFGuns.GunOil", uses = 2 } },
        worth = function(care) return care.rust > 0 end,
        finish = function(care) care.rust, care.parts = 0, math.max(0, care.parts - 3) end,
    },
    {
        id = "springs", minutes = 10, skill = 6,
        needs = { { "RVFGuns.SpringKit" } },
        worth = function(care) return care.parts < SPRINGS_UP_TO end,
        finish = function(care) care.parts = math.max(care.parts, math.min(SPRINGS_UP_TO, care.parts + SPRINGS_ADD)) end,
    },
}

Jobs.byId = {}
for _, job in ipairs(Jobs.list) do Jobs.byId[job.id] = job end

function Jobs.minutes(job, gun, skill)
    local minutes = type(job.minutes) == "string" and gun[job.minutes] or job.minutes
    return skill >= FASTER_FROM_SKILL and minutes * FASTER_TIME or minutes
end

local function findNeed(inventory, need)
    for _, fullType in ipairs(need) do
        local found = inventory:getAllTypeRecurse(fullType)
        for i = 0, found:size() - 1 do
            local item = found:get(i)
            if not need.uses or item:getCurrentUses() >= need.uses then return item end
        end
    end
end

-- Returns the items for the job, and the first need nobody can meet.
function Jobs.gather(job, inventory)
    local items = {}
    for i, need in ipairs(job.needs) do
        items[i] = findNeed(inventory, need)
        if not items[i] then return nil, need[1] end
    end
    return items
end

return Jobs
