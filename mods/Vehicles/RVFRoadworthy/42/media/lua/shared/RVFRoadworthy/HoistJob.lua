require "TimedActions/ISBaseTimedAction"
require "RVFRoadworthy/Hoist"
require "RVFRoadworthy/Jobs"

-- Work on an engine that is out of its vehicle. The engine is known by its item id and where it stands
local R = RVFRoadworthy
local Hoist, Jobs = R.Hoist, R.Jobs

RVFRoadworthyEngineJob = ISBaseTimedAction:derive("RVFRoadworthyEngineJob")
local Job = RVFRoadworthyEngineJob

function Hoist.hours(work, level)
    local range = Hoist.WORKS[work].hours
    return range[2] - (range[2] - range[1]) * math.min(level, 10) / 10
end

function Job:entry()
    return Hoist.find(self.engine, self.x, self.y, self.z)
end

function Job:isValid()
    local entry, look = self:entry()
    return entry ~= nil and self.character:getVehicle() == nil and Hoist.offers(self.work, entry) and Hoist.why(self.character, self.work, entry, look) == nil
end

function Job:waitToStart()
    self.character:faceLocation(self.x, self.y)
    return self.character:shouldBeTurning()
end

function Job:update()
    self.character:faceLocation(self.x, self.y)
    self.character:setMetabolicTarget(Metabolics.MediumWork)
end

function Job:start()
    self:setActionAnim("VehicleWorkOnMid")
end

function Job:isUsingTimeout()
    return false
end

-- Only a rebuild is long enough to be worth putting down and taking up again
function Job:bank()
    local clock = self.netAction
    local part = clock and clock:getProgress() or not clock and self.action and self.action:getJobDelta() or 0
    local entry = self.work == "rebuild" and part > 0 and self:entry()
    if not entry then return end
    entry.engine.work = math.min(0.99, self.done + part * (1 - self.done))
    Hoist.showAgain(entry)
end

function Job:stop()
    if not isClient() then self:bank() end
    ISBaseTimedAction.stop(self)
end

function Job:serverStop()
    self:bank()
end

function Job:complete()
    local entry, look = self:entry()
    if not entry or not Hoist.offers(self.work, entry) or Hoist.why(self.character, self.work, entry, look) then return false end
    local rules, bag = Hoist.WORKS[self.work], self.character:getInventory()
    for _, item in ipairs(rules.items or {}) do
        for _ = 1, item[2] do
            local used = bag:getFirstTypeRecurse(item[1])
            local holder = used:getContainer()
            holder:Remove(used)
            sendRemoveItemFromContainer(holder, used)
        end
    end
    print("[RVFRoadworthy] " .. self.work .. " " .. entry.engine.id)
    rules.run(entry, look)
    if rules.xp then addXp(self.character, Perks.Mechanics, rules.xp) end
    return true
end

function Job:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end

function Job:new(character, work, engine, x, y, z, done)
    local o = ISBaseTimedAction.new(self, character)
    o.work, o.engine, o.x, o.y, o.z, o.done = work, engine, x, y, z, done or 0
    o.maxTime = math.max(50, Jobs.units(Hoist.hours(work, character:getPerkLevel(Perks.Mechanics)) * (1 - o.done)))
    return o
end
