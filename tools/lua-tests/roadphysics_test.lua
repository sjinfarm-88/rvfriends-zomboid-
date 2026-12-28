local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Vehicles/RVFRoadPhysics/42/media/lua/"

function require() end
function isClient() return false end
function instanceof(object, class) return object.class == class end

local function empty(text) return { isEmpty = function() return text == nil end } end

local function newCar(id, script, driver)
    local car = { parts = {}, hurt = {}, animals = nil }
    local function part(name)
        local p = { condition = 100, item = { name = name }, type = empty(name) }
        function p:getInventoryItem() return self.item end
        function p:setInventoryItem(item) self.item = item end
        function p:getItemType() return self.type end
        function p:getCondition() return self.condition end
        function p:damage(points) self.condition = math.max(0, self.condition - points) end
        function p:doInventoryItemStats() self.stats = true end
        car.parts[name] = p
        return p
    end
    for _, name in ipairs({ "Engine", "EngineDoor", "Windshield", "HeadlightLeft", "HeadlightRight", "TruckBed", "TrunkDoor", "SuspensionFrontLeft", "SuspensionFrontRight",
        "BrakeFrontLeft", "BrakeFrontRight", "TireFrontLeft", "TireFrontRight", "DoorFrontLeft", "DoorFrontRight", "WindowFrontLeft", "WindowFrontRight" }) do part(name) end
    function car:getId() return id end
    function car:getScriptName() return script end
    function car:getPartById(name) return self.parts[name] end
    function car:getDriver() return driver end
    function car:getVehicleTowing() return self.towing end
    function car:getX() return 100 end
    function car:getY() return 100 end
    function car:transmitPartItem(p) self.sent = p end
    function car:getAnimals() return self.animals end
    function car:damagePlayers(amount) self.hurt[#self.hurt + 1] = { amount = amount, report = RVFCrash.now } end
    return car
end

local function newPlayer(x, vehicle)
    return { class = "IsoPlayer", getVehicle = function() return vehicle end, isGodMod = function(self) return self.god end, getX = function() return x end, getY = function() return 100 end }
end

SandboxVars = { CarDamageOnImpact = 3, RVFRoadPhysics = { Driving = true, Crashes = true } }
local cars = {}
function getVehicleById(id) return cars[id] end

for _, file in ipairs({ "shared/RVFRoadPhysics/Cars.lua", "shared/RVFRoadPhysics/Figures.lua", "shared/RVFRoadPhysics/Damage.lua", "shared/RVFRoadPhysics/Guards.lua", "shared/RVFRoadPhysics/RVFCrash.lua",
    "server/RVFRoadPhysics/Crashes.lua" }) do dofile(MOD .. file) end
local R = RVFRoadPhysics

local count, missing, broken = 0, 0, 0
for name, kind in pairs(R.cars) do
    count = count + 1
    if not R.kinds[kind] then missing = missing + 1 end
    local f = R.figures(newCar(1, name))
    if not (f and f.kg > 600 and f.kg < 6000 and f.front > 0.35 and f.front < 0.7 and #f.rpm == #f.nm and #f.rpm > 3 and #f.ratios > 2 and f.axle > 2 and f.redline > f.idle) then broken = broken + 1 end
end
G.same(count, 216, "every car of the base game has a kind")
G.same(missing, 0, "and every kind has figures")
G.same(broken, 0, "and all of them are within what real cars have")
G.check(R.figures(newCar(1, "Base.SportsCar")) == R.figures(newCar(2, "Base.SportsCar")), "asking again gives the same table, which Java relies on")
G.same(R.figures(newCar(1, "Base.SomeModCar")), nil, "a car nobody knows has none")

local function hit(values)
    local r = { id = 1, rolls = 0, speed = 13.4, pulse = 0.1, dvLeft = 0, dvFront = -13.4, dvUp = 0, atLeft = 0, atFront = 1, hit = "wall", followUp = false, onWheels = true }
    for key, value in pairs(values or {}) do r[key] = value end
    r.vehicle = r.vehicle or 7
    return r
end

local function crash(values, setUp)
    local driver = newPlayer(100)
    local car = newCar(7, "Base.PickUpTruck", driver)
    driver.getVehicle = function() return car end
    cars[7] = car
    if setUp then setUp(car, driver) end
    G.fire("OnClientCommand", "RVFRoadPhysics", "crash", driver, hit(values))
    return car
end

local car = crash({ hit = "tree", atLeft = 0 })
G.check(car.parts.Engine.condition > 15 and car.parts.Engine.condition < 60, "30 mph into a tree dents the engine and it still runs: " .. car.parts.Engine.condition)
G.same(car.parts.TrunkDoor.condition, 100, "the tailgate has nothing to do with it")
G.same(car.parts.TireFrontLeft.condition, 100, "nor do the wheels when the tree is in the middle")
car = crash({ dvFront = -4.5, speed = 4.5 })
G.check(car.parts.Engine.condition == 100 and car.parts.EngineDoor.condition < 100, "10 mph into a wall marks the hood, not the engine")
car = crash({ dvFront = -2, speed = 2 })
G.same(car.parts.EngineDoor.condition, 100, "walking speed leaves no mark")
car = crash({ dvFront = 0, dvLeft = -11, atFront = 0.1, atLeft = 1, hit = "vehicle" })
G.check(car.parts.DoorFrontLeft.condition < 70 and car.parts.DoorFrontRight.condition == 100, "a hit on the driver's side damages the driver's door only")

SandboxVars.CarDamageOnImpact = 5
local harsh = crash().parts.EngineDoor.condition
SandboxVars.CarDamageOnImpact = 1
local mild = crash().parts.EngineDoor.condition
SandboxVars.CarDamageOnImpact = 3
G.check(harsh < mild, "the game's damage on impact option still counts: " .. harsh .. " against " .. mild)

car = crash(nil, function(it) it.parts.HeadlightLeft.condition = 5 it.parts.HeadlightRight.item = nil it.parts.HeadlightRight.condition = 40 end)
G.check(car.parts.HeadlightLeft.item == nil and car.sent == car.parts.HeadlightLeft, "a headlight that breaks is gone, and everybody is told")
G.same(car.parts.HeadlightRight.condition, 40, "a missing one can't be damaged")

car = crash()
G.check(#car.hurt == 1 and math.abs(car.hurt[1].amount - 40.2) < 0.01, "the people aboard get the game's own number, three times the speed lost")
G.check(car.hurt[1].report and car.hurt[1].report.zone == "front" and RVFCrash.now == nil, "the report can be read while they are hurt, and only then")
G.check(math.abs(crash({ dvFront = -4, speed = 4 }).hurt[1].amount - 4) < 0.01, "a third of it below 6 m/s, as in the game")
car = crash(nil, function(_, driver) driver.god = true end)
G.same(car.parts.EngineDoor.condition, 100, "a driver in god mode keeps the car whole")

local function guarded(share, values, condition)
    RVFVehicles = { fitted = function(vehicle, slot) return vehicle.fitted == slot and { guard = share } or nil end }
    local slot = values and values.dvFront and values.dvFront > 0 and "RVFRear" or "RVFFront"
    local it = crash(values, function(vehicle)
        vehicle.fitted = slot
        vehicle.parts[slot] = { condition = condition or 100, item = { name = slot }, getInventoryItem = vehicle.parts.Engine.getInventoryItem, getItemType = vehicle.parts.Engine.getItemType,
            getCondition = vehicle.parts.Engine.getCondition, damage = vehicle.parts.Engine.damage }
    end)
    RVFVehicles = nil
    return it, it.parts[slot].condition
end
local function lost(vehicle, part) return 100 - vehicle.parts[part].condition end
local bump, wreck = { dvFront = -5.5, speed = 5.5 }, { dvFront = -13.4, speed = 13.4 }
local bare = lost(crash(bump), "EngineDoor")
local steel, steelLeft = guarded(0.5, bump)
G.check(bare > 5 and lost(steel, "EngineDoor") < 0.7 * bare, "a steel bumper keeps much of a 12 mph bump off the hood: " .. lost(steel, "EngineDoor") .. " instead of " .. bare)
G.check(steelLeft < 100 and steelLeft > 80, "and takes a dent itself: " .. steelLeft)
G.check(lost(guarded(0.85, bump), "EngineDoor") > lost(steel, "EngineDoor"), "the factory guard keeps less off")
G.same(lost(guarded(0.5, wreck), "Engine"), lost(crash(wreck), "Engine"), "at 30 mph into a wall it is folded flat and saves nothing")
G.same(lost(guarded(0.5, bump, 0), "EngineDoor"), bare, "a broken one saves nothing either")
G.same(lost(guarded(0.5, { dvFront = 0, dvLeft = -8, atFront = 0.1, atLeft = 1 }), "DoorFrontLeft"), lost(crash({ dvFront = 0, dvLeft = -8, atFront = 0.1, atLeft = 1 }), "DoorFrontLeft"), "nor does it help the doors")
local behind = { dvFront = 5.5, speed = 5.5 }
G.check(lost(guarded(0.65, behind), "TrunkDoor") < lost(crash(behind), "TrunkDoor"), "the tube bumper does the same at the back")
RVFVehicles = { fitted = function(_, slot) return slot == "RVFFront" and { guard = 0.6 } or nil end }
local truck = newCar(7, "Base.PickUpTruck")
truck.parts.RVFFront = truck.parts.Engine
G.check(R.guardFront(truck) == 0.6 and R.guardRear(truck) == 1, "Java asks for the share of a zombie's damage by end")
RVFVehicles = nil

local seen
RVFCrash.addListener(function(vehicle, report) seen = report seen.engineThen = vehicle:getPartById("Engine"):getCondition() end)
car = crash({ atLeft = 0.8, rolls = 1, hit = "vehicle", otherMass = 1600 })
G.check(seen.zone == "frontLeft" and seen.hit == "vehicle" and seen.otherMass == 1600 and seen.id == 1, "a listener gets the place, what was hit and how heavy it was")
G.same(seen.engineThen, 100, "before anything is damaged")
G.check(seen.dirZ == 1 and math.abs(seen.dirX) < 0.01, "people are thrown forward in a frontal crash")
G.same(#car.hurt, 1, "a listener that hurts nobody leaves the game's injuries on")
crash({ onWheels = false, rolls = 2, dvFront = 0, dvUp = 5 })
G.same(seen.zone, "roof", "upside down it is the roof")
crash({ dvFront = 0, dvUp = 8 })
G.same(seen.zone, "underbody", "a hard landing is underneath")
RVFCrash.listeners = {}
RVFCrash.addListener(function() error("broken mod") end)
RVFCrash.addListener(function(_, report) report.injuriesDone = true end)
car = crash()
G.check(G.logged("a crash listener failed") == 1 and car.parts.EngineDoor.condition < 100, "a broken listener is logged and stops nothing")
G.same(#car.hurt, 0, "a listener that has hurt people itself switches the game's injuries off")
RVFCrash.listeners = {}

local function sent(player, values)
    cars[7] = newCar(7, "Base.PickUpTruck", player.drives and player or values and values.driver or nil)
    G.fire("OnClientCommand", "RVFRoadPhysics", "crash", player, hit(values))
    return cars[7].parts.EngineDoor.condition < 100
end
G.same(sent(newPlayer(400)), false, "nobody can crash a car far away")
G.same(sent(newPlayer(105)), true, "a parked car somebody ran into can be reported by who did it")
G.same(sent(newPlayer(105), { driver = newPlayer(100) }), false, "but not a car somebody else drives")
local function reportedByTheTower(towing)
    local tower, friend = newPlayer(100), newPlayer(100)
    local truck, towed = newCar(6, "Base.PickUpTruck", tower), newCar(7, "Base.PickUpTruck", friend)
    truck.towing = towing and towed or nil
    tower.getVehicle = function() return truck end
    cars[7] = towed
    G.fire("OnClientCommand", "RVFRoadPhysics", "crash", tower, hit())
    return towed.parts.EngineDoor.condition < 100 and #towed.hurt == 1
end
G.same(reportedByTheTower(true), true, "unless that car is on the reporter's tow bar: then the towing driver's machine moves both")
G.same(reportedByTheTower(false), false, "driving next to it isn't enough")
G.same(sent(newPlayer(100), { dvFront = 0 / 0 }), false, "a number that is none is thrown away")
G.same(sent(newPlayer(100), { dvFront = false }), false, "so is a report with a hole in it")
G.check(pcall(sent, newPlayer(100), { vehicle = 99 }), "a car that is no longer there is no error")
local huge = R.Crashes.read(hit({ dvFront = -1e6, atLeft = 50 }))
G.check(huge.dvFront == -45 and huge.atLeft == 1, "figures out of the world are brought back into it")

local box, options, chosen
PZAPI = { ModOptions = {
    create = function(_, id) options = { id = id, list = {}, addComboBox = function(self, name)
        box = { items = {}, addItem = function(b, text, isDefault) b.items[#b.items + 1] = text if isDefault then b.value = #b.items end end, getValue = function(b) return b.value end }
        self.list[name] = box
        return box
    end, getOption = function(self, name) return self.list[name] end } return options end,
    getOptions = function() return options end,
} }
local commands = {}
function sendClientCommand(...) commands[#commands + 1] = { ... } end
function getPlayer() return "me" end
dofile(MOD .. "client/RVFRoadPhysics/Client.lua")
Events.OnTick.Remove = function(gone)
    for i, handler in ipairs(G.events.OnTick) do if handler == gone then table.remove(G.events.OnTick, i) return end end
end
G.fire("OnGameStart")
G.fire("OnTick")
G.same(G.logged("the Java part is not loaded"), 0, "the Java part may take a moment")
for _ = 1, 400 do G.fire("OnTick") end
G.check(G.logged("the Java part is not loaded") == 1 and #G.events.OnTick == 0, "without it the log says once what to do")
G.fire("OnGameStart")
function RVFRoadPhysics_setHelp(help) chosen = help end
local switched
function RVFRoadPhysics_switch(driving, crashes) switched = { driving, crashes } end
SandboxVars.RVFRoadPhysics.Crashes = false
G.fire("OnTick")
G.check(chosen == 0.7 and switched[1] == true and switched[2] == false, "as soon as it is there, Java gets the driving help and the world's two switches")
box.value = 3
options.apply()
G.same(chosen, 0, "changing the driving help takes effect at once")
R.crashed(newCar(7, "Base.PickUpTruck"), { id = 3 })
G.check(commands[1][2] == "RVFRoadPhysics" and commands[1][3] == "crash" and commands[1][4].vehicle == 7, "a crash is sent to the server with the car's number")

local first, second = newPlayer(100), newPlayer(100)
local function carDrivenBy(player)
    local it = newCar(30, "Base.PickUpTruck", player)
    player.getVehicle = function() return it end
    return it
end
local function senderOf(vehicle)
    R.crashed(vehicle, { id = 4 })
    return commands[#commands][1]
end
local firstCar, secondCar = carDrivenBy(first), carDrivenBy(second)
secondCar.towing = newCar(31, "Base.PickUpTruck", newPlayer(100))
G.players = { first, second }
function getPlayer() return second end
G.check(senderOf(firstCar) == first and senderOf(secondCar) == second, "on a split screen the one who drives the car reports its crash")
function getPlayer() return first end
G.check(senderOf(secondCar) == second and senderOf(secondCar.towing) == second, "and also that of the car on the tow bar")
G.same(senderOf(newCar(32, "Base.PickUpTruck")), first, "a parked car's crash is reported as before")
G.players = {}

G.same(R.wear({}), nil, "without RVF Roadworthy no car is worn")
RVFRoadworthy = { driving = function(vehicle) return vehicle.worn end }
G.check(R.wear({ worn = { slip = 0.4, crawls = 8 } }).crawls == 8 and R.wear({}) == nil, "with it Java hears how a car slips and what it is held to")
RVFRoadworthy = nil

CharacterStat, Perks = { ENDURANCE = "endurance" }, { Strength = "strength", Mechanics = "mechanics" }
local people = {}
IsoPlayer = { getPlayers = function() return { size = function() return #people end, get = function(_, i) return people[i + 1] end } end }

local function person(x, strength, bag)
    local p = newPlayer(x)
    p.breath, p.x, p.strain = 1, x, 0
    function p:getX() return self.x end
    function p:getZ() return 0 end
    function p:isDead() return false end
    function p:getPerkLevel(perk) return perk == "strength" and strength or 0 end
    function p:getStats() return { get = function() return p.breath end, remove = function(_, _, cost) p.breath = p.breath - cost end } end
    function p:getInventory() return {
        containsTypeRecurse = function(_, name) return (bag or {})[name] ~= nil end,
        getCountTypeRecurse = function(_, name) return (bag or {})[name] or 0 end,
    } end
    function p:addBackMuscleStrain(amount) self.strain = self.strain + amount end
    function p:getPlayerNum() return 0 end
    function p:isTimedActionInstant() return false end
    return p
end

local function carThatIs(up, script, mass, running)
    local car = newCar(9, script)
    car.up = up
    function car:getUpVectorDot() return self.up end
    function car:getCurrentAbsoluteSpeedKmHour() return self.speed or 0 end
    function car:getMass() return mass end
    function car:getZ() return 0 end
    function car:isEngineRunning() return running end
    function car:isRemovedFromWorld() return false end
    function car:getScript() return { getExtents = function() return { z = function() return 5 end } end } end
    return car
end

ISBaseTimedAction = { derive = function(self, name) return setmetatable({ Type = name }, { __index = self }) end, perform = function() end,
    new = function(self, character) return setmetatable({ character = character }, { __index = self }) end }
function RVFRoadPhysics_near() return {} end
dofile(MOD .. "shared/RVFRoadPhysics/Winch.lua")
dofile(MOD .. "shared/RVFRoadPhysics/Upright.lua")
dofile(MOD .. "shared/TimedActions/RVFRightVehicle.lua")
local Upright = R.Upright

local lying = carThatIs(0, "Base.CarNormal", 900)
G.check(Upright.isLying(lying), "a car on its side is lying")
G.check(not Upright.isLying(carThatIs(1, "Base.CarNormal", 900)), "one on its wheels isn't")
lying.speed = 20
G.check(not Upright.isLying(lying), "and one that still slides has to stop first")
lying.speed = 0
local kg = Upright.weight(lying)
G.same(kg, R.kinds.sedan.kg, "it weighs what the real car does, not the game's 900")

local me = person(101, 5)
people = { me }
local ready, needs = Upright.check("push", me, lying, {})
G.check(not ready and needs[1].text:find("you alone manage 120", 1, true), "one person can't push it over and is told why")
people = { me, person(102, 5), person(99, 5) }
G.check(Upright.check("push", me, lying, {}), "three people can")
people[3].x = 120
G.check(not Upright.check("push", me, lying, {}), "but only when they stand at the car")
me.breath = 0.1
people[3].x = 99
G.same(Upright.missing(select(2, Upright.check("push", me, lying, {}))), "Enough breath left", "and have the breath for it")

local mechanic = person(101, 0, { Jack = 1, Plank = 1 })
G.same(Upright.missing(select(2, Upright.check("jack", mechanic, lying, {}))), "Planks to block it up: 1 of 2", "a jack alone would sink in")
mechanic = person(101, 0, { Jack = 1, Plank = 5 })
G.check(Upright.check("jack", mechanic, lying, {}), "a jack and two planks do it for one person")
G.check(not Upright.check("jack", mechanic, carThatIs(-1, "Base.SomeTruck", 5000), {}), "but not under a heavy truck")
G.check(Upright.duration("jack", mechanic) > Upright.duration("jack", person(101, 8)) and Upright.duration("jack", me) > 5 * Upright.duration("push", me),
    "the jack takes far longer than pushing, and less for the strong")

local roped = person(101, 0, { Rope = 1 })
G.check(not Upright.check("rope", roped, lying, { carThatIs(1, "Base.SmallCar", 800, false) }), "a rope needs a car whose engine runs")
G.check(not Upright.check("rope", roped, lying, { carThatIs(1, "Base.SomeMoped", 200, true) }), "and one that is heavy enough")
G.check(Upright.check("rope", roped, lying, { carThatIs(1, "Base.PickUpTruck", 900, true) }), "a running pickup pulls it over")

local raised, sounds, told = nil, 0, nil
function RVFRoadPhysics_raise(vehicle, by) raised = { vehicle, by } return true end
function RVFRoadPhysics_spots() return { 1, 2, 0 } end
local javaWorks = true
function RVFRoadPhysics_works() return javaWorks end
function addSound() sounds = sounds + 1 end
HaloTextHelper = { addText = function(_, text) told = text end }
people = { mechanic }
local action = RVFRightVehicle:new(mechanic, lying, "jack")
G.check(action:isValid() and action.maxTime == 2500, "the work can start")
action:perform()
action:complete()
G.check(raised[1] == lying and raised[2] == mechanic and mechanic.breath == 0.75 and mechanic.strain == 2 and sounds == 1,
    "at the end the car is rolled over, which costs breath and a stiff back and can be heard")
raised = nil
RVFRightVehicle:new(me, lying, "push"):perform()
G.check(raised == nil and told:find("Needs: ", 1, true), "when the helpers have walked off nothing moves, and the player reads why")
local function finishAlone(work)
    work:perform()
    work:complete()
end
sounds, me.breath, told = 0, 1, nil
finishAlone(RVFRightVehicle:new(me, lying, "push"))
G.check(raised == nil and told and me.breath == 1 and me.strain == 0 and sounds == 0, "and it costs neither breath nor a stiff back")
people = { me, person(102, 5), person(99, 5) }
finishAlone(RVFRightVehicle:new(me, lying, "push"))
G.check(raised and me.breath == 0.75 and me.strain == 3 and sounds == 1, "with the helpers there it is paid once")
people = { mechanic }
lying.up = 1
G.check(not action:isValid(), "a car that is back on its wheels ends the work")
lying.up = -1

local queue, menu, shown = {}, nil, false
ISTimedActionQueue = { clear = function() queue = {} end, add = function(what) queue[#queue + 1] = what end }
ISPathFindAction = { pathToNearest = function(_, _, spots) return spots end }
function getTexture(name) return name end
function getSpecificPlayer() return mechanic end
function getPlayerRadialMenu() return menu end
menu = { slices = {}, addSlice = function(self, text, picture, action, ...) self.slices[#self.slices + 1] = { text = text, picture = picture, action = action, args = { ... } } end }
ISVehicleMenu = {
    showRadialMenuOutside = function() if not shown then menu.slices = {} menu:addSlice("Mechanics") end end,
    FillMenuOutsideVehicle = function() end,
    getVehicleToInteractWith = function() return lying end,
}
ISToolTip = { new = function() return { initialise = function() end, setVisible = function() end, setName = function(self, name) self.name = name end } end }
local function contextMenu() return { options = {}, addOption = function(self, name, target, action, ...)
    self.options[#self.options + 1] = { name = name, action = action, args = { target, ... } }
    return self.options[#self.options]
end, addSubMenu = function(self, option, sub) option.sub = sub end } end
ISContextMenu = { getNew = contextMenu }
dofile(MOD .. "client/RVFRoadPhysics/UprightMenu.lua")

ISVehicleMenu.showRadialMenuOutside(mechanic)
G.same(#menu.slices, 4, "the vehicle wheel offers three ways besides what the game has")
G.check(menu.slices[2].text:find("Push it over\nNeeds: ", 1, true) and menu.slices[2].action == nil, "what can't be done says what it needs")
local jack = menu.slices[3]
jack.action(jack.args[1], jack.args[2], jack.args[3])
G.check(#queue == 2 and queue[1][1] == 1 and queue[2].way == "jack" and queue[2].vehicle == lying, "choosing the jack walks to the car's roof side and starts the work")
shown = true
ISVehicleMenu.showRadialMenuOutside(mechanic)
G.same(#menu.slices, 4, "closing the wheel adds nothing")
shown = false
lying.up = 1
ISVehicleMenu.showRadialMenuOutside(mechanic)
G.same(#menu.slices, 1, "a car on its wheels gets no such entries")
lying.up = -1
javaWorks = false
ISVehicleMenu.showRadialMenuOutside(mechanic)
G.same(#menu.slices, 1, "nor does any car once the Java part has switched itself off")
javaWorks = true
local context = contextMenu()
ISVehicleMenu.FillMenuOutsideVehicle(0, context, lying, false)
local ways = context.options[1].sub.options
G.check(#ways == 3 and ways[1].notAvailable and not ways[2].notAvailable and ways[2].toolTip.description:find("Car jack", 1, true), "the right-click menu has the same three with their needs")

local function vec(x, y, z) return { x = function() return x end, y = function() return y end, z = function() return z end } end
Vector3f = { new = function() return {} end }
local ids = {}
local function winchCar(id, x, y, winch)
    local it = carThatIs(1, "Base.PickUpTruck", 1600, false)
    it.at = { x, y }
    it.shown, it.charge, it.sounds = {}, 0.5, {}
    function it:getId() return id end
    function it:getX() return self.at[1] end
    function it:getY() return self.at[2] end
    function it:getZ() return self.floor or 0 end
    function it:getScript() return { getExtents = function() return vec(1.8, 1.5, 5) end, getCenterOfMassOffset = function() return vec(0, 0.3, 0) end } end
    function it:getWorldPos(lx, _, lz) return vec(self.at[1] + lx, self.at[2] + lz, 0) end
    function it:getBatteryCharge() return self.charge end
    function it:getBattery()
        return { getInventoryItem = function() return { getCurrentUsesFloat = function() return it.charge end, setUsedDelta = function(_, left) it.charge = left end } end }
    end
    function it:transmitPartUsedDelta() self.batterySent = true end
    function it:getEmitter()
        return { playSound = function(_, name) it.sounds[name] = true return 1 end, stopSoundByName = function(_, name) it.sounds[name] = nil end }
    end
    if winch then
        it.parts.RVFFront = { condition = 80, getCondition = function(self) return self.condition end, setModelVisible = function(_, name, there) it.shown[name] = there end }
    end
    ids[id] = it
    return it
end
local function winchPlayer(x, y)
    local it = person(x, 3)
    it.y, it.number = y, 0
    function it:getY() return self.y end
    function it:getPlayerNum() return self.number end
    function it:isLocalPlayer() return true end
    function it:isRunning() return self.runs == true end
    function it:isSprinting() return false end
    return it
end
RVFVehicles = { fitted = function(vehicle, slot) return slot == "RVFFront" and vehicle.parts.RVFFront and { winch = 3600, line = 30 } or nil end }
local ranger, wreck = winchCar(21, 100, 100, true), winchCar(22, 100, 120)
local puller = winchPlayer(100, 104)
local sight, clock, java, now = "Clear", 1000, {}, nil
function getVehicleById(id) return ids[id] end
function getSpecificPlayer() return puller end
function getCell() return {} end
function getTimestampMs() return clock end
function RVFRoadPhysics_near() return { ranger, wreck } end
function RVFRoadPhysics_winch(truck, state) java[truck:getId()] = state return state ~= nil end
function RVFRoadPhysics_winchNow(truck) return java[truck:getId()] and now end
LosUtil = { lineClear = function() return sight end }
HaloTextHelper.addBadText = function(_, text) told = text end
ISBaseTimedAction.setActionAnim = function() end
local gone, heard = {}, {}
function addSound(_, _, _, _, radius) heard[#heard + 1] = radius end
function sendClientCommand(player, module, command, args)
    gone[#gone + 1] = command
    G.fire("OnClientCommand", module, command, player, args)
end
dofile(MOD .. "server/RVFRoadPhysics/Winches.lua")
dofile(MOD .. "shared/TimedActions/RVFWinchHook.lua")
dofile(MOD .. "client/RVFRoadPhysics/Ropes.lua")
local Winch, Ropes, Winches = R.Winch, R.Ropes, R.Winches

G.check(Winch.of(ranger) and not Winch.of(wreck), "only a truck with the winch bumper has a winch")
local target = Winch.toVehicle(wreck, ranger)
G.check(target.front == false and target.y == 117.5, "the hook goes to the end that is closer to the truck")
G.same(Winch.whyNot(ranger, target, puller), nil, "a wreck 15 squares ahead can be pulled")
wreck.at[2] = 140
G.same(Winch.whyNot(ranger, Winch.toVehicle(wreck, ranger), puller), "The rope is 30 squares long, this is 35 away", "one too far off can't")
wreck.at[2] = 120
sight = "Blocked"
G.same(Winch.whyNot(ranger, target, puller), "Something is in the way of the rope", "nor one behind a wall")
sight = "Clear"
ranger.charge = 0
G.same(Winch.whyNot(ranger, target, puller), "The battery of the winch truck is flat", "nor with a flat battery")
ranger.charge = 0.5
ranger.parts.RVFFront.condition = 0
G.same(Winch.whyNot(ranger, target, puller), "The winch is broken", "nor with a broken bumper")
ranger.parts.RVFFront.condition = 80
local function tree(size) return { class = "IsoTree", getSize = function() return size end, getSquare = function() return { getX = function() return 110 end, getY = function() return 110 end, getZ = function() return 0 end } end } end
G.check(Winch.whyNot(ranger, Winch.toTree(tree(2)), puller) and not Winch.whyNot(ranger, Winch.toTree(tree(4)), puller), "a grown tree holds a truck, a sapling doesn't")

ISToolTip.new = function() return { initialise = function() end, setVisible = function() end, setName = function() end } end
ISVehicleMenu.getVehicleDisplayName = function() return "Ford Ranger" end
ISVehicleMenu.showRadialMenu = function() menu.slices = {} menu:addSlice("Lights") end
ISVehicleMenu.onExit = function() queue = { "exit" } end
dofile(MOD .. "client/RVFRoadPhysics/WinchMenu.lua")
ISPathFindAction.pathToNearest = function(_, _, spots) spots.setOnFail = function(self, what, who) self.fails = function() what(who) end end return spots end
local function rightClickOn(vehicle)
    local it = contextMenu()
    ISVehicleMenu.FillMenuOutsideVehicle(0, it, vehicle, false)
    return it.options
end
local function choose(option) option.action(option.args[1], option.args[2], option.args[3], option.args[4]) end

local options = rightClickOn(wreck)
G.check(#options == 1 and options[1].name == "Winch it to the Ford Ranger" and not options[1].notAvailable, "right-clicking the wreck offers the Ranger's winch")
G.same(#rightClickOn(ranger), 0, "the Ranger doesn't offer to pull itself")
choose(options[1])
G.check(#queue == 4 and queue[2].job == "take" and queue[4].job == "tie" and queue[4].load == wreck and #queue[1] == 9, "the character walks to the truck, takes the hook, walks to the wreck and ties it")

queue[3].fails()
G.same(told, "There is no way to get there", "a wreck that can't be reached is said so")
G.check(queue[2]:isValid(), "beside the bumper the hook can be taken")
G.check(queue[2]:complete() and java[21].carrier == puller and ranger.shown.Hook == false, "then it is in the character's hand and no longer on the bumper")
G.check(not queue[2]:complete(), "nobody else can take it now")
G.check(not queue[4]:isValid(), "from here it can't be tied to the wreck")
puller.y = 116.5
G.check(queue[4]:isValid() and queue[4]:complete() and java[21].load == wreck and java[21].carrier == nil and java[21].front == false, "at the wreck it can, and the rope goes to its tail")

options = rightClickOn(wreck)
G.check(#options == 2 and options[1].name == "Reel in" and options[2].name == "Take the hook off", "now the wreck offers to reel in or take the hook off")
choose(options[1])
G.check(java[21].reels and java[21].by == puller and ranger.sounds.RVFWinchReel, "reeling in starts the pull and the whine")
now = { still = 0, home = false, ampSeconds = 2160 }
clock = 2000
G.fire("OnTick")
G.check(math.abs(ranger.charge - 0.49) < 1e-6 and ranger.batterySent and heard[#heard] == 20, "it takes a hundredth of the battery for each 0.6 amp-hours, and zombies hear it")
ISVehicleMenu.showRadialMenu(setmetatable({ getVehicle = function() return ranger end }, { __index = puller }))
G.check(menu.slices[2].text == "Stop the winch", "the driver can stop it from the seat")
now = { still = 5, home = false, ampSeconds = 0 }
clock = 3000
G.fire("OnTick")
G.check(not java[21].reels and told == "It won't move any further" and not ranger.sounds.RVFWinchReel, "a load that doesn't come stops the winch by itself")
choose(rightClickOn(wreck)[1])
now = { still = 0, home = true, ampSeconds = 0 }
clock = 4000
told = nil
G.fire("OnTick")
G.check(not java[21].reels and told == nil, "and so does one that has arrived at the bumper")
choose(rightClickOn(wreck)[1])
ranger.charge = 1e-9
now = { still = 0, home = false, ampSeconds = 500 }
clock = 5000
G.fire("OnTick")
G.check(ranger.charge == 0 and not java[21].reels and told == "The battery of the winch truck is flat", "a battery that runs flat ends the pull")
ranger.charge = 0.5

choose(rightClickOn(wreck)[2])
G.check(#queue == 2 and queue[2].job == "free" and queue[2]:complete() and java[21] == nil and ranger.shown.Hook == true, "taking the hook off brings it home to the bumper")
Winches.take(puller, ranger)
puller.runs = true
clock = 6000
G.fire("OnTick")
G.check(java[21] == nil and told == "The hook is back at the truck", "whoever runs lets go of the hook")
puller.runs = false
Winches.take(puller, ranger)
Winches.tie(puller, ranger, target)
wreck.at[2] = 160
G.fire("EveryOneMinute")
G.check(java[21] == nil and told == "The rope ran out and the hook came off", "a rope pulled out to its end comes off")
wreck.at[2] = 120

local context2 = contextMenu()
G.fire("OnFillWorldObjectContextMenu", 0, context2, { tree(5) }, false)
G.same(context2.options[1] and context2.options[1].name, "Winch the Ford Ranger to this tree", "a tree offers to pull the truck itself")
wreck.up = -1
G.check(Upright.check("rope", roped, wreck, {}), "a truck with a winch pulls a rolled car over without a second engine or a rope")
local function winchHelps() return Winch.forRolled(wreck) ~= nil end
ranger.floor = 1
G.same(winchHelps(), false, "but not from another floor")
ranger.floor = 0
sight = "Blocked"
G.same(winchHelps(), false, "nor through a wall")
sight = "Clear"
wreck.at[2] = 140
G.same(winchHelps(), false, "nor beyond its line")
wreck.at[2] = 120
puller.y = 104
Winches.take(puller, ranger)
G.same(winchHelps(), false, "nor while its rope is out")
Winches.free(puller, ranger)
ranger.charge = 0.5
puller.y, puller.breath, raised = 116.5, 1, nil
finishAlone(RVFRightVehicle:new(puller, wreck, "rope"))
G.check(raised and raised[1] == wreck and math.abs(ranger.charge - (0.5 - 285 * 5 * 10 / (60 * 3600))) < 1e-9, "it takes what ten seconds at half load take from the battery: " .. 0.5 - ranger.charge)
ranger.charge = 0.5
wreck.up = 1

local standing = tree(5)
function getCell()
    return { getGridSquare = function(_, x, y, z) return { getTree = function() return x == 110 and y == 110 and z == 0 and standing or nil end } end }
end
Winches.take(puller, ranger)
Winches.tie(puller, ranger, Winch.toTree(standing))
told = nil
G.fire("EveryOneMinute")
G.check(java[21] and told == nil, "a rope tied to a tree stays while the tree stands")
standing = nil
G.fire("EveryOneMinute")
G.check(java[21] == nil and told == "The tree is gone" and ranger.shown.Hook == true, "when the tree is cut down the hook comes home")

local secondRanger = winchCar(23, 112, 128, true)
function RVFRoadPhysics_near() return { ranger, wreck, secondRanger } end
local function names(list, key)
    local all = {}
    for i, one in ipairs(list) do all[i] = one[key]:gsub("\n", ": ") end
    return table.concat(all, " | ")
end
local function wheelAt(vehicle)
    ISVehicleMenu.getVehicleToInteractWith = function() return vehicle end
    menu.slices = {}
    ISVehicleMenu.showRadialMenuOutside(puller)
    table.remove(menu.slices, 1)
    return menu.slices
end
puller.x, puller.y = 100, 120
Winches.take(puller, ranger)
Winches.tie(puller, ranger, Winch.toVehicle(wreck, ranger))
Winches.take(puller, secondRanger)
G.same(names(rightClickOn(wreck), "name"), "Reel in | Take the hook off | Hook the winch on here", "with a second hook in hand the wreck offers both: its rope and a place for the hook")
G.same(names(wheelAt(wreck), "text"), "Reel in | Take the hook off | Hook the winch on here", "in the vehicle wheel too")
G.same(names(rightClickOn(ranger), "name"), "Reel in | Take the hook off | Hook the winch on here", "so does a truck whose own rope is out")
G.same(names(rightClickOn(secondRanger), "name"), "Put the winch hook back", "at its own truck the hook can only go back")
choose(rightClickOn(wreck)[3])
G.check(#queue == 2 and queue[2].job == "tie" and queue[2].truck == secondRanger, "choosing it ties the hook that is in the hand")
Winches.tie(puller, secondRanger, Winch.toVehicle(wreck, secondRanger))
options = rightClickOn(wreck)
G.same(names(options, "name"), "Reel in (Ford Ranger, 20 squares north) | Take the hook off (Ford Ranger, 20 squares north) | "
    .. "Reel in (Ford Ranger, 8 squares south and 12 squares east) | Take the hook off (Ford Ranger, 8 squares south and 12 squares east)", "with two ropes each entry says which truck it belongs to")
G.check(names(wheelAt(wreck), "text"):find("Reel in: Ford Ranger, 8 squares south and 12 squares east", 1, true), "and so does each slice of the wheel")
choose(options[3])
G.check(java[23].reels and not java[21].reels, "and works that truck's winch")
secondRanger.at = { 104, 100 }
local sideBySide = rightClickOn(wreck)
G.check(sideBySide[1].name ~= sideBySide[3].name and sideBySide[3].name == "Stop the winch (Ford Ranger, 20 squares north and 4 squares east)", "two of the same kind side by side can be told apart")
Winches.free(puller, secondRanger)
secondRanger.at = { 112, 110 }
Winches.take(puller, secondRanger)
Winches.tie(puller, secondRanger, Winch.toVehicle(ranger, secondRanger))
G.check(names(rightClickOn(ranger), "name"):find("Reel in (this Ford Ranger) | Take the hook off (this Ford Ranger) | Reel in (Ford Ranger, 10 squares north and 12 squares east)", 1, true), "a truck between two ropes tells its own from the other")

G.finish()
