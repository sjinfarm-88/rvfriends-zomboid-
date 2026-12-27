local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")

local Jobs = {}

local FASTER_FROM_SKILL, FASTER_TIME = 4, 2 / 3
local MANUAL_COUNTS_AS = 2
local SPRINGS_ADD, SPRINGS_UP_TO = 30, 80

local function fullClean(care, share)
    care.dirt = care.dirt * (1 - share)
    care.rust = math.max(0, care.rust - 50 * share)
    care.oil = math.max(care.oil, 100 * share)
end

-- needs: each entry is a list of items that will do, and how many uses of a drainable one the job takes. keep = not used up.
-- donor: a second gun of the same model will do as well; the job takes it apart. onTable: needs a table or other flat surface.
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
        needs = { { "RVFGuns.SpringKit", donor = true } },
        worth = function(care) return care.parts < SPRINGS_UP_TO end,
        finish = function(care) care.parts = math.max(care.parts, math.min(SPRINGS_UP_TO, care.parts + SPRINGS_ADD)) end,
    },
    {
        id = "barrel", minutes = 60, skill = 8, onTable = true,
        needs = { { donor = true, better = true } },
        worth = function(care) return care.parts < 90 end,
        finish = function(care, donorParts) care.parts = math.max(care.parts, donorParts) end,
    },
    {
        id = "refinish", minutes = 120, skill = 8, onTable = true,
        needs = { { "RVFGuns.BluingKit" } },
        worth = function(care) return care.rust > 0 or care.parts < (care.finishedAt or 100) - 5 end,
        finish = function(care)
            fullClean(care, 1)
            care.rust, care.finishedAt = 0, care.parts
        end,
    },
}

Jobs.byId = {}
for _, job in ipairs(Jobs.list) do Jobs.byId[job.id] = job end

function Jobs.careOf(gun)
    return Gun.careOf(gun) or Care.fromOldGun(gun:getCondition(), gun:getConditionMax())
end

function Jobs.isWorth(job, gun)
    return job.worth(Jobs.careOf(gun))
end

function Jobs.minutes(job, gun, skill)
    local minutes = type(job.minutes) == "string" and gun[job.minutes] or job.minutes
    return skill >= FASTER_FROM_SKILL and minutes * FASTER_TIME or minutes
end

function Jobs.skill(player, gun)
    local level = player:getPerkLevel(Perks.Maintenance)
    return gun.manual and player:isRecipeActuallyKnown(gun.manual) and level + MANUAL_COUNTS_AS or level
end

function Jobs.partsOf(item)
    return Jobs.careOf(item).parts
end

local function isSpare(item, gun)
    return item ~= gun and not item:isEquipped() and not item:isFavorite() and item:getAttachedSlot() == -1
        and not item:isContainsClip() and not item:isRoundChambered() and item:getCurrentAmmoCount() == 0
        and item:getAllWeaponParts():isEmpty()
end

local function findDonor(inventory, need, gun)
    local found, best, most = inventory:getAllTypeRecurse(gun:getFullType()), nil, need.better and Jobs.partsOf(gun) or -1
    for i = 0, found:size() - 1 do
        local item = found:get(i)
        if isSpare(item, gun) and Jobs.partsOf(item) > most then best, most = item, Jobs.partsOf(item) end
    end
    return best
end

local function findNeed(inventory, need, gun)
    for _, fullType in ipairs(need) do
        local found = inventory:getAllTypeRecurse(fullType)
        for i = 0, found:size() - 1 do
            local item = found:get(i)
            if not need.uses or item:getCurrentUses() >= need.uses then return item end
        end
    end
    return need.donor and findDonor(inventory, need, gun)
end

function Jobs.gather(job, inventory, gun)
    local items = {}
    for i, need in ipairs(job.needs) do
        items[i] = findNeed(inventory, need, gun)
        if not items[i] then return nil, need end
    end
    return items
end

function Jobs.isAtTable(player)
    local square = player:getCurrentSquare()
    if not square then return false end
    for dx = -1, 1 do
        for dy = -1, 1 do
            local near = getCell():getGridSquare(square:getX() + dx, square:getY() + dy, square:getZ())
            local objects = near and near:getObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                if player:canUseAsGenericCraftingSurface(objects:get(i)) then return true end
            end
        end
    end
    return false
end

return Jobs
