require "TimedActions/ISBaseTimedAction"
require "RVFRoadworthy/State"
require "RVFRoadworthy/Hoist"
require "RVFRoadworthy/Shop"

local R = RVFRW
local State = R.State
local Jobs = {}
R.Jobs = Jobs

RVFRWJob = ISBaseTimedAction:derive("RVFRWJob")
local Job = RVFRWJob

local UNITS_A_SECOND = 50

function Jobs.hours(id, level)
    local range = R.SERVICES[id].hours
    return range[2] - (range[2] - range[1]) * math.min(level, 10) / 10
end

Jobs.REACH = 12

function Jobs.units(hours)
    return hours * getGameTime():getMinutesPerDay() / 24 * 60 * UNITS_A_SECOND
end

function Jobs.level(character, id)
    local skill = R.SERVICES[id].skill
    return skill and character:getPerkLevel(Perks[skill]) or 0
end

local function fullType(tool)
    return string.find(tool, ".", 1, true) and tool or "Base." .. tool
end

function R.fillOf(service, kind)
    return service.fill and (service.fill[kind] or service.fill[R.KINDS[kind].brakes])
end

function R.wordsFor(id)
    return R.SERVICES[id].words or id
end

function R.own(service, kind, field)
    local own = R.KINDS[kind].petrol and service.petrol
    return own and own[field] or service[field]
end

