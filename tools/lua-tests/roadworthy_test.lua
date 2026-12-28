local G = dofile("tools/lua-tests/game.lua")

local ROOT = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
local gameRequire = require
function require(name)
    if not name:find("^RVFRoadworthy") then return gameRequire(name) end
    if loaded[name] then return end
    loaded[name] = true
    local shared = io.open(ROOT .. "shared/" .. name .. ".lua")
    if shared then shared:close() end
    dofile(ROOT .. (shared and "shared/" or "client/") .. name .. ".lua")
end

SandboxVars = { RVFRoadworthy = {} }
local clock = { hours = 1000, ms = 1000000 }
local luck = 0.5
function ZombRandFloat(low, high) return low + (high - low) * luck end
function getGameTime()
    return { getWorldAgeHours = function() return clock.hours end, getMinutesPerDay = function() return 90 end,
        getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return clock.day or 9 end }
end
function getTimestampMs() return clock.ms end
function getClimateManager() return { getTemperature = function() return 10 end, isRaining = function() return clock.rain == true end,
        getRainIntensity = function() return 1 end } end
function getText(key, ...) return table.concat({ key, ... }, " ") end
function getItemNameFromFullType(item) return item end
function sendRemoveItemFromContainer() end
G.xp = {}
function addXp(_, skill, amount) G.xp[skill] = (G.xp[skill] or 0) + amount end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance" }
Metabolics = {}
HaloTextHelper = { addText = function(_, text) G.told = text end }
ISBaseTimedAction = {}
function ISBaseTimedAction:derive() local c = setmetatable({}, { __index = self }) return c end
function ISBaseTimedAction.new(class, character) return setmetatable({ character = character }, { __index = class }) end
function ISBaseTimedAction.stop() end

local brakes = {}
function RVFRW_setBrakes(vehicle, pedal, springs, towed) brakes[vehicle] = { pedal = pedal, springs = springs, towed = towed } end
function RVFRW_onThrottle(vehicle) return vehicle.gas == true end
function RVFRW_brakesVersion() return "test" end

local byId = {}
function getVehicleById(id) return byId[id] end

