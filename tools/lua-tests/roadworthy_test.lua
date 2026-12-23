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
function RVFRoadworthy_setBrakes(vehicle, pedal, springs, towed) brakes[vehicle] = { pedal = pedal, springs = springs, towed = towed } end
function RVFRoadworthy_onThrottle(vehicle) return vehicle.gas == true end
function RVFRoadworthy_brakesVersion() return "test" end

local byId = {}
function getVehicleById(id) return byId[id] end

local function vehicle(script, id)
    local v = G.vehicle({ script = "Base." .. script })
    v.id, v.speed, v.rpm, v.sounds = id, 0, 700, {}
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
    function v:playSound(name) self.sounds[#self.sounds + 1] = name return #self.sounds end
    function v:stopSound() self.stopped = true end
    function v:getSquare() return {} end
    return v
end

require "RVFRoadworthy_Client"
dofile(ROOT .. "server/RVFRoadworthy_Server.lua")
local R = RVFRoadworthy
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
G.same(R.kindOfName("CarNormal", false), nil, "a car is left alone for now")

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
G.check(semi.stopped == true, "the buzzer stops")
G.same(R.readings(semi).parked, false, "the parking lamp is off")
G.check(#R.readings(semi).codes > 0 and R.readings(semi).codes[1].active == false, "the low air of the start is a stored code")

semi.towing, box.towedBy = box, semi
tick(40)
local full = R.readings(semi)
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

local job = RVFRoadworthyJob.new(RVFRoadworthyJob, driver, box, "brakeAdjust")
G.same(job.maxTime, 1.5 * 225 * 50, "a beginner needs 1.5 shop hours for the adjustment, 5.6 minutes on a 90 minute day")
driver.level = 10
G.same(RVFRoadworthyJob.new(RVFRoadworthyJob, driver, box, "brakeAdjust").maxTime, 0.5 * 225 * 50, "an expert half an hour")
job:serverStart()
job.action = { getJobDelta = function() return 0.5 end }
job:serverStop()
G.same(s.work.brakeAdjust, 0.5, "stopping halfway keeps the work done so far")
function driver.inventory:getUsesTypeRecurse() return 5 end
function driver.inventory:getItemCountRecurse() return 5 end
function driver.inventory:getFirstTypeRecurse() return nil end
G.check(job:complete(), "the job completes")
G.same(State.used(s, "brakeAdjust", clock.hours), 0, "the service counts from now")
G.same(s.work.brakeAdjust, nil, "and no half-done work is left")
G.same(G.xp.Mechanics, 6, "it teaches mechanics")
G.same(job:complete(), true, "a job that is never faulty can be done again")
G.same(RVFRoadworthyJob.new(RVFRoadworthyJob, driver, box, "airLines"):complete(), false, "a sound hose is not replaced")

s.hotHub = true
box.towedBy = semi
local semiState = State.of(semi)
semiState.front, semiState.rear, semiState.parked, s.rear, s.caged = 120, 120, false, 120, nil
G.same(State.brakes(s, clock.hours, semiState).springs, R.HOT_HUB_DRAG, "a failed bearing drags behind the truck")
G.check(RVFRoadworthyJob.new(RVFRoadworthyJob, driver, box, "hub"):complete(), "it can be replaced")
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
function camper:getPartByIndex() return { getItemContainer = function() return shirts end } end
clock.rain, bed.done.roof = true, { miles = 0, engineHours = 0, at = clock.hours }
bed.at = clock.hours - 1
R.Server.step(camper)
G.same(wet.wetness, 0, "a sound roof keeps the clothes in a camper dry")
bed.done.roof.at, bed.at = clock.hours - 24 * 500, clock.hours - 1
R.Server.step(camper)
G.check(wet.wetness > 8 and wet.wetness < 9 and wet.synced, "an old one lets the rain in, soaked after twelve hours")
G.same(RVFRoadworthyJob.new(RVFRoadworthyJob, driver, camper, "roof"):isValid(), false, "nobody seals a wet roof")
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
RVFRoadworthyJob.new(RVFRoadworthyJob, driver, box, "legs"):complete()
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
RVFRoadworthyJob.new(RVFRoadworthyJob, driver, box, "hubOil"):complete()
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
RVFRoadworthyJob.new(RVFRoadworthyJob, driver, coach, "waste"):complete()
G.check(rooms.waste == 0 and not R.house(coach).wasteFull, "emptied, the drains work again")
for _, id in ipairs({ "airFilters", "houseBatteries", "freshTank" }) do rooms.done[id].at = clock.hours - 24 * 400 end
house = R.house(coach)
G.same(house.climateDraw .. " " .. house.chargeRate .. " " .. tostring(house.tainted), "1.15 0.7 true", "neglect costs power, charge and clean water")

local bottles = { bottle(0.3), bottle(0.3) }
function driver.inventory:getAllTypeRecurse(type) return G.list(type == "Base.Bleach" and bottles or {}) end
function driver.inventory:getItemCountRecurse() return 1 end
G.same(#R.Jobs.missing(driver, "freshTank", "coach"), 0, "two bottles of bleach make up one amount")
RVFRoadworthyJob.new(RVFRoadworthyJob, driver, coach, "freshTank"):complete()
G.check(bottles[1].amount == 0 and math.abs(bottles[2].amount - 0.2) < 0.001, "the first is emptied, then the second is used")
G.same(R.Jobs.missing(driver, "freshTank", "coach")[1], "Base.Bleach", "what is left is not enough for a second time")
G.same(R.house(coach).tainted, true, "nobody drinks the bleach")
clock.hours = clock.hours + 5
G.same(R.house(coach).tainted, false, "after four hours the water is clean")
rooms.done.slideSeals.at = clock.hours - 24 * 400
G.same(State.roofLeaks(rooms, clock.hours), true, "dry slide seals let the rain in as well")
rooms.done.slideSeals, rooms.v = nil, 1
State.of(coach)
G.same(rooms.done.slideSeals.at, clock.hours, "work added by an update counts from that day")
G.same(R.house(box), nil, "a trailer has no rooms")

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

local motorhome = vehicle("86bounder", 91)
local rv = State.of(motorhome)
rv.done.chassis, rv.done.roof = { miles = rv.miles - 7600, at = clock.hours }, { miles = 0, at = clock.hours - 24 * 366 }
local due = {}
for i, entry in ipairs(State.due(rv, clock.hours)) do due[i] = entry.id end
G.same(table.concat(due, " "), "chassis roof", "a motorhome is greased every 7,500 miles and its roof resealed every year")
G.check(rv.front == nil and State.brakes(rv, clock.hours).pedal == 1 and State.roofLeaks(rv, clock.hours), "it brakes as the game has it, and its roof leaks when late")
RVFRoadworthyJob.new(RVFRoadworthyJob, driver, motorhome, "chassis"):complete()
G.same(rv.log[#rv.log].id .. " " .. #State.due(rv, clock.hours), "chassis 1", "greasing it is written into its log")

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