function Jobs.needs(id, kind)
    local service, list = R.SERVICES[id], {}
    for _, tool in ipairs(service.tools or {}) do list[#list + 1] = { type = fullType(tool), count = 1 } end
    for _, item in ipairs(R.own(service, kind, "items") or {}) do list[#list + 1] = { type = item[1], count = item[2], usedUp = true } end
    local fill = R.fillOf(service, kind)
    if fill then list[#list + 1] = { type = fill[1], count = fill[2], usedUp = true, partly = true } end
    for _, more in ipairs(service.fills or {}) do list[#list + 1] = { type = more[1], count = more[2], usedUp = true, partly = true } end
    local fluid = service.fluid
    if fluid then list[#list + 1] = { type = fluid[1], count = 1, usedUp = true, fluid = Fluid[fluid[2]], litres = fluid[3] } end
    return list
end

local function pour(bag, need, wanted)
    local items, left = bag:getAllTypeRecurse(need.type), wanted
    for i = 0, items:size() - 1 do
        local container = items:get(i):getFluidContainer()
        local here = container and container:contains(need.fluid) and container:getAmount() or 0
        local taken = math.min(here, left)
        if taken > 0 and need.pouring then
            container:adjustAmount(here - taken)
            items:get(i):syncItemFields()
        end
        left = left - taken
    end
    return left <= 0.001
end

local function has(bag, need)
    if need.fluid then return pour(bag, need, need.litres) end
    if need.partly then return bag:getUsesTypeRecurse(need.type) >= need.count end
    return bag:getItemCountRecurse(need.type) >= need.count
end

function Jobs.missing(character, id, kind, vehicle)
    local bag, list = character:getInventory(), {}
    for _, need in ipairs(Jobs.needs(id, kind)) do
        if not has(bag, need) and not (vehicle and not need.usedUp and R.Shop.instead(character, vehicle, id, need.type)) then list[#list + 1] = need.type end
    end
    return list
end

function Jobs.tooWet(id)
    return R.SERVICES[id].dry == true and getClimateManager():isRaining()
end

local function care(character)
    return character:getPerkLevel(Perks.Maintenance)
end

function Jobs.lasts(character)
    return care(character) >= R.CAREFUL.level and R.CAREFUL.lasts or nil
end

function Jobs.unskilled(character, id)
    local service = R.SERVICES[id]
    return service.level ~= nil and Jobs.level(character, id) < service.level
end

function Jobs.manual(id, kind)
    local manual = R.SERVICES[id].manual
    if manual == "diesel" and R.KINDS[kind].petrol then return "petrol" end
    return manual == "airBrakes" and R.KINDS[kind].brakes == "electric" and "trailers" or manual
end

function Jobs.hasRead(character, manual)
    return character:isRecipeActuallyKnown(R.MANUALS[manual])
end

function Jobs.untaught(character, id, kind)
    if not R.SERVICES[id].big or Jobs.level(character, id) >= R.FROM_MEMORY then return false end
    return not Jobs.hasRead(character, Jobs.manual(id, kind))
end

function Jobs.useItems(character, id, kind)
    local bag, thrifty = character:getInventory(), not R.SERVICES[id].exact and care(character) >= R.CAREFUL.thrifty
    local used = {}
    for _, need in ipairs(Jobs.needs(id, kind)) do
        if need.usedUp then used[#used + 1] = { need.type, (need.partly or need.fluid) and 0 or need.count } end
        local count = need.partly and thrifty and math.ceil(need.count / 2) or need.count
        if need.fluid then
            need.pouring = true
            pour(bag, need, need.litres)
        end
        for _ = 1, need.usedUp and not need.fluid and count or 0 do
            local item = R.Salvage.partOf(need.type) and R.Salvage.best(bag, need.type) or bag:getFirstTypeRecurse(need.type)
            if item and need.partly then
                item:UseAndSync()
            elseif item then
                local holder = item:getContainer()
                holder:Remove(item)
                sendRemoveItemFromContainer(holder, item)
            end
        end
    end
    return #used > 0 and used or nil
end

function Jobs.emptyTank(vehicle, state)
    local tank = vehicle:getPartById("GasTank")
    if not tank then return end
    state.diesel = nil
    tank:setContainerContentAmount(0)
    vehicle:transmitPartModData(tank)
end

function Jobs.teaches(state, id, now)
    local service = R.SERVICES[id]
    local chosen = service.offered and not service.pressing
    if not chosen and not State.word(State.used(state, id, now)) then return false end
    local taught = {}
    for other, at in pairs(state.taught or {}) do
        if now - at < 24 then taught[other] = at end
    end
    if taught[id] then return false end
    taught[id], state.taught = now, taught
    return true
end

function Jobs.hoistMissing(vehicle, id)
    if not R.SERVICES[id].hoist then return nil end
    local known = isClient() and R.Client.of(vehicle) or not isClient() and State.of(vehicle)
    return known and R.Hoist.missing(vehicle, R.SERVICES[id], R.Swap.takes(known, id))
end

local function firstName(character)
    return character:getDescriptor():getForename()
end

function Job:isValid()
    return self.vehicle ~= nil and self.vehicle:getSquare() ~= nil and self.character:getVehicle() == nil
        and self.character:DistToProper(self.vehicle) <= Jobs.REACH
        and #Jobs.missing(self.character, self.job, R.kindOf(self.vehicle), self.vehicle) == 0 and not Jobs.tooWet(self.job) and not Jobs.hoistMissing(self.vehicle, self.job)
end

function Job:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function Job:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.MediumWork)
    if not self.noise then return end
    local ms = getTimestampMs()
    if ms < (self.nextNoise or 0) then return end
    self.nextNoise = ms + self.noise.every
    self.character:playSound(self.noise.sound)
    addSound(self.character, self.character:getX(), self.character:getY(), self.character:getZ(), self.noise.radius, self.noise.radius)
end

function Job:start()
    self.noise = R.Shop.noise(self.character, self.vehicle, self.job)
    self:setActionAnim(R.SERVICES[self.job].anim or R.SERVICES[self.job].place == "wheel" and "VehicleWorkOnTire" or "VehicleWorkOnMid")
    if not isClient() then self:serverStart() end
end

function Job:stop()
    if not isClient() then self:serverStop() end
    ISBaseTimedAction.stop(self)
end

function Job:isUsingTimeout()
    return false
end

function Job:share()
    local clock = self.netAction
    local part = clock and clock:getProgress() or not clock and self.action and self.action:getJobDelta() or 0
    return math.max(0, math.min(1, part)) * (1 - self.done)
end

local crews = {}

local function crewOf(job)
    local key = job.vehicle:getId() .. job.job
    crews[key] = crews[key] or {}
    return crews[key], key
end

local function leave(job)
    local crew, key = crewOf(job)
    for i = #crew, 1, -1 do
        if crew[i] == job then table.remove(crew, i) end
    end
    if #crew == 0 then crews[key] = nil end
    return crew
end

function Job:serverStart()
    local crew = crewOf(self)
    crew[#crew + 1] = self
    if R.Shop.lifts(self.character, self.vehicle, self.job) then R.Lift.raise(self.vehicle) end
end

function Job:serverStop()
    local share = self:share()
    leave(self)
    local state = State.of(self.vehicle)
    if not state or self.helped or share <= 0 then return end
    State.bank(state, self.job, share)
    R.Server.changed(self.vehicle)
end

function Jobs.finishShared()
    if not isServer() then return end
    for _, crew in pairs(crews) do
        local state = State.of(crew[1].vehicle)
        if state then
            local whole = state.work and state.work[crew[1].job] or 0
            for _, job in ipairs(crew) do whole = whole + job:share() end
            if whole >= 1 then
                for _, job in ipairs(crew) do job.netAction:forceComplete() end
            end
        end
    end
end

function Job:complete()
    local others = leave(self)
    local state = State.of(self.vehicle)
    local service = R.SERVICES[self.job]
    if not self.helped then
        if not self:isValid() then return false end
        if not state or State.used(state, self.job, State.now()) == nil then return false end
        local takes = R.Swap.takes(state, self.job)
        local engine = takes and R.Hoist.fetch(self.vehicle, takes)
        if takes and not engine then return false end
        self.teaches = Jobs.teaches(state, self.job, State.now())
        local change = R.Salvage.before(state, self.job, self.character)
        local parts, by = Jobs.useItems(self.character, self.job, state.kind), firstName(self.character)
        State.finish(state, self.job, State.now(), Jobs.lasts(self.character))
        R.Salvage.after(state, change, self.character)
        local old = R.Swap.finish(state, self.vehicle, self.job, Jobs.level(self.character, self.job), engine)
        if old then R.Hoist.pulled(self.vehicle, old) end
        if self.job == "tireRotation" then R.Gear.rotate(self.vehicle) end
        if self.job == "exhaustPatch" then R.Gear.patch(self.vehicle, state, Jobs.level(self.character, self.job)) end
        if self.job == "plugIn" then R.Cold.plugIn(state, self.vehicle) end
        if R.EMPTIES_TANK[R.wordsFor(self.job)] then Jobs.emptyTank(self.vehicle, state) end
        for _, job in ipairs(others) do
            job.helped, job.teaches = true, self.teaches
            by = by .. " + " .. firstName(job.character)
            if job.netAction then job.netAction:forceComplete() end
        end
        if not service.unlogged then R.Log.write(state, self.job, by, parts) end
        print("[RVFRoadworthy] " .. service.name .. " on " .. self.vehicle:getScript():getName())
        R.Server.changed(self.vehicle)
    end
    if service.skill and self.teaches then addXp(self.character, Perks[service.skill], service.xp) end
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
    if vehicle and not isClient() then
        local state = State.of(vehicle)
        o.done = state and state.work and state.work[job] or 0
    end
    local _, saves = R.Shop.helping(character, vehicle, job)
    o.maxTime = math.max(50, Jobs.units(Jobs.hours(job, Jobs.level(character, job)) * (1 - o.done) * (1 - saves)))
    return o
end
