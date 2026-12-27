require("TimedActions/ISBaseTimedAction")
local Gun = require("RVFGuns/Gun")
local Jobs = require("RVFGuns/Jobs")

RVFGunsCareAction = ISBaseTimedAction:derive("RVFGunsCareAction")

function RVFGunsCareAction:isValid()
    local job, inventory = Jobs.byId[self.jobId], self.character:getInventory()
    return inventory:containsID(self.gun:getID()) and Jobs.isWorth(job, self.gun) and Jobs.gather(job, inventory, self.gun) ~= nil
        and (not job.onTable or Jobs.isAtTable(self.character))
end

function RVFGunsCareAction:start()
    if isClient() then self.gun = self.character:getInventory():getItemById(self.gun:getID()) end
    self.gun:setJobType(getText("IGUI_RVFGuns_Job_" .. self.jobId))
    RVFGuns.loadBetterLooks(self.gun)
    self:setActionAnim("Craft")
    self:setOverrideHandModels(nil, self.gun)
end

function RVFGunsCareAction:update()
    self.gun:setJobDelta(self:getJobDelta())
end

function RVFGunsCareAction:stop()
    self.gun:setJobDelta(0)
    ISBaseTimedAction.stop(self)
end

function RVFGunsCareAction:perform()
    self.gun:setJobDelta(0)
    ISBaseTimedAction.perform(self)
end

function RVFGunsCareAction:complete()
    RVFGuns.Server.finishJob(self.character, self.gun, self.jobId)
    return true
end

function RVFGunsCareAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    local ticksPerGameMinute = getGameTime():getMinutesPerDay() * 2
    local info = Gun.info(self.gun)
    return Jobs.minutes(Jobs.byId[self.jobId], info, Jobs.skill(self.character, info)) * ticksPerGameMinute
end

function RVFGunsCareAction:new(character, gun, jobId)
    local o = ISBaseTimedAction.new(self, character)
    o.gun = gun
    o.jobId = jobId
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end
