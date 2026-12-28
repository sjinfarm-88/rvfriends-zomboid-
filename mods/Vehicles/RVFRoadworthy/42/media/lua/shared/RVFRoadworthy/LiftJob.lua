require "TimedActions/ISBaseTimedAction"
require "RVFRoadworthy/Lift"
require "RVFRoadworthy/Jobs"

local R = RVFRW
local Lift, Jobs = R.Lift, R.Jobs

RVFRWLiftJob = ISBaseTimedAction:derive("RVFRWLiftJob")
local Job = RVFRWLiftJob

function Job:isValid()
    return self.character:getVehicle() == nil and Lift.WORKS[self.work].why(self.character, self.x, self.y, self.z, self.dx, self.dy) == nil
end

function Job:waitToStart()
    self.character:faceLocation(self.x, self.y)
    return self.character:shouldBeTurning()
end

function Job:update()
    self.character:faceLocation(self.x, self.y)
    self.character:setMetabolicTarget(Metabolics.HeavyWork)
end

function Job:start()
    self:setActionAnim("VehicleWorkOnMid")
end

function Job:isUsingTimeout()
    return false
end

function Job:complete()
    local rules = Lift.WORKS[self.work]
    if rules.why(self.character, self.x, self.y, self.z, self.dx, self.dy) then return false end
    rules.run(self.character, self.x, self.y, self.z, self.dx, self.dy)
    print("[RVFRoadworthy] lift " .. self.work)
    addXp(self.character, Perks.Mechanics, 20)
    return true
end

function Job:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end

function Job:new(character, work, x, y, z, dx, dy)
    local o = ISBaseTimedAction.new(self, character)
    o.work, o.x, o.y, o.z, o.dx, o.dy = work, x, y, z, dx, dy
    o.maxTime = math.max(50, Jobs.units(Lift.hours(work, character:getPerkLevel(Perks.Mechanics))))
    return o
end
