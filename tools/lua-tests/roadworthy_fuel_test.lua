local G = dofile("tools/lua-tests/game.lua")

local LUA = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(LUA .. "shared/" .. name .. ".lua")
end

local hours, luck, ms = 1000, 0.5, 0
function ZombRandFloat(low, high) return low + (high - low) * luck end
function getGameTime() return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end,
    getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return 9 end } end
function getText(key) return key end
function getTexture(name) return name end
function getTimestampMs() return ms end
function isClient() return false end
function isServer() return false end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
ISBaseTimedAction = { derive = function() return {} end }
SandboxVars = { AllowExteriorGenerator = true }
Events = { OnTick = { Add = function() end } }

local PETROL, DIESEL = "Petrol", "RVFDiesel"
Fluid = { Petrol = PETROL, Water = "Water", Get = function(id) return id end }
local realFluid, realText = Fluid, getText

local function can(size, petrol, diesel)
    local c = { size = size, held = { [PETROL] = petrol or 0, [DIESEL] = diesel or 0 } }
    function c:getAmount() return self.held[PETROL] + self.held[DIESEL] end
    function c:isEmpty() return self:getAmount() == 0 end
    function c:contains(fluid) return (self.held[fluid] or 0) > 0 end
    function c:getSpecificFluidAmount(fluid) return self.held[fluid] or 0 end
    function c:Empty() self.held = { [PETROL] = 0, [DIESEL] = 0 } end
    function c:addFluid(fluid, litres) self.held[fluid] = self.held[fluid] + litres end
    function c:adjustAmount(litres)
        local share = litres / self:getAmount()
        for fluid, held in pairs(self.held) do self.held[fluid] = held * share end
    end
    return { getFluidContainer = function() return c end, syncItemFields = function() end, c = c }
end

local function near(a, b, what) G.check(math.abs(a - b) < 0.01, what .. " (" .. a .. ")") end

-- The game's four fuel actions, as short as they can be
local function action(work)
    local class = {}
    class.__index = class
    function class:getDuration() work.look(self) return 1 end
    function class:complete() work.done(self) return true end
    function class.start(fields)
        local o = setmetatable(fields, class)
        o:getDuration()
        return o
    end
    return class
end
local function take(o) o.tankStart = o.part.litres end
ISRefuelFromGasPump = action({ look = take, done = function(o) o.part.litres = o.part.size end })
ISAddGasolineToVehicle = action({ look = take, done = function(o)
    local litres = math.min(o.part.size - o.tankStart, o.fluidCont:getAmount())
    o.fluidCont:adjustAmount(o.fluidCont:getAmount() - litres)
    o.part.litres = o.tankStart + litres
end })
ISTakeGasolineFromVehicle = action({ look = take, done = function(o)
    local litres = math.min(o.tankStart, o.fluidCont.size - o.fluidCont:getAmount())
    if o.fluidCont:isEmpty() then o.fluidCont:addFluid(Fluid.Petrol, litres) else o.fluidCont:adjustAmount(o.fluidCont:getAmount() + litres) end
    o.part.litres = o.tankStart - litres
end })
ISTakeFuel = { updateUse = function(o) o.petrolCan:getFluidContainer():addFluid(Fluid.Petrol, 5) end, complete = function() return true end }

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
require "RVFRoadworthy/Refuel"
local R = RVFRoadworthy
local State, Fuel, Engine, Petrol = R.State, R.Fuel, R.Engine, R.Petrol
R.Server = { changed = function() G.count("changed") end }

local function vehicle(name, litres)
    local v = G.vehicle({ script = "Base." .. name })
    function v:getScript() return { getName = function() return name end } end
    v.tank = { litres = litres, size = 100, getContainerContentAmount = function(self) return self.litres end, getContainerCapacity = function(self) return self.size end,
        setContainerContentAmount = function(self, to) self.litres = to end, getVehicle = function() return v end, getArea = function() return "GasTank" end }
    function v:getPartById(id) return (id == "Engine" or id == "GasTank") and self.tank or nil end
    function v:transmitPartModData() end
    function v:isEngineStarted() return false end
    function v:getAreaCenter() return { getX = function() return 0 end, getY = function() return 0 end } end
    function v:getZ() return 0 end
    return v, State.of(v)
end

