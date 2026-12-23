local Gun = require("RVFGuns/Gun")
local Care = require("RVFGuns/Care")
local Jobs = require("RVFGuns/Jobs")
require("TimedActions/RVFGunsCareAction")

local function gunAmong(items)
    for _, entry in ipairs(items) do
        local item = instanceof(entry, "InventoryItem") and entry or entry.items[1]
        local info = Gun.info(item)
        if info and not info.singleUse then return item end
    end
end

local function startJob(player, gun, jobId)
    ISInventoryPaneContextMenu.transferIfNeeded(player, gun)
    ISTimedActionQueue.add(RVFGunsCareAction:new(player, gun, jobId))
end

local ROUNDS_BETWEEN_CLEANS = 1200
local COUNTS_ROUNDS_FROM_SKILL = 2

local function describe(care)
    return getText("IGUI_RVFGuns_Condition", math.floor(care.dirt), math.floor(care.oil), math.floor(care.rust), math.ceil(care.parts))
end

local function describeRounds(care)
    local left = ROUNDS_BETWEEN_CLEANS - care.rounds
    return left > 0 and getText("IGUI_RVFGuns_Rounds", care.rounds, left) or getText("IGUI_RVFGuns_RoundsDue", care.rounds)
end

local function whyNot(player, gun, job)
    if Jobs.skill(player, Gun.info(gun)) < job.skill then return getText("IGUI_RVFGuns_NeedSkill", job.skill) end
    local _, missing = Jobs.gather(job, player:getInventory(), gun)
    if missing then
        local spare = getText(missing.better and "IGUI_RVFGuns_BetterSpare" or "IGUI_RVFGuns_Spare", gun:getDisplayName())
        if not missing[1] then return getText("IGUI_RVFGuns_Need", spare) end
        local name = getItemNameFromFullType(missing[1])
        return missing.donor and getText("IGUI_RVFGuns_NeedEither", name, spare) or getText("IGUI_RVFGuns_Need", name)
    end
    return job.onTable and not Jobs.isAtTable(player) and getText("IGUI_RVFGuns_NeedTable")
end

local function addJobs(playerIndex, context, items)
    local gun = gunAmong(items)
    if not gun then return end
    local player = getSpecificPlayer(playerIndex)
    local care = Gun.careOf(gun) or Care.fromOldGun(gun:getCondition(), gun:getConditionMax())
    local submenu = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption(getText("IGUI_RVFGuns_Care")), submenu)
    submenu:addOption(describe(care)).notAvailable = true
    if Jobs.skill(player, Gun.info(gun)) >= COUNTS_ROUNDS_FROM_SKILL then
        submenu:addOption(describeRounds(care)).notAvailable = true
    end
    for _, job in ipairs(Jobs.list) do
        if job.worth(care) then
            local option = submenu:addOption(getText("IGUI_RVFGuns_Job_" .. job.id), player, startJob, gun, job.id)
            local problem = whyNot(player, gun, job)
            if problem then
                option.notAvailable = true
                option.toolTip = ISToolTip:new()
                option.toolTip:initialise()
                option.toolTip:setVisible(false)
                option.toolTip.description = problem
            end
        end
    end
end

Events.OnFillInventoryObjectContextMenu.Add(addJobs)
