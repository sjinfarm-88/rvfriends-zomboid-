require("TimedActions/ISBaseTimedAction")
local Gun = require("RVFGuns/Gun")
local Jobs = require("RVFGuns/Jobs")

RVFGunsCareAction = ISBaseTimedAction:derive("RVFGunsCareAction")

function RVFGunsCareAction:isValid()
    return self.character:getInventory():containsID(self.gun:getID())
        and Jobs.gather(Jobs.byId[self.jobId], self.character:getInventory()) ~= nil
end

function RVFGunsCareAction:start()
    if isClient() then self.gun = self.character:getInventory():getItemById(self.gun:getID()) end
    self.gun:setJobType(getText("IGUI_RVFGuns_Job_" .. self.jobId))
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
    local skill = self.character:getPerkLevel(Perks.Maintenance)
    return Jobs.minutes(Jobs.byId[self.jobId], Gun.info(self.gun), skill) * ticksPerGameMinute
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