local semi, truck = vehicle("SemiTruckBox", 50)
local car, sedan = vehicle("CarNormal", 50)
G.same(Fuel.of(semi) .. " " .. Fuel.of(car), "diesel petrol", "a semi burns diesel, a car gasoline")
G.same(Fuel.wrong(truck) + Fuel.wrong(sedan), 0, "what is found in a tank is the right fuel")

local function add(v, item)
    local o = ISAddGasolineToVehicle.start({ vehicle = v, part = v.tank, item = item, fluidCont = item.c })
    o:complete()
end
add(semi, can(50, 0, 50))
G.same(truck.diesel, nil, "diesel into a semi is nothing to remember")
semi.tank.litres = 50
add(semi, can(50, 50, 0))
near(Fuel.wrong(truck), 0.5, "gas into a half full semi makes a half wrong tank")
near(Engine.power(truck, hours) / 0.65, Engine.power(setmetatable({ diesel = false }, { __index = truck }), hours), "half of it costs 35 % of the pull")
truck.engineWear = 0
Fuel.running(truck, 20)
near(truck.engineWear, 5, "and wears the engine 5 points in 20 minutes")
G.check(State.used(truck, "drainFuel", hours) == R.OVERDUE and State.used(truck, "fuelFilter", hours) == R.OVERDUE, "the sheet asks to drain it and for a new filter")

local bucket = can(20)
ISTakeGasolineFromVehicle.start({ vehicle = semi, part = semi.tank, item = bucket, fluidCont = bucket.c }):complete()
near(bucket.c.held[DIESEL], 10, "siphoning takes the mix, not only the good half")
near(Fuel.wrong(truck), 0.5, "and leaves the tank as wrong as before")
State.finish(truck, "drainFuel", hours)
R.Jobs.emptyTank(semi, truck)
G.check(semi.tank.litres == 0 and Fuel.wrong(truck) == 0 and truck.airInFuel, "draining empties the tank and lets air in")
State.finish(truck, "fuelFilter", hours)
G.check(not truck.spoiltFilter and not truck.airInFuel, "a new filter ends it")

car.tank.litres = 0
add(car, can(50, 0, 50))
G.check(Petrol.stalls(sedan, 1, hours), "a car on diesel does not run")
Fuel.running(sedan, 4)
G.same(sedan.fouled, nil, "a few minutes do not foul the plugs")
Fuel.running(sedan, 7)
G.check(sedan.fouled and State.used(sedan, "ignition", hours) == R.OVERDUE, "ten do")
G.same(R.Jobs.manual("drainFuel", "car"), "petrol", "the car's manual tells how")

local function pump(fuel)
    local data = { RVFuel = fuel }
    return { hasModData = function() return true end, getModData = function() return data end, getPipedFuelAmount = function() return 100 end,
        getSquare = function() return { hasGridPower = function() return true end } end }
end
local empty = can(20)
ISTakeFuel.updateUse({ fuelStation = pump("diesel"), petrolCan = empty })
G.same(empty.c.held[DIESEL], 5, "a diesel pump fills a can with diesel")
G.check(Fluid == realFluid and getText == realText, "and the game has its own fuel back")
car.tank.litres = 0
sedan.diesel = nil
ISRefuelFromGasPump.start({ vehicle = car, part = car.tank, fuelStation = pump("diesel") }):complete()
near(Fuel.wrong(sedan), 1, "a car filled at a diesel pump is full of diesel")
G.check(not pcall(Fuel.as, "diesel", function() error("x") end) and Fluid == realFluid and not Fuel.now, "an error on the way changes nothing for good")

local menu
ISVehiclePartMenu = { onPumpGasoline = function() G.count("pumped") end, onAddGasoline = function() menu.added = Fluid.Petrol end, onTakeGasoline = function() end,
    getNearbyFuelPump = function() end, doAddFuelMenu = function() end }
ISVehicleMenu = { FillPartMenu = function(_, _, slice, v)
    slice:addSlice(getText("ContextMenu_VehicleAddGas"), nil, ISVehiclePartMenu.onAddGasoline, nil, v.tank)
    if ISVehiclePartMenu.getNearbyFuelPump(v) then slice:addSlice(getText("ContextMenu_VehicleRefuelFromPump")) end
end }
ISWorldObjectContextMenu = { doFillFuelMenu = function() return getText("ContextMenu_TakeGasFromPump") end }
dofile(LUA .. "client/RVFRoadworthy_Fuel.lua")

