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

-- Figures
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

-- Crashes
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

-- Bolt-on guards of RVF Vehicles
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

-- What other mods get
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

-- Messages that can't be right
local function sent(player, values)
    cars[7] = newCar(7, "Base.PickUpTruck", player.drives and player or values and values.driver or nil)
    G.fire("OnClientCommand", "RVFRoadPhysics", "crash", player, hit(values))
    return cars[7].parts.EngineDoor.condition < 100
end
G.same(sent(newPlayer(400)), false, "nobody can crash a car far away")
G.same(sent(newPlayer(105)), true, "a parked car somebody ran into can be reported by who did it")
G.same(sent(newPlayer(105), { driver = newPlayer(100) }), false, "but not a car somebody else drives")
G.same(sent(newPlayer(100), { dvFront = 0 / 0 }), false, "a number that is none is thrown away")
G.same(sent(newPlayer(100), { dvFront = false }), false, "so is a report with a hole in it")
G.check(pcall(sent, newPlayer(100), { vehicle = 99 }), "a car that is no longer there is no error")
local huge = R.Crashes.read(hit({ dvFront = -1e6, atLeft = 50 }))
G.check(huge.dvFront == -45 and huge.atLeft == 1, "figures out of the world are brought back into it")

-- The player's side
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

G.same(R.wear({}), nil, "without RVF Roadworthy no car is worn")
RVFRoadworthy = { driving = function(vehicle) return vehicle.worn end }
G.check(R.wear({ worn = { slip = 0.4, crawls = 8 } }).crawls == 8 and R.wear({}) == nil, "with it Java hears how a car slips and what it is held to")
RVFRoadworthy = nil

-- Putting a rolled car back on its wheels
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
function RVFRoadPhysics_near() return {} end
function RVFRoadPhysics_spots() return { 1, 2, 0 } end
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
lying.up = 1
G.check(not action:isValid(), "a car that is back on its wheels ends the work")
lying.up = -1

-- The menus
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
local context = contextMenu()
ISVehicleMenu.FillMenuOutsideVehicle(0, context, lying, false)
local ways = context.options[1].sub.options
G.check(#ways == 3 and ways[1].notAvailable and not ways[2].notAvailable and ways[2].toolTip.description:find("Car jack", 1, true), "the right-click menu has the same three with their needs")

G.finish()
