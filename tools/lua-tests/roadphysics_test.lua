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

for _, file in ipairs({ "shared/RVFRoadPhysics/Cars.lua", "shared/RVFRoadPhysics/Figures.lua", "shared/RVFRoadPhysics/Damage.lua", "shared/RVFRoadPhysics/RVFCrash.lua",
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
G.fire("OnGameStart")
G.same(G.logged("the Java part is not loaded"), 1, "without the Java part the log says what to do")
function RVFRoadPhysics_setHelp(help) chosen = help end
local switched
function RVFRoadPhysics_switch(driving, crashes) switched = { driving, crashes } end
SandboxVars.RVFRoadPhysics.Crashes = false
G.fire("OnGameStart")
G.check(chosen == 0.7 and switched[1] == true and switched[2] == false, "at the start Java gets the driving help and the world's two switches")
box.value = 3
options.apply()
G.same(chosen, 0, "changing the driving help takes effect at once")
R.crashed(newCar(7, "Base.PickUpTruck"), { id = 3 })
G.check(commands[1][2] == "RVFRoadPhysics" and commands[1][3] == "crash" and commands[1][4].vehicle == 7, "a crash is sent to the server with the car's number")

G.finish()