local bag, pumps = {}, {}
local player = { DistToProper = function() return 1 end, getInventory = function() return { containsEvalRecurse = function(_, test)
    for _, item in ipairs(bag) do if test(item) then return true end end
    return false
end } end }
function getSpecificPlayer() return player end
function getCell() return { getGridSquare = function(_, x, y)
    local here = x == 0 and pumps[y + 3]
    return { getObjects = function() return { size = function() return here and 1 or 0 end, get = function() return here end } end }
end } end
local function offered(v)
    menu = { texts = {}, work = {} }
    function menu:addSlice(label, _, work, ...) self.texts[#self.texts + 1] = label:gsub("^.*_", "") self.work[#self.work + 1] = { work, ... } end
    ISVehicleMenu.FillPartMenu(0, nil, menu, v)
    return table.concat(menu.texts, " ")
end
local function press(i) menu.work[i][1](menu.work[i][2], menu.work[i][3]) end
semi.tank.litres = 10
car.tank.litres = 10
G.same(offered(semi), "AddDiesel", "a semi is offered diesel")
press(1)
G.same(menu.added, DIESEL, "and gets it")
bag, pumps = { can(20, 20) }, { pump(), pump("diesel") }
G.same(offered(semi), "AddDiesel RefuelDiesel VehicleAddGas VehicleRefuelFromPump", "with a gas can in the bag and both pumps near, all four")
press(3)
G.same(menu.added, PETROL, "whoever wants it can put gas in")
G.same(offered(car), "VehicleAddGas VehicleRefuelFromPump RefuelDiesel", "a car is offered gas first")
G.same(ISWorldObjectContextMenu.doFillFuelMenu(pump("diesel")), "IGUI_RVFRoadworthy_TakeDiesel", "a diesel pump says what it gives")

local onLoad = {}
MapObjects = { OnLoadWithSprite = function(name, work) onLoad[name] = work end }
function getSprite(name) return { name = name, getName = function() return name end, getProperties = function() return { get = function() return "20000" end } end } end
dofile(LUA .. "server/RVFRoadworthy_Pumps.lua")
local ground = {}
local function half(x, y, tile)
    local data, o = {}, { sprite = getSprite("location_shop_fossoil_01_" .. tile) }
    function o:getModData() return data end
    function o:getSprite() return self.sprite end
    function o:getSquare() return ground[x .. "," .. y] end
    function o:setSpriteFromName(name) self.sprite = getSprite(name) end
    function o:transmitModData() end
    function o:transmitUpdatedSpriteToClients() G.count("shown") end
    ground[x .. "," .. y] = { getX = function() return x end, getY = function() return y end, getZ = function() return 0 end,
        getObjects = function() return { size = function() return 1 end, get = function() return o end } end }
    return o
end
local far = 100
function getCell() return { getGridSquare = function(_, x, y)
    if x > far then return nil end
    return ground[x .. "," .. y] or { getObjects = function() return { size = function() return 0 end } end }
end } end
local station = {}
for i = 1, 3 do
    station[#station + 1] = half(i * 5, 11, 12)
    station[#station + 1] = half(i * 5, 10, 13)
end
local function fuels()
    local list = {}
    for i, o in ipairs(station) do list[i] = o:getModData().RVFuel or "-" end
    return table.concat(list, " ")
end
far = 20
for _, o in ipairs(station) do onLoad[o:getSprite():getName()](o) end
R.Pumps.look()
G.same(fuels(), "- - - - - -", "nothing is settled before the whole station is there")
far = 100
R.Pumps.look()
G.same(fuels(), "petrol petrol diesel diesel petrol petrol", "one pump of three sells diesel, both halves of it")
G.same(station[3]:getSprite():getName() .. " " .. station[4]:getSprite():getName(), "rvf_roadworthy_01_0 rvf_roadworthy_01_1", "and looks like it")
G.same(R.Pumps.howMany(1) .. " " .. R.Pumps.howMany(12), "0 6", "a lone pump sells gas, a truck stop half and half")
luck = 0.6
G.same(R.Pumps.howMany(4), 0, "not every station has diesel")

G.finish()