local function vehicle(script, id)
    local v = G.vehicle({ script = "Base." .. script })
    v.id, v.speed, v.rpm, v.sounds, v.power, v.loud, v.stalls = id, 0, 700, {}, 1000, 30, 0
    byId[id] = v
    local s = v:getScript()
    function s:getName() return script end
    function v:getId() return self.id end
    function v:isEngineRunning() return self.engine == true end
    function v:getEngineSpeed() return self.rpm end
    function v:getCurrentSpeedKmHour() return self.speed end
    function v:getDriver() return self.driver end
    function v:isDriver(p) return self.driver == p end
    function v:getStoplightsOn() return self.lights == true end
    function v:getVehicleTowedBy() return self.towedBy end
    function v:getBatteryCharge() return 1 end
    function v:playSound(name) self.sounds[#self.sounds + 1] = name end
    function v:getEmitter()
        return {
            playSound = function(_, name) v:playSound(name) return #v.sounds end,
            stopSound = function(_, sound) v.stopped = v.sounds[assert(sound, "a sound stops by its number")] end,
        }
    end
    function v:getSquare() return {} end
    function v:getEnginePower() return self.power end
    function v:getEngineLoudness() return self.loud end
    function v:getEngineQuality() return 80 end
    function v:setEngineFeature(_, loudness, power) self.loud, self.power = math.floor(loudness * 0.37037036), math.floor(power) end
    function v:engineDoStalling() self.engine, self.stalls = false, self.stalls + 1 end
    function v:transmitPartCondition(part) self.told = part end
    return v
end

require "RVFRoadworthy_Client"
dofile(ROOT .. "server/RVFRoadworthy_Server.lua")
RVFRW.Shop.around = function() return { items = {} } end
local R = RVFRW
local Air, State = R.Air, R.State

local names = { SemiTruckBox = "semi", W900_Container = "semi", TRV_TourCoach = "coach", ATASchoolBus = "bus", ["87fordB700school"] = "bus",
    ["78amgeneralM35A2"] = "armytruck", SemiTrailerVan = "semitrailer", TrailerTSMega = "semitrailer", TrailerHomeExplorer = "camper",
    Trailer87Scamp13 = "camper", TrailerKI5livestock = "bigtrailer", ["86bounder"] = "motorhome" }
local wrong = {}
for name, kind in pairs(names) do
    if R.kindOfName(name, false) ~= kind then wrong[#wrong + 1] = name end
end
G.same(table.concat(wrong, " "), "", "each kind of vehicle is recognised by its name")
G.same(R.kindOfName("90pierceArrow", true), "truck", "a truck with an air brake part has air brakes")
G.same(R.kindOfName("83amgeneralM923Burnt", true), nil, "a burnt wreck needs no service")
G.same(R.kindOfName("CarNormal", false), nil, "a car has no air brakes")

for id, service in pairs(R.SERVICES) do
    if not service.source or not service.hours or not service.place then G.check(false, id .. " says where its figures come from") end
    for kind in pairs(service.on) do
        if not R.KINDS[kind] or not R.FOUND_MILES[kind] then G.check(false, id .. " names a kind we know: " .. kind) end
    end
end

local tank = { front = 0, rear = 0 }
local running = { running = true, revs = 1, compressor = 1, dryer = 1 }
local minutes = 0
while math.min(tank.front, tank.rear) < 100 and minutes < 60 do Air.step(tank, 0.25, running) minutes = minutes + 0.25 end
G.check(minutes >= 3 and minutes <= 6, "empty tanks reach 100 psi in " .. minutes .. " minutes at working speed")
for _ = 1, 40 do Air.step(tank, 0.25, running) end
G.check(tank.front <= 125 and tank.pumping == false, "the compressor stops at 125 psi")
Air.step(tank, 10 * 60, { running = false })
G.check(tank.front > 100, "sound tanks keep their air over a night: " .. math.floor(tank.front) .. " psi")
tank.leakFront = 5
Air.step(tank, 60, { running = false })
G.check(tank.front < 20 and tank.rear > 100, "a split hose empties its own circuit only")
local function stops(water)
    local full, count = { front = 125, rear = 125, water = water }, 0
    while full.front > 60 do Air.press(full) count = count + 1 end
    return count
end
G.check(stops(0) >= 20 and stops(1) <= stops(0) / 2 + 1, "tanks full of water give half the stops: " .. stops(1) .. " of " .. stops(0))

G.same(Air.springs(60), 0, "spring brakes are off at 60 psi")
G.same(Air.springs(20), 1, "and fully on at 20")
local popped = { front = 29, rear = 120, parked = false }
G.check(Air.valve(popped) and popped.parked, "the parking valve pops by itself when one circuit runs low")

local truck, trailer = { front = 120, rear = 120, parked = false }, { rear = 0 }
Air.step(truck, 1, running, trailer)
G.check(trailer.rear > 40 and truck.rear < 120, "a coupled trailer fills from the truck: " .. math.floor(trailer.rear) .. " psi")
truck.parked = true
local before = trailer.rear
Air.step(truck, 1, running, trailer)
G.same(trailer.rear, before, "with the parking brake set the trailer gets no air")

local semi, box = vehicle("SemiTruckBox", 1), vehicle("SemiTrailerVan", 2)
local driver = G.player({ username = "a" })
driver.vehicle = nil
function driver:getVehicle() return self.vehicle end
function driver:DistToProper() return self.away or 3 end
function driver:isLocalPlayer() return true end
function driver:getPerkLevel() return self.level or 0 end
function driver:getDescriptor() return { getForename = function() return "Dee" end } end
local read = {}
function driver:isRecipeActuallyKnown(name) return read[name] == true end
G.players[1] = driver

local function tick(seconds)
    for _ = 1, seconds * 4 do
        clock.ms = clock.ms + 250
        clock.hours = clock.hours + 0.25 / 225
        G.fire("OnTick")
    end
end

driver.vehicle, semi.driver = semi, driver
G.fire("OnEnterVehicle", driver)
G.check(brakes[semi] and brakes[semi].springs == 1, "a found semi stands on its spring brakes")
G.same(R.readings(semi).lowAir, true, "and its low air lamp is on")
semi.engine, semi.rpm, semi.gas = true, 1800, true
tick(2)
G.check(brakes[semi].springs == 1 and tostring(G.told):find("BuildAir") ~= nil, "it can't drive off without air, and says so")
G.check(semi.sounds[1] == "RVFLowAirBuzzer", "the buzzer sounds")
tick(25)
G.same(brakes[semi].springs, 0, "the brakes let go when the driver presses the gas with air in the tanks")
G.same(semi.stopped, "RVFLowAirBuzzer", "the buzzer stops")
G.same(R.readings(semi).parked, false, "the parking lamp is off")
G.check(#R.readings(semi).codes > 0 and R.readings(semi).codes[1].active == false, "the low air of the start is a stored code")

semi.towing, box.towedBy = box, semi
tick(40)
local full = R.readings(semi)
local driving = R.driving(semi)
G.check(driving.pedal > 0.9 and driving.springs == 0 and driving.towed == 0, "a mod that drives the truck reads good brakes and free springs: " .. driving.pedal)
G.check(full.trailer and full.trailer > 90, "the trailer's tank fills: " .. tostring(full.trailer) .. " psi")
G.check(brakes[box] and brakes[box].springs == 0 and brakes[box].towed > 0.3, "the trailer brakes with the truck")

local state = State.of(semi)
state.leakFront, state.leakRear = nil, nil
local air = state.rear
semi.lights = true
tick(0.25)
G.check(state.rear < air - 2, "a press of the pedal uses air")
semi.lights = false

state.leakFront = 10
semi.engine, semi.gas = false, false
tick(120)
G.check(state.parked and brakes[semi].springs == 1, "with a split hose and the engine off the spring brakes lock")
G.check(brakes[box].springs == 1 and brakes[box].towed == 0, "and so do the trailer's")

local pickup = vehicle("PickUpTruck", 3)
box.towedBy, semi.towing, pickup.towing, pickup.driver = pickup, nil, box, driver
driver.vehicle = pickup
tick(12)
G.same(brakes[box].springs, 1, "a pickup has no air to release a semi trailer with")
State.finish(State.of(box), "cage", clock.hours)
tick(2)
G.same(brakes[box].springs, 0, "with the springs wound back it can be towed")
G.same(brakes[box].towed, 0, "but it doesn't brake")

local camper = vehicle("TrailerHomeExplorer", 4)
box.towedBy, pickup.towing, camper.towedBy = nil, camper, pickup
tick(2)
G.check(brakes[camper].towed > 0.3 and brakes[camper].springs == 0, "a camper's electric brakes work behind any vehicle")

local s = State.of(box)
s.miles, s.done.brakeAdjust, s.lining = 100000, { miles = 100000, engineHours = 0, at = clock.hours }, 0
G.same(State.word(State.used(s, "brakeAdjust", clock.hours)), nil, "fresh brakes are not due")
local best = State.brakeHealth(s, clock.hours)
State.drive(s, 15000, clock.hours)
G.same(State.word(State.used(s, "brakeAdjust", clock.hours)), "due", "the adjustment is due after 15,000 miles")
State.drive(s, 15000, clock.hours)
local slack = State.brakeHealth(s, clock.hours)
G.check(math.abs(best / slack - 1.75) < 0.06, "at twice the interval stopping takes about 75 percent more road")
G.check(s.lining > 0.09 and s.lining < 0.16, "linings wear over 300,000 miles, faster when neglected: " .. s.lining)

driver.vehicle = nil
local job = RVFRWJob.new(RVFRWJob, driver, box, "brakeAdjust")
G.same(job.maxTime, 1.5 * 225 * 50, "a beginner needs 1.5 shop hours for the adjustment, 5.6 minutes on a 90 minute day")
driver.level = 10
G.same(RVFRWJob.new(RVFRWJob, driver, box, "brakeAdjust").maxTime, 0.5 * 225 * 50, "an expert half an hour")
job:serverStart()
job.action = { getJobDelta = function() return 0.5 end }
job:serverStop()
G.same(s.work.brakeAdjust, 0.5, "stopping halfway keeps the work done so far")
function driver.inventory:getUsesTypeRecurse() return 20 end
function driver.inventory:getItemCountRecurse() return 5 end
function driver.inventory:getFirstTypeRecurse() return nil end
G.check(job:complete(), "the job completes")
G.same(State.used(s, "brakeAdjust", clock.hours), 0, "the service counts from now")
G.same(s.work.brakeAdjust, nil, "and no half-done work is left")
G.same(G.xp.Mechanics, 6, "it teaches mechanics")
G.same(job:complete(), true, "a job that is never faulty can be done again")
G.same(G.xp.Mechanics, 6, "but work that nothing asked for teaches nothing")
s.caged = nil
for _ = 1, 3 do
    RVFRWJob.new(RVFRWJob, driver, box, "cage"):complete()
    s.caged = nil
end
G.same(G.xp.Mechanics, 6 + R.SERVICES.cage.xp, "a job of choice teaches once a day")
local wasUses, wasCount = driver.inventory.getUsesTypeRecurse, driver.inventory.getItemCountRecurse
function driver.inventory:getUsesTypeRecurse() return 0 end
function driver.inventory:getItemCountRecurse() return 0 end
G.same(RVFRWJob.new(RVFRWJob, driver, box, "legs"):complete(), false, "a job doesn't finish when its grease is gone")
driver.inventory.getUsesTypeRecurse, driver.inventory.getItemCountRecurse = wasUses, wasCount
driver.away = 5000
G.same(RVFRWJob.new(RVFRWJob, driver, box, "legs"):complete(), false, "nor when the trailer has been driven off")
driver.away = nil
G.same(RVFRWJob.new(RVFRWJob, driver, box, "airLines"):complete(), false, "a sound hose is not replaced")

s.hotHub = true
box.towedBy = semi
local semiState = State.of(semi)
semiState.front, semiState.rear, semiState.parked, s.rear, s.caged = 120, 120, false, 120, nil
G.same(State.brakes(s, clock.hours, semiState).springs, R.HOT_HUB_DRAG, "a failed bearing drags behind the truck")
G.check(RVFRWJob.new(RVFRWJob, driver, box, "hub"):complete(), "it can be replaced")
G.same(State.brakes(s, clock.hours, semiState).springs, 0, "and then rolls freely")
box.towedBy = nil

local seed = 0.5
local function failsAfter(serviced)
    local miles = 0
    s.hotHub = nil
    while not s.hotHub and miles < 5000000 do
        s.done.bearings = { miles = serviced and s.miles or s.miles - 200000, engineHours = 0, at = clock.hours }
        s.done.hubOil = { miles = s.miles, engineHours = 0, at = clock.hours }
        State.drive(s, 500, clock.hours)
        miles = miles + 500
        seed = (seed * 16807 + 0.12345) % 1
        luck = seed
    end
    luck = 0.5
    return miles
end
local cared, late = 0, 0
for _ = 1, 40 do cared, late = cared + failsAfter(true) / 40, late + failsAfter(false) / 40 end
G.check(cared > 200000 and late < 20000, "bearings last with care and fail without: " .. cared .. " and " .. late .. " miles")
s.hotHub = nil

local bed = State.of(camper)
bed.done.magnets = { miles = bed.miles, engineHours = 0, at = clock.hours }
local good = State.brakes(bed, clock.hours, false).towed
bed.done.magnets.at = clock.hours - 24 * 360
G.check(math.abs(State.brakes(bed, clock.hours, false).towed / good - 0.4) < 0.01, "neglected magnets cost 60 percent of a camper's braking")

local wet = { wetness = 0, getWetness = function(self) return self.wetness end, setWetness = function(self, v) self.wetness = v end,
    syncItemFields = function(self) self.synced = true end }
function instanceof() return true end
local shirts = { getItems = function() return { size = function() return 1 end, get = function() return wet end } end }
function camper:getPartCount() return 1 end
function camper:getPartByIndex() return { getId = function() return "Bed" end, getInventoryItem = function() end, getItemContainer = function() return shirts end } end
clock.rain, bed.done.roof = true, { miles = 0, engineHours = 0, at = clock.hours }
bed.at = clock.hours - 1
R.Server.step(camper)
G.same(wet.wetness, 0, "a sound roof keeps the clothes in a camper dry")
bed.done.roof.at, bed.at = clock.hours - 24 * 800, clock.hours - 1
R.Server.step(camper)
G.check(wet.wetness > 8 and wet.wetness < 9 and wet.synced, "an old one lets the rain in, soaked after twelve hours")
G.same(RVFRWJob.new(RVFRWJob, driver, camper, "roof"):isValid(), false, "nobody seals a wet roof")
wet.wetness, bed.done.roof.at, bed.at = 0, clock.hours - 24 * 365 * 1.1, clock.hours - 1
R.Server.step(camper)
G.check(wet.wetness > 0.7 and wet.wetness < 1, "a roof just past its time only drips: " .. wet.wetness)
wet.wetness, bed.done.roof.at, bed.at = 0, clock.hours - 24 * 800, clock.hours - 1
local cell = getCell
function getCell() return { getVehicles = function() return { iterator = function()
    local left = { camper }
    return { hasNext = function() return #left > 0 end, next = function() return table.remove(left) end }
end } end } end
G.fire("EveryOneMinute")
getCell = cell
G.check(wet.wetness > 8, "rain also gets into a camper that nobody drives")
clock.rain = false

semi.springs = { condition = 80, getCondition = function(self) return self.condition end, setCondition = function(self, v) self.condition = v end,
    getInventoryItem = function() return {} end }
function semi:getPartById(id) return id == "SuspensionFrontLeft" and self.springs or nil end
function semi:transmitPartCondition(part) self.told = part end
semiState.done.chassis = { miles = semiState.miles - 30000, engineHours = 0, at = clock.hours }
State.drive(semiState, 1000, clock.hours)
R.Server.step(semi)
G.check(semi.springs.condition == 78 and semi.told == semi.springs, "dry joints cost the suspension a point every 500 miles")
semiState.done.dryer = { miles = 0, engineHours = 0, at = clock.hours - 24 * 3000 }
G.same(State.late(semiState, "dryer", clock.hours), 1, "a cartridge long past its time dries nothing")

local tube = { uses = 4, UseAndSync = function(self) self.uses = self.uses - 1 end }
function driver.inventory:getFirstTypeRecurse(type) return type == "RVFRoadworthy.GreaseTube" and tube or nil end
driver.level = 4
R.Jobs.useItems(driver, "chassis", "semi")
G.same(tube.uses, 2, "greasing the truck takes half a tube")
R.Jobs.useItems(driver, "bearings", "semitrailer")
G.same(tube.uses, 2, "a semi trailer's bearings run in oil, not grease")

driver.level, tube.uses = 8, 4
R.Jobs.useItems(driver, "chassis", "semi")
G.same(tube.uses, 3, "a careful hand spills nothing and needs half")
s.done.legs = { miles = 0, engineHours = 0, at = clock.hours - 24 * 400 }
RVFRWJob.new(RVFRWJob, driver, box, "legs"):complete()
G.check(math.abs(State.used(s, "legs", clock.hours + 24 * 180) - 0.8) < 0.001, "and its work lasts a quarter longer")

local Log = R.Log
local wrongDates = 0
for number = Log.dayNumber(1992, 2, 1), Log.dayNumber(1997, 1, 1) do
    local year, month, day = Log.date(number)
    if Log.dayNumber(year, month, day) ~= number or month < 1 or month > 12 or day < 1 or day > 31 then wrongDates = wrongDates + 1 end
end
G.same(wrongDates, 0, "every date survives being stored as a number")
G.same(Log.short(Log.dayNumber(1996, 2, 28) + 2), "3/01/96", "leap years count")
G.same(Log.dayNumber(1994, 1, 1) - Log.dayNumber(1993, 7, 9), 176, "July 9 is 176 days before the new year")

local last = s.log[#s.log]
G.same(last.id .. " " .. last.by .. " " .. Log.short(last.day), "legs Dee 7/09/93", "finished work writes itself into the log")
G.same(last.parts[1][1] .. " " .. last.parts[1][2], "RVFRoadworthy.GreaseTube 0", "with what it took, 0 for part of a tube")
G.same(R.Client.log(driver, box)[#s.log].id, "legs", "and the player can read it")
clock.ms = clock.ms + 10000
RVFRWJob.new(RVFRWJob, driver, box, "hubOil"):complete()
G.same(R.Client.log(driver, box)[#s.log].id, "hubOil", "a new line is fetched")
for _ = 1, 100 do Log.write(s, "hubOil", "Dee") end
G.same(#s.log, R.LOG_LINES, "old lines go when the log is full")

local old = State.of(vehicle("SemiTrailerVan", 77))
G.check(old.log and #old.log >= 4 and old.log[1].by:match("^%u%.%u%.$"), "a found trailer has its last owner's log")
local late = 0
for i, line in ipairs(old.log) do
    if line.day > Log.today() - math.floor(clock.hours / 24) or i > 1 and line.day < old.log[i - 1].day or line.miles > old.miles then late = late + 1 end
end
G.same(late, 0, "in order, and nothing written after the world ended")
luck = 0.99
local early = 0
for id, done in pairs(State.of(vehicle("SemiTruck", 79)).done) do
    if done.miles < 0 or (done.engineHours or 0) < 0 then early = early + 1 end
end
G.same(early, 0, "nothing was done before the first mile")
luck = 0.7
G.same(State.of(vehicle("SemiTrailerVan", 78)).log, nil, "not every owner kept one")
luck = 0.5

driver.level = 3
G.check(R.Jobs.untaught(driver, "linings", "semi"), "brake linings need the manual")
G.check(not R.Jobs.untaught(driver, "brakeAdjust", "semi"), "everyday work doesn't")
read[R.MANUALS.airBrakes] = true
G.check(not R.Jobs.untaught(driver, "linings", "semitrailer"), "reading it is enough")
G.check(R.Jobs.untaught(driver, "linings", "camper"), "electric trailer brakes are in the trailer manual")
driver.level, read = 8, {}
G.check(not R.Jobs.untaught(driver, "linings", "semi"), "and level 8 knows it by heart")

Fluid = { Bleach = "Bleach" }
local function bottle(litres)
    local self = { amount = litres, syncItemFields = function() end }
    function self:getFluidContainer() return self end
    function self:contains(fluid) return fluid == "Bleach" and self.amount > 0 end
    function self:getAmount() return self.amount end
    function self:adjustAmount(to) self.amount = to end
    return self
end

driver.level = 0
local coach = vehicle("TRV_TourCoach", 90)
local shell = { modData = { water = 300 }, getModData = function(self) return self.modData end, getItemContainer = function() end }
function coach:getPartById(id) return id == "TRV_Shell" and shell or nil end
local rooms = State.of(coach)
G.check(rooms.waste > 0 and rooms.waste < R.WASTE_TANK, "a found coach has something in its waste tank")
for id in pairs(rooms.done) do rooms.done[id].at = clock.hours end
rooms.waste, rooms.at = 0, clock.hours
G.vehicles = { coach, box }
G.fire("EveryOneMinute")
shell.modData.water = 120
G.fire("EveryOneMinute")
G.same(rooms.waste, 180, "what leaves the fresh water tank of a parked coach ends up in the waste tank")
shell.modData.water = 400
G.fire("EveryOneMinute")
G.same(rooms.waste, 180, "filling up adds nothing")
local house = R.house(coach)
G.same(house.climateDraw .. " " .. house.chargeRate .. " " .. tostring(house.tainted) .. " " .. tostring(house.wasteFull), "1 1 false false", "a cared for coach has nothing wrong")
G.same(State.word(State.used(rooms, "waste", clock.hours)), nil, "less than half a tank is no work yet")
shell.modData.water = 280
G.fire("EveryOneMinute")
G.same(State.word(State.used(rooms, "waste", clock.hours)), "due", "from three quarters it should be emptied")
shell.modData.water = 100
G.fire("EveryOneMinute")
G.check(rooms.waste == R.WASTE_TANK and R.house(coach).wasteFull, "and it cannot take more than it holds")
RVFRWJob.new(RVFRWJob, driver, coach, "waste"):complete()
G.check(rooms.waste == 0 and not R.house(coach).wasteFull, "emptied, the drains work again")
for _, id in ipairs({ "airFilters", "houseBatteries", "freshTank" }) do rooms.done[id].at = clock.hours - 24 * 400 end
house = R.house(coach)
G.same(house.climateDraw .. " " .. house.chargeRate .. " " .. tostring(house.tainted), "1.15 0.7 true", "neglect costs power, charge and clean water")

local bottles = { bottle(0.3), bottle(0.3) }
function driver.inventory:getAllTypeRecurse(type) return G.list(type == "Base.Bleach" and bottles or {}) end
function driver.inventory:getItemCountRecurse() return 1 end
G.same(#R.Jobs.missing(driver, "freshTank", "coach"), 0, "two bottles of bleach make up one amount")
RVFRWJob.new(RVFRWJob, driver, coach, "freshTank"):complete()
G.check(bottles[1].amount == 0 and math.abs(bottles[2].amount - 0.2) < 0.001, "the first is emptied, then the second is used")
G.same(R.Jobs.missing(driver, "freshTank", "coach")[1], "Base.Bleach", "what is left is not enough for a second time")
G.same(R.house(coach).tainted, true, "nobody drinks the bleach")
clock.hours = clock.hours + 5
G.same(R.house(coach).tainted, false, "after four hours the water is clean")
rooms.done.slideSeals.at = clock.hours - 24 * 400
G.check(State.roofGap(rooms, clock.hours) > 0, "dry slide seals let the rain in as well")
rooms.done.slideSeals, rooms.v = nil, 1
State.of(coach)
G.same(rooms.done.slideSeals.at, clock.hours, "work added by an update counts from that day")
G.same(R.house(box), nil, "a trailer has no rooms")

local function serviced(state)
    for id in pairs(state.done) do state.done[id] = { miles = state.miles, engineHours = state.engineHours, at = clock.hours } end
    state.fuelWater, state.turboWorn, state.engineWear, state.lining, state.airInFuel, state.beltGone, state.splitCoolant = 0, 0, 0, 0, nil, nil, nil
    state.coolantLevel, state.at = 1, clock.hours
end

local Engine = R.Engine
local hauler = vehicle("SemiTruckBox", 80)
local block = { condition = 100, getCondition = function(self) return self.condition end, setCondition = function(self, v) self.condition = v end }
local fuel = { litres = 50, getContainerContentAmount = function(self) return self.litres end, getContainerCapacity = function() return 400 end }
function hauler:getPartById(id) return id == "Engine" and block or id == "GasTank" and fuel or nil end
local rig = State.of(hauler)
local function run(minutes)
    for _ = 1, minutes do
        clock.hours = clock.hours + 1 / 60
        if not hauler.engine then return end
        R.Server.step(hauler)
    end
end
local function codes()
    local list = {}
    for _, code in ipairs(R.readings(hauler).codes) do if code.active then list[#list + 1] = code.pid end end
    return table.concat(list, " ")
end
local function look()
    clock.ms = clock.ms + 10000
    R.Server.changed(hauler)
    return R.Client.of(hauler)
end
driver.x = 0
serviced(rig)
hauler.engine, hauler.rpm = true, 1800
run(60)
local snap = look()
G.same(snap.power .. " " .. State.lampKey(snap.lamps) .. " " .. codes(), "1  ", "a cared for diesel has full power, no lamp and no code")
G.check(math.abs(rig.heat - 190) < 3 and block.condition == 100 and hauler.power == 1000, "and runs at 190 degrees without harm")

rig.done.engineOil.miles, rig.fuelWater = rig.miles - 30000, -9
State.drive(rig, 3000, clock.hours)
run(1)
G.check(block.condition >= 86 and block.condition <= 91, "3,000 miles on oil a whole interval late cost about ten points of engine: " .. block.condition)
G.check(rig.turboWorn > 0.017 and rig.turboWorn < 0.02, "and wear the turbo five times as fast")
hauler.rpm = 700
run(1)
G.check(look().lamps.stop and codes():find("100"), "at idle the thin oil lights the stop lamp with code 100")
local idle = R.readings(hauler).oil
hauler.rpm = 1800
G.check(idle < 12 and R.readings(hauler).oil > idle * 2, "the oil needle follows the engine at once, and old oil holds it down: " .. idle .. " " .. R.readings(hauler).oil)

serviced(rig)
rig.splitCoolant, hauler.rpm = true, 1800
run(4)
G.check(look().lamps.stop and codes():find("111"), "a split hose shows as low coolant before anything breaks")
local whole = block.condition
run(20)
look()
G.check(rig.heat > Engine.DAMAGE and block.condition < whole - 5 and codes():find("110"), "driving on overheats and eats the engine: " .. block.condition)
hauler.engine = false
RVFRWJob.new(RVFRWJob, driver, hauler, "coolantHose"):complete()
G.check(rig.coolantLevel == 1 and State.used(rig, "coolantHose", clock.hours) == nil, "a new hose and fresh coolant end it")

serviced(rig)
rig.beltGone = true
G.same(State.word(State.used(rig, "belts", clock.hours)), "overdue", "a snapped belt is work for now")
RVFRWJob.new(RVFRWJob, driver, hauler, "belts"):complete()
G.same(State.used(rig, "belts", clock.hours), 0, "and new belts count from now")

serviced(rig)
rig.done.fuelFilter.miles = rig.miles - 22500
hauler.engine = true
run(1)
G.check(math.abs(hauler.power - 800) <= 20 and hauler.loud == 30, "a fuel filter half an interval late costs a fifth of the power: " .. hauler.power)
rig.done.fuelFilter.miles = rig.miles
run(1)
G.same(hauler.power, 1000, "a new one gives all of it back")
hauler.power = 700
run(1)
rig.turboWorn = 1
run(1)
G.check(hauler.power > 430 and hauler.power < 460, "a dead turbo takes over a third, also from a power another mod has set: " .. hauler.power)
rig.turboWorn = 0
run(1)
G.same(hauler.power, 700, "and that power comes back after the rebuild")

fuel.litres = 0
run(1)
G.check(rig.airInFuel and hauler.stalls == 1, "a tank run dry stops the engine")
local seat, before = driver.vehicle, hauler.driver
driver.vehicle, hauler.driver, G.told = hauler, driver, nil
look()
G.fire("OnTick")
G.same(G.told, "IGUI_RVFRoadworthy_AirInFuel", "and the driver is told that it needs bleeding")
G.told = nil
G.fire("OnTick")
G.same(G.told, nil, "once")
driver.vehicle, hauler.driver = seat, before
rig.airInFuel, hauler.engine = nil, false
fuel.litres = 100
run(1)
fuel.litres = 0
run(5)
G.same(rig.airInFuel, nil, "a tank emptied while the engine stands lets no air into the pump")
fuel.litres = 100
hauler.engine, hauler.stalls = true, 0
run(1)
G.same(hauler.stalls, 0, "so filled up again it runs")
fuel.litres = 0
run(1)
G.same(rig.airInFuel, true, "only running dry does")
fuel.litres, hauler.engine = 50, true
run(1)
G.check(not hauler.engine and hauler.stalls == 2, "filling up is not enough, there is air in the lines")
RVFRWJob.new(RVFRWJob, driver, hauler, "bleed"):complete()
hauler.engine = true
run(5)
G.check(hauler.engine and State.used(rig, "bleed", clock.hours) == nil, "after bleeding it runs")

State.drive(rig, 1400, clock.hours)
run(1)
G.check(look().lamps.water and State.word(State.used(rig, "fuelWater", clock.hours)) == "soon", "after 1,400 miles the water lamp asks for the separator")
RVFRWJob.new(RVFRWJob, driver, hauler, "fuelWater"):complete()
G.check(not look().lamps.water, "drained, it goes out")

local function goesAfter(field, late)
    local miles = 0
    for _ = 1, 30 do
        serviced(rig)
        rig.done.belts.miles, rig.done.coolant.miles = late and -1e7 or 1e9, late and -1e7 or 1e9
        while not rig[field] and miles < 3e7 do
            Engine.drive(rig, 200, clock.hours)
            miles, seed = miles + 200 / 30, (seed * 16807 + 0.12345) % 1
            luck = seed
        end
    end
    luck = 0.5
    return miles
end
local old = goesAfter("beltGone", true)
G.check(old > 2500 and old < 9000, "belts a whole life too old snap after about 5,000 miles: " .. math.floor(old))
local fresh, tired = goesAfter("splitCoolant", false), goesAfter("splitCoolant", true)
G.check(fresh > 60000 and tired < 25000, "coolant hoses last with fresh coolant: " .. math.floor(fresh) .. " and " .. math.floor(tired) .. " miles")

serviced(rig)
G.check(R.Jobs.needs("engineOil", "semi")[4].count == 10 and R.Jobs.needs("engineOil", "armytruck")[4].count == 5, "a semi takes ten gallons of oil, an army truck five")
G.same(State.of(vehicle("SemiTrailerVan", 81)).fuelWater, nil, "a trailer has no engine to look after")

local function fillTime(late)
    local rigged = vehicle("SemiTruckBox", 92 + late)
    local air = State.of(rigged)
    for id in pairs(air.done) do air.done[id] = { miles = air.miles, engineHours = air.engineHours, at = clock.hours } end
    air.done.compressor.at = clock.hours - 24 * 730 * (1 + late)
    air.front, air.rear, air.leakFront, air.leakRear, air.water = 0, 0, nil, nil, 0
    rigged.engine, rigged.rpm, air.at = true, 1800, clock.hours
    local spent = 0
    while math.min(air.front, air.rear) < 90 and spent < 60 do
        clock.hours, spent = clock.hours + 1 / 240, spent + 0.25
        R.Server.step(rigged)
    end
    return spent
end
local sound, worn = fillTime(0), fillTime(1)
G.check(worn > 2.5 * sound and worn < 3.5 * sound, "a compressor two years overdue fills the tanks in " .. worn .. " minutes instead of " .. sound)

local function hoursToDrain(script, id, late, trailer)
    local rig = vehicle(script, id)
    local state = State.of(rig)
    if state.done.dryer then state.done.dryer.at, state.done.dryer.miles = clock.hours - (late and 24 * 365 * 8 or 0), state.miles end
    state.front, state.rear, state.leakFront, state.leakRear, state.water = 120, 120, nil, nil, 0
    if trailer then trailer.water = 0 end
    local dryer = R.Air.dryer(state, clock.hours)
    for hour = 1, 2000 do
        for _ = 1, 20 do Air.step(state, 3, { running = true, revs = 0.7, compressor = 1, dryer = dryer }, trailer) end
        if State.used(state, "airDrain", clock.hours) >= 1 then return hour, state end
    end
    return 2000, state
end
local pulled = State.of(vehicle("SemiTrailerVan", 191))
local dried, wetTruck = hoursToDrain("SemiTruckBox", 192, false, pulled)
G.check(dried > 200 and dried < 900, "with a good dryer cartridge the tanks ask to be drained after " .. dried .. " engine hours, not every day")
G.check(State.used(pulled, "airDrain", clock.hours) > 0.3, "some of the water ends up in the trailer")
local soaked = hoursToDrain("SemiTruckBox", 193, true)
G.check(soaked < 60, "with a worn out one after " .. soaked .. " hours")
local army = hoursToDrain("78amgeneralM35A2", 194, false)
G.check(army < 60, "an army truck has no dryer: " .. army .. " hours")
clock.hours = clock.hours + 24 * 30
G.check(State.used(pulled, "airDrain", clock.hours) < 1, "a month in the yard puts no water in")
State.finish(wetTruck, "airDrain", clock.hours)
G.same(State.used(wetTruck, "airDrain", clock.hours), 0, "drained, the tanks are dry")
clock.hours = clock.hours - 24 * 30

local motorhome = vehicle("86bounder", 91)
local rv = State.of(motorhome)
rv.done.chassis, rv.done.roof = { miles = rv.miles - 7600, at = clock.hours }, { miles = 0, at = clock.hours - 24 * 366 }
local due = {}
for i, entry in ipairs(State.due(rv, clock.hours)) do due[i] = entry.id end
G.same(table.concat(due, " "), "chassis roof", "a motorhome is greased every 7,500 miles and its roof resealed every year")
G.check(rv.front == nil and State.brakes(rv, clock.hours).pedal == 1 and State.roofGap(rv, clock.hours) > 0, "it brakes as the game has it, and its roof leaks when late")
RVFRWJob.new(RVFRWJob, driver, motorhome, "chassis"):complete()
G.same(rv.log[#rv.log].id .. " " .. #State.due(rv, clock.hours), "chassis 1", "greasing it is written into its log")

local Petrol = R.Petrol
local kinds = {}
for _, name in ipairs({ "CarNormal", "PickUpVan", "91fordRanger", "SUV", "VanSpiffo", "86fordE150", "66pontiacLeMans", "CarNormalBurnt", "49ford8N", "92amgeneralM998", "TrailerCover" }) do
    kinds[#kinds + 1] = tostring(R.petrolKind(name))
end
G.same(table.concat(kinds, " "), "car pickup pickup pickup van van car nil nil nil nil", "cars, pickups and vans are told apart by name; wrecks, tractors and army trucks are left alone")

local function car(script, id)
    local v = vehicle(script, id)
    v.block = { condition = 100, getCondition = function(self) return self.condition end, setCondition = function(self, c) self.condition = c end }
    v.tank = { litres = 40, getContainerContentAmount = function(self) return self.litres end, setContainerContentAmount = function(self, l) self.litres = l end }
    function v:getPartById(part) return part == "Engine" and self.block or part == "GasTank" and self.tank or nil end
    v.engine, v.rpm = true, 1800
    return v, State.of(v)
end
local function petrolRun(v, minutes)
    for _ = 1, minutes do
        clock.hours = clock.hours + 1 / 60
        if not v.engine then return end
        v.tank.litres = v.tank.litres - 0.1
        R.Server.step(v)
    end
end
local function asNew(state)
    serviced(state)
    state.gearWorn, state.timingGone = 0, nil
end
local sedan, own = car("CarNormal", 83)
asNew(own)
petrolRun(sedan, 40)
local healthy = Petrol.lamps(own, clock.hours)
G.check(own.kind == "car" and sedan.power == 1000 and math.abs(own.heat - 190) < 8 and not (healthy.oil or healthy.temp or healthy.check), "a serviced car runs warm, at full power, with dark lamps")
G.check(math.abs(sedan.tank.litres - 36) < 0.01, "and burns no more than the game says")
local list = {}
for _, id in ipairs(R.SERVICE_ORDER) do if State.used(own, id, clock.hours) and not R.SERVICES[id].strip then list[#list + 1] = id end end
G.same(table.concat(list, " "), "engineOil fuelFilter engineAir alternator starter fuelPump ignition waterPump coolant tireRotation batteryTerminals belts gearboxFluid gearbox brakePads", "its list has gasoline work only, and no timing belt where a chain does the job")

own.done.ignition.miles = own.miles - 60000
luck = 0.999
petrolRun(sedan, 10)
G.check(math.abs(sedan.power - 650) <= 2 and math.abs(sedan.tank.litres - 34.7) < 0.05, "old plugs cost a third of the power and burn a third more: " .. sedan.power .. ", " .. sedan.tank.litres)
G.check(Petrol.lamps(own, clock.hours).check and own.codes["44"], "the computer takes the misfire for a lean mixture, code 44")
luck = 0.5
RVFRWJob.new(RVFRWJob, driver, sedan, "ignition"):complete()
petrolRun(sedan, 1)
G.same(sedan.power, 1000, "a tune-up brings it all back")

State.drive(own, 1000, clock.hours)
local slow = own.gearWorn
own.done.gearboxFluid.miles = own.miles - 60000
State.drive(own, 1000, clock.hours)
G.check(math.abs((own.gearWorn - slow) / slow - 5) < 0.2, "burnt fluid wears the gearbox five times as fast")
own.gearWorn = 1
G.check(math.abs(Petrol.power(own, clock.hours) - 0.4) < 0.01, "a worn out one slips and passes on two fifths")
RVFRWJob.new(RVFRWJob, driver, sedan, "gearbox"):complete()
G.same(own.gearWorn, 0, "rebuilt, it holds again")

local swede, belt = car("89volvo200", 84)
asNew(belt)
G.check(belt.timing == "bends" and State.used(belt, "timingBelt", clock.hours) == 0, "a Volvo has a timing belt")
belt.done.timingBelt.miles = belt.miles - 130000
State.drive(belt, 5000, clock.hours)
petrolRun(swede, 1)
G.check(belt.timingGone and not swede.engine and swede.block.condition < 41, "long overdue it snaps: the engine stops and its valves are bent: " .. swede.block.condition)
RVFRWJob.new(RVFRWJob, driver, swede, "timingBelt"):complete()
swede.engine = true
petrolRun(swede, 3)
G.check(swede.engine and not belt.timingGone, "with a new belt it runs")

local function empty(map)
    for _ in pairs(map) do return false end
    return true
end
local old, past = car("66pontiacLeMans", 85)
asNew(past)
past.done.ignition.miles = past.miles - 60000
luck = 0.999
petrolRun(old, 1)
luck = 0.5
G.check(past.noComputer and not Petrol.lamps(past, clock.hours).check and empty(past.codes), "a 1966 car has no computer, so no lamp and no code")
G.same(R.Jobs.needs("engineOil", "car")[3].type .. " " .. R.Jobs.needs("engineOil", "semi")[3].type, "RVFRoadworthy.CarOilFilter RVFRoadworthy.OilFilter", "cars and trucks take their own filters")
G.same(R.Jobs.manual("engineOil", "van") .. " " .. R.Jobs.manual("engineOil", "bus"), "petrol diesel", "and have their own manuals")

local before = R.enginesOurs
function R.enginesOurs() return false end
G.same(R.kindOf(car("CarNormal2", 86)), nil, "a car is none of our business while another mod has the engines")
local quiet = vehicle("SemiTruckBox", 82)
local left = State.of(quiet)
G.check(not left.done.engineOil and left.fuelWater == nil and State.used(left, "engineOil", clock.hours) == nil, "while another mod has the engines, ours has no engine work")
quiet.engine, quiet.power, left.airInFuel = true, 555, true
R.Server.step(quiet)
G.check(quiet.power == 555 and quiet.engine and R.Client.of(hauler), "and touches neither power nor engine")
R.enginesOurs = before
State.of(quiet)
G.same(State.used(left, "engineOil", clock.hours), 0, "once that mod is gone the engine's work counts from that day")

G.server = true
G.sent = {}
function sendServerCommand(player, module, command, args) G.sent[#G.sent + 1] = { player, module, command, args } end
R.Server.command(R.MODULE, "look", driver, { id = 2 })
G.check(#G.sent == 1 and G.sent[1][3] == "snapshot" and G.sent[1][4].snap.kind == "semitrailer", "online, the server answers a look with a snapshot")
driver.x = 500
R.Server.command(R.MODULE, "look", driver, { id = 2 })
G.same(#G.sent, 1, "but not to somebody far away")
R.Server.command(R.MODULE, "release", driver, { id = 999 })
G.finish()
