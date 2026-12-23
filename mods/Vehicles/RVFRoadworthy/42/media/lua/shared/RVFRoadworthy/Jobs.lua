require "TimedActions/ISBaseTimedAction"
require "RVFRoadworthy/State"

local R = RVFRoadworthy
local State = R.State
local Jobs = {}
R.Jobs = Jobs

RVFRoadworthyJob = ISBaseTimedAction:derive("RVFRoadworthyJob")
local Job = RVFRoadworthyJob

local UNITS_A_SECOND = 50

-- Shop hours on the game's clock: the slow end at level 0, the quick end at level 10
function Jobs.hours(id, level)
    local range = R.SERVICES[id].hours
    return range[2] - (range[2] - range[1]) * math.min(level, 10) / 10
end

function Jobs.units(hours)
    return hours * getGameTime():getMinutesPerDay() / 24 * 60 * UNITS_A_SECOND
end

function Jobs.level(character, id)
    local skill = R.SERVICES[id].skill
    return skill and character:getPerkLevel(Perks[skill]) or 0
end

-- Returns what is still needed as item types; an empty list means the work can start
function Jobs.missing(character, id)
    local service = R.SERVICES[id]
    local bag = character:getInventory()
    local list = {}
    for _, tool in ipairs(service.tools or {}) do
        if not bag:containsTypeRecurse(tool) then list[#list + 1] = "Base." .. tool end
    end
    for _, need in ipairs(service.items or {}) do
        if bag:getItemCountRecurse(need[1]) < need[2] then list[#list + 1] = need[1] end
    end
    return list
end

function Jobs.unskilled(character, id)
    local service = R.SERVICES[id]
    return service.level ~= nil and Jobs.level(character, id) < service.level
end

function Jobs.useItems(character, id)
    local bag = character:getInventory()
    for _, need in ipairs(R.SERVICES[id].items or {}) do
        for _ = 1, need[2] do
            local item = bag:getFirstTypeRecurse(need[1])
            if item then
                local holder = item:getContainer()
                holder:Remove(item)
                sendRemoveItemFromContainer(holder, item)
            end
        end
    end
end

function Job:isValid()
    return self.vehicle ~= nil and self.vehicle:getSquare() ~= nil and self.character:getVehicle() == nil
        and #Jobs.missing(self.character, self.job) == 0
end

function Job:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function Job:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.MediumWork)
end

function Job:start()
    self:setActionAnim(R.SERVICES[self.job].place == "wheel" and "VehicleWorkOnTire" or "VehicleWorkOnMid")
    if not isClient() then self:serverStart() end
end

function Job:stop()
    if not isClient() then self:serverStop() end
    ISBaseTimedAction.stop(self)
end

function Job:serverStart()
    self.began = State.now()
end

function Job:serverStop()
    local state = self.began and State.of(self.vehicle)
    if not state then return end
    State.bank(state, self.job, (State.now() - self.began) / Jobs.hours(self.job, Jobs.level(self.character, self.job)))
    self.began = nil
    R.Server.changed(self.vehicle)
end

function Job:complete()
    local state = State.of(self.vehicle)
    if not state or State.used(state, self.job, State.now()) == nil then return false end
    local service = R.SERVICES[self.job]
    Jobs.useItems(self.character, self.job)
    State.finish(state, self.job, State.now())
    if service.skill then addXp(self.character, Perks[service.skill], service.xp) end
    print("[RVFRoadworthy] " .. service.name .. " on " .. self.vehicle:getScript():getName())
    R.Server.changed(self.vehicle)
    return true
end

function Job:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end

function Job:new(character, vehicle, job, done)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle = vehicle
    o.job = job
    o.done = done or 0
    o.maxTime = math.max(50, Jobs.units(Jobs.hours(job, Jobs.level(character, job)) * (1 - o.done)))
    return o
end
