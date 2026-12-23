local Gun = require("RVFGuns/Gun")
local Care = require("RVFGuns/Care")
local Jobs = require("RVFGuns/Jobs")
require("TimedActions/RVFGunsCareAction")

local function gunAmong(items)
    for _, entry in ipairs(items) do
        local item = instanceof(entry, "InventoryItem") and entry or entry.items[1]
        if Gun.info(item) then return item end
    end
end

local function startJob(player, gun, jobId)
    ISInventoryPaneContextMenu.transferIfNeeded(player, gun)
    ISTimedActionQueue.add(RVFGunsCareAction:new(player, gun, jobId))
end

local function describe(care)
    return getText("IGUI_RVFGuns_Condition", math.floor(care.dirt), math.floor(care.oil), math.floor(care.rust), math.ceil(care.parts))
end

local function whyNot(player, job)
    if player:getPerkLevel(Perks.Maintenance) < job.skill then
        return getText("IGUI_RVFGuns_NeedSkill", job.skill)
    end
    local _, missing = Jobs.gather(job, player:getInventory())
    return missing and getText("IGUI_RVFGuns_Need", getItemNameFromFullType(missing))
end

local function addJobs(playerIndex, context, items)
    local gun = gunAmong(items)
    if not gun then return end
    local player = getSpecificPlayer(playerIndex)
    local care = Gun.careOf(gun) or Care.fromOldGun(gun:getCondition(), gun:getConditionMax())
    local submenu = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption(getText("IGUI_RVFGuns_Care")), submenu)
    submenu:addOption(describe(care)).notAvailable = true
    for _, job in ipairs(Jobs.list) do
        if job.worth(care) then
            local option = submenu:addOption(getText("IGUI_RVFGuns_Job_" .. job.id), player, startJob, gun, job.id)
            local problem = whyNot(player, job)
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
