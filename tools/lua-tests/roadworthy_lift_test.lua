local G = dofile("tools/lua-tests/game.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/media/lua/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(MOD .. "shared/" .. name .. ".lua")
end

local ms = 0
function getTimestampMs() return ms end
function getText(key, a) return (key:gsub("IGUI_RVFRoadworthy_", "")) .. (a and " " .. a or "") end
function getTexture(name) return name end
function getItemNameFromFullType(type) return type end
function ZombRandFloat(low, high) return (low + high) / 2 end
function ZombRand() return 0 end
function getGameTime() return { getWorldAgeHours = function() return 1000 end, getMinutesPerDay = function() return 90 end,
    getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return 9 end } end
function getClimateManager() return { isRaining = function() return false end } end
function addXp() end
Perks = { Mechanics = { getName = function() return "Mechanics" end } }
Fluid, Metabolics = {}, {}
ISBaseTimedAction = { derive = function() return {} end, stop = function() end, new = function(class, character)
    return setmetatable({ character = character }, { __index = class })
end }
SafeHouse = { getSafeHouse = function() return nil end }
IsoDoor = { getGarageDoorIndex = function(object) return object.leaf or -1 end }

local HALL = { name = "mechanic", from = 90, to = 109 }
local squares, things, asphalt, storeys, doors = {}, {}, false, 1, {}
local named = true
local room = { getName = function() return HALL.name end }
local function inside(x, y) return x >= HALL.from and x <= HALL.to and y >= HALL.from and y <= HALL.to end

local nextId = 0
function instanceItem(type)
    nextId = nextId + 1
    local item = { id = nextId, type = type, data = {}, turn = 0 }
    function item:getID() return self.id end
    function item:getFullType() return self.type end
    function item:getModData() return self.data end
    function item:setWorldXRotation() end
    function item:setWorldYRotation() end
    function item:setWorldZRotation(turn) self.turn = turn end
    function item:getWorldZRotation() return self.turn end
    function item:getWorldItem() return self.object end
    function item:setWorldItem(object) self.object = object end
    function item:getContainer() return self.holder end
    return item
end

function G.cell:getGridSquare(x, y, z)
    if z > 0 and not (storeys == 1 and inside(x, y)) then return nil end
    local key = x .. "," .. y .. "," .. z
    if squares[key] then return squares[key] end
    local square = { objects = {} }
    squares[key] = square
    function square:getX() return x end
    function square:getY() return y end
    function square:getZ() return z end
    function square:getRoom() return z == 0 and inside(x, y) and room or nil end
    function square:isOutside() return not inside(x, y) end
    function square:hasFloor() return true end
    function square:isFree() return not things[x .. "," .. y] end
    function square:isWallTo(other) return inside(x, y) ~= inside(other:getX(), other:getY()) end
    function square:getFloor() return { getProperties = function() return { get = function() if asphalt or not inside(x, y) then return "Grass" end return named and "Concrete" or nil end } end } end
    function square:getObjects() return G.list(doors[x .. "," .. y] or {}) end
    function square:getWorldObjects() return G.list(self.objects) end
    function square:transmitRemoveItemFromSquare(object)
        for i, one in ipairs(self.objects) do if one == object then table.remove(self.objects, i) return end end
        error("removed twice")
    end
    function square:AddWorldInventoryItem(item, dx, dy, height)
        if dx == 0 or dy == 0 then error("the game picks a random place for this") end
        local object = { item = item, x = x + dx, y = y + dy, height = height, square = self }
        function object:getItem() return self.item end
        function object:getSquare() return self.square end
        function object:setSquare(to) self.square = to end
        function object:getWorldPosX() return self.square and self.x or error("a lifted thing has no place") end
        function object:getWorldPosY() return self.square and self.y or error("a lifted thing has no place") end
        function object:setOffZ(to) self.height = to end
        function object:setIgnoreRemoveSandbox() end
        function object:transmitCompleteItemToClients() end
        function object:removeFromWorld() end
        function object:removeFromSquare() end
        self.objects[#self.objects + 1], item.object = object, object
    end
    return square
end

local function bag()
    local c = { items = {} }
    function c:add(type, count)
        for _ = 1, count or 1 do
            local item = instanceItem(type)
            self.items[#self.items + 1], item.holder = item, self
        end
    end
    function c:Remove(item)
        for i, one in ipairs(self.items) do if one == item then table.remove(self.items, i) return end end
        error("not in here")
    end
    function c:getAllTypeRecurse(type)
        local list = {}
        for _, item in ipairs(self.items) do if item.type == type then list[#list + 1] = item end end
        return G.list(list)
    end
    function c:getFirstTypeRecurse(type) return self:getAllTypeRecurse(type):get(0) end
    function c:getItemCountRecurse(type) return self:getAllTypeRecurse(type):size() end
    return c
end
function sendRemoveItemFromContainer() end

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
require "RVFRoadworthy/LiftJob"
local R = RVFRW
local Lift, Shop = R.Lift, R.Shop
local power = true
R.Cold.outlet = function() return power and {} or nil end

local pocket = bag()
local dee = { getInventory = function() return pocket end, getPerkLevel = function() return 5 end, getVehicle = function() return nil end,
    getX = function() return 100 end, getY = function() return 100 end, getPlayerNum = function() return 0 end,
    getCurrentSquare = function() return G.cell:getGridSquare(100, 102, 0) end, isTimedActionInstant = function() return false end }
G.players = { dee }
function getPlayer() return dee end

local function vehicle(id, name, x, y, tall)
    local v = { x = x, y = y, nx = 0, ny = 1, data = {}, sounds = {} }
    function v:getId() return id end
    function v:getX() return self.x end
    function v:getY() return self.y end
    function v:getZ() return 0 end
    function v:getModData() return self.data end
    function v:getAreaCenter() return { getX = function() return self.x + self.nx * 2.5 end, getY = function() return self.y + self.ny * 2.5 end } end
    function v:getScript() return { getName = function() return name end, getExtents = function() return { y = function() return tall end } end } end
    function v:getPartById(part) return part ~= "airBrake" and {} or nil end
    function v:getPartCount() return 0 end
    function v:getVehicleTowing() return self.tows end
    function v:getVehicleTowedBy() return nil end
    function v:getMaxPassengers() return 2 end
    function v:getCharacter(seat) return seat == 1 and self.guest or nil end
    function v:getCurrentSpeedKmHour() return 0 end
    function v:playSound(sound) self.sounds[#self.sounds + 1] = sound end
    function v:getEmitter() return { stopSoundByName = function(_, sound) self.sounds[#self.sounds + 1] = "-" .. sound end } end
    return v
end
local car = vehicle(1, "CarNormal", 100.4, 100.9, 1.3)
G.vehicles = { car }
function getVehicleById(id) for _, v in ipairs(G.vehicles) do if v:getId() == id then return v end end end

local raised = {}
function RVFRW_setRaised(v, height) raised[v:getId()] = height end
ISVehicleMenu = { showRadialMenuOutside = function() end, FillMenuOutsideVehicle = function() end, onEnter = function() return "in" end }
ISEnterVehicle, ISAttachTrailerToVehicle = { isValid = function() return true end }, { isValid = function() return true end }
ISInventoryTransferAction, ISGrabItemAction = { isValid = function() return true end }, { isValid = function() return true end }
HaloTextHelper = { addText = function(_, text) G.halo = text end }
R.Server = {}
function R.Server.tellLift(v, up) R.Posts.receive({ id = v:getId(), up = up }) end
R.Client = { send = function(_, command, v) if command == "lowerLift" then Lift.lower(v) else Lift.raise(v) end end }
dofile(MOD .. "client/RVFRoadworthy_Lift.lua")
local function wait(seconds)
    for _ = 1, seconds * 20 do
        ms = ms + 50
        R.Posts.tick()
    end
end

G.same(Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1), "Need", "no lift without its pieces")
pocket:add(Lift.COLUMN)
Lift.place(130, 130, 0, 0, 1)
G.cell:getGridSquare(102, 103, 0):AddWorldInventoryItem(instanceItem(Lift.COLUMN), 0.5, 0.5, 0)
G.cell:getGridSquare(102, 102, 0):AddWorldInventoryItem(instanceItem(Lift.ARM_SET), 0.5, 0.5, 0)
local _, short = Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1)
G.same(short, Lift.PUMP, "one column in the bag and the rest on the floor: only the pump is missing")
pocket:add(Lift.PUMP)
_, short = Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1)
G.same(short, "Base.Wrench, Base.Hammer, Base.NutsBolts x4", "then tools and bolts")
pocket:add("Base.Wrench")
pocket:add("Base.Hammer")
pocket:add("Base.NutsBolts", 6)
G.same(Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1), nil, "with all of it the work can start")
asphalt = true
G.same(Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1), "LiftConcrete", "but only on concrete")
asphalt, named = false, false
G.same(Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1), nil, "which most floors on the map leave unsaid")
things["98,100"] = true
G.same(Lift.WORKS.setUp.why(dee, 100.5, 100.5, 0, 0, 1), "LiftRoom", "and with room for the posts")
G.same(Lift.WORKS.setUp.why(dee, 102.5, 100.5, 0, 0, 1), nil, "two steps aside it fits")
things = {}
G.same(Lift.fits(100.5, 91.5, 0, 0, 1), "LiftRoom", "a wall is in the way too")

G.check(Lift.under(car) == nil, "no lift yet")
G.check(RVFRWLiftJob:new(dee, "setUp", 100.5, 100.5, 0, 0, 1):complete(), "it gets bolted down")
G.same(pocket:getItemCountRecurse(Lift.COLUMN) + pocket:getItemCountRecurse(Lift.PUMP), 0, "the pieces are used")
G.same(pocket:getItemCountRecurse("Base.NutsBolts"), 2, "and four boxes of bolts")
G.same(#(Lift.look(100, 100, 0, 5).pieces[Lift.COLUMN] or {}), 0, "also those from the floor")
G.check(Lift.under(car) ~= nil, "the car stands between the posts")
car.x = 101.4
G.check(Lift.under(car) == nil, "too far to one side it doesn't")
car.x, car.nx, car.ny = 100.4, 0.6, 0.8
G.check(Lift.under(car) == nil, "nor askew")
G.same(R.Posts.offer(dee, car).why, "LiftAskew", "it says why")
car.nx, car.ny, car.y = 0, 1, 102
G.same(R.Posts.offer(dee, car).why, "LiftBack 6", "six feet too far in")
car.y = 99.3
G.same(R.Posts.offer(dee, car).why, "LiftForward 5", "or five feet short")
car.ny = -1
G.same(R.Posts.offer(dee, car).why, "LiftBack 5", "seen from the driver's seat")
car.y = 104
G.same(R.Posts.offer(dee, car), nil, "further off it says nothing")
car.y = 100.9
G.check(Lift.under(car) ~= nil, "backed in is fine")

local offer = R.Posts.offer(dee, car)
G.same(offer.label, "LiftRaise", "the ring offers to raise it")
power = false
G.same(R.Posts.offer(dee, car).why, "LiftPower", "not without power")
power, car.guest = true, {}
G.same(R.Posts.offer(dee, car).why, "LiftInside", "nor with somebody inside")
car.guest = nil
wait(1)
G.same(raised[1], 0, "it stands on the floor")
offer.run()
wait(1)
G.check(raised[1] > 0.2 and raised[1] < 0.6, "then goes up bit by bit: " .. tostring(raised[1]))
G.same(car.sounds[1], "RVFLiftUp", "the pump runs")
wait(5)
local top = 2.44949 - 0.12 - 1.55
G.check(math.abs(raised[1] - top) < 0.001, "and stops under the ceiling at " .. tostring(raised[1]))
G.same(car.sounds[#car.sounds], "RVFLiftLock", "the locks drop in")
local arms = Lift.under(car).arms
G.check(math.abs(arms.object.height * Lift.LEVEL - top) < 0.001, "the arms went along")
G.check(not ISInventoryTransferAction.isValid({ item = arms.item }), "nobody puts a lift in a pocket")
G.same(Lift.WORKS.takeApart.why(dee, 100.5, 100.5, 0), "LiftUp", "or takes it apart under a car")

G.same(ISVehicleMenu.onEnter(dee, car, 0), nil, "nobody climbs in up there")
G.same(G.halo, "LiftComesDown", "it says that it comes down")
G.check(not Lift.isUp(car), "and does")
wait(6)
G.same(raised[1], 0, "all the way")
G.same(ISVehicleMenu.onEnter(dee, car, 0), "in", "then the door opens")

Lift.raise(car)
wait(3)
local seat = dee.getVehicle
dee.getVehicle = function() return car end
wait(8)
G.same(raised[1], 0, "somebody put into the seat by another mod is let down too")
dee.getVehicle = seat

local van = vehicle(2, "Van", 100.5, 100.5, 2.1)
G.vehicles = { van }
wait(2)
Lift.raise(van)
wait(6)
G.same(raised[2], 0, "a van has no room to go up under this ceiling")
storeys = 0
HALL.to = 89
van.x = 100.5
G.same(Lift.height(van), Lift.HIGHEST, "in the open it goes up six feet")
G.vehicles, storeys, HALL.to = { car }, 1, 109

local jobs = R.State.of(car)
G.check(jobs ~= nil, "the car is one of ours to service")
G.check(Shop.lifts(dee, car, "engineOil"), "an oil change uses the lift")
G.check(not Shop.lifts(dee, car, "topUp"), "topping up doesn't")
local job = setmetatable({ character = dee, vehicle = car, job = "engineOil", done = 0 }, { __index = RVFRWJob })
job:serverStart()
G.check(Lift.isUp(car), "starting the job raises the car")
Lift.lower(car)
G.vehicles = {}

G.check(RVFRWLiftJob:new(dee, "takeApart", 100.5, 100.5, 0, 0, 1):complete(), "it comes apart again")
local pieces = Lift.look(100, 100, 0, 4)
G.same(pieces.lift, nil, "the lift is gone")
G.same(#pieces.pieces[Lift.COLUMN] .. #pieces.pieces[Lift.ARM_SET] .. #pieces.pieces[Lift.PUMP], "211", "and lies there in four pieces")

squares, G.modData = {}, {}
dofile(MOD .. "server/RVFRoadworthy_Shops.lua")
local all = {}
function room:getSquares() return G.list(all) end
function room:getRoomDef()
    return { getX = function() return 90 end, getY = function() return 90 end, getZ = function() return 0 end, getArea = function() return 400 end }
end
function G.cell:getRoomList() return G.list({ room }) end
doors["100,110"] = { { leaf = 2, getNorth = function() return true end } }
for x = 90, 99 do for y = 90, 109 do all[#all + 1] = G.cell:getGridSquare(x, y, 0) end end
G.fire("EveryOneMinute")
G.same(G.modData.RVFRoadworthy_Shops["90,90"], nil, "a shop that is only half there waits")
for x = 100, 109 do for y = 90, 109 do all[#all + 1] = G.cell:getGridSquare(x, y, 0) end end
G.fire("EveryOneMinute")
local found = Lift.look(100, 107, 0, 1)
G.check(found.lift ~= nil, "a shop gets its lift behind the garage door")
G.same(math.floor(found.lift.object:getWorldPosX()) .. "," .. math.floor(found.lift.object:getWorldPosY()), "100,107", "three tiles in")
car.x, car.y = 100.5, 107.5
G.check(Lift.under(car) ~= nil, "a car that drives in stands on it")
G.fire("EveryOneMinute")
local count = 0
for _, square in ipairs(all) do for _, object in ipairs(square.objects) do if object.item.type == Lift.ITEM then count = count + 1 end end end
G.same(count, 1, "and only once")
squares, all, doors, G.modData = {}, {}, {}, {}
for x = 90, 109 do for y = 90, 109 do all[#all + 1] = G.cell:getGridSquare(x, y, 0) end end
G.fire("EveryOneMinute")
G.check(Lift.look(100, 100, 0, 12).lift ~= nil, "a shop without garage doors gets one where it fits")
G.finish()
