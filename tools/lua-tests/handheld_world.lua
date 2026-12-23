-- A small world for the PDA's server side: containers, squares, vehicles and players
local G = dofile("tools/lua-tests/game.lua")
local W = { G = G }
local MOD = "mods/Careers/RVFHandheld/42/media/lua/"

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    for _, side in ipairs({ "shared/", "server/" }) do
        local file = io.open(MOD .. side .. name .. ".lua")
        if file then
            file:close()
            dofile(MOD .. side .. name .. ".lua")
        end
    end
end

W.hours = 100
function getGameTime() return { getWorldAgeHours = function() return W.hours end } end
function getTimestampMs() return 0 end
function getActivatedMods() return { contains = function() return false end } end
function instanceof(thing, class) return type(thing) == "table" and thing.class == class end
function getText(key, ...) return key .. " " .. table.concat({ ... }, " ") end
local told = {}
W.told = told
function triggerEvent(_, _, command, args) told[#told + 1] = { command = command, args = args } end
SandboxVars = {}
PerkFactory = { getPerk = function() return nil end }
ArrayList = { new = function()
    local list = { items = {} }
    function list:size() return #self.items end
    function list:get(i) return self.items[i + 1] end
    return list
end }
W.gone = {}
function getWorld()
    return { getMetaGrid = function() return { getBuildingsIntersecting = function(_, x, y, _, _, found)
        if not W.gone[x .. "," .. y] then found.items[1] = { isHasBeenVisited = function() return W.visited end } end
    end } end }
end
function sendRemoveItemFromContainer() end
function ZombRandFloat(low) return low end
IsoDirections = { N = "N" }
local missingItems = {}
local vehicleSizes = { ["Base.StepVan"] = { 2.2, 5.5 }, ["Base.Van"] = { 2, 5 }, ["Base.CarNormal"] = { 2, 4.5 } }
function getScriptManager()
    return {
        FindItem = function(_, name) return not missingItems[name] and {} or nil end,
        getVehicle = function(_, name)
            local size = vehicleSizes[name]
            return size and { getExtents = function() return { x = function() return size[1] end, z = function() return size[2] end } end } or nil
        end,
    }
end

local WEIGHT = { Carton = 15, FreightSack = 15, FreightDrum = 20, FreightCooler = 10, FreightPallet = 60 }
W.WEIGHT = WEIGHT
local nextItem = 0

function instanceItem(fullType)
    nextItem = nextItem + 1
    local item = { id = nextItem, fullType = fullType, modData = {}, weight = WEIGHT[fullType:match("%.(.+)")] or 0.1 }
    function item:getFullType() return self.fullType end
    function item:getModData() return self.modData end
    function item:setName(name) self.name = name end
    function item:isFavorite() return self.favorite == true end
    function item:isEquipped() return false end
    function item:getContainer() return self.container end
    return item
end

local function newContainer(capacity)
    local container = { items = {} }
    local function weight()
        local sum = 0
        for _, item in ipairs(container.items) do sum = sum + item.weight end
        return sum
    end
    function container:AddItem(item)
        if type(item) == "string" then item = instanceItem(item) end
        item.container = self
        self.items[#self.items + 1] = item
        return item
    end
    function container:Remove(item)
        for i, other in ipairs(self.items) do
            if other == item then return table.remove(self.items, i) end
        end
        error("the item is not in this container")
    end
    function container:getItems() return G.list(self.items) end
    function container:getFreeCapacity() return capacity - weight() end
    function container:hasRoomFor(_, more) return weight() + more <= capacity end
    function container:getItemWithIDRecursiv(id)
        for _, item in ipairs(self.items) do
            if item.id == id then return item end
        end
        return nil
    end
    return container
end

local world = {}
G.square = function(x, y, z)
    local key = x .. "," .. y .. "," .. (z or 0)
    if world[key] == nil then
        local square = { x = x, y = y, objects = {} }
        function square:isFree() return true end
        function square:isOutside() return not self.room end
        function square:getRoom() return self.room end
        function square:HasStairs() return false end
        function square:getVehicleContainer() return nil end
        function square:getWorldObjects() return G.list(self.objects) end
        function square:AddWorldInventoryItem(item)
            self.objects[#self.objects + 1] = { getItem = function() return item end, removeFromWorld = function() end, removeFromSquare = function() end }
        end
        function square:transmitRemoveItemFromSquare(object)
            for i, other in ipairs(self.objects) do
                if other == object then table.remove(self.objects, i) end
            end
        end
        world[key] = square
    end
    return world[key]
end

local nextVehicle = 0

function W.newVehicle(script, x, y, trunk)
    nextVehicle = nextVehicle + 1
    local vehicle = { script = script, x = x, y = y, modData = {}, seats = {}, parts = {}, id = nextVehicle }
    for id, capacity in pairs({ TruckBed = trunk or 100, GloveBox = 10, SeatFrontLeft = 20, GasTank = false, Engine = false, Battery = false, TireFrontLeft = false, TireFrontRight = false,
        TireRearLeft = false, TireRearRight = false, BrakeFrontLeft = false }) do
        local part = { id = id, condition = 100, container = capacity and newContainer(capacity) or nil }
        function part:getId() return self.id end
        function part:getItemContainer() return self.container end
        function part:setCondition(value) self.condition = value end
        function part:getCondition() return self.condition end
        function part:getInventoryItem() return not self.empty and { getID = function() return self.tire or self.id end, getCurrentUsesFloat = function() return self.charge or 1 end } or nil end
        function part:getContainerContentAmount() return self.amount or 0 end
        function part:getContainerCapacity() return 60 end
        function part:setContainerContentAmount(amount) self.amount = amount end
        vehicle.parts[#vehicle.parts + 1] = part
        vehicle.parts[id] = part
    end
    function vehicle:getSqlId() return self.id end
    function vehicle:getScriptName() return self.script end
    function vehicle:getRemainingFuelPercentage() return self.fuel or 50 end
    function vehicle:getDriver() return self.seats[0] end
    function vehicle:getX() return self.x end
    function vehicle:getY() return self.y end
    function vehicle:getSquare() return G.square(math.floor(self.x), math.floor(self.y)) end
    function vehicle:getModData() return self.modData end
    function vehicle:transmitModData() end
    function vehicle:transmitPartModData() end
    function vehicle:transmitPartCondition() end
    function vehicle:updatePartStats() end
    function vehicle:getPartCount() return #self.parts end
    function vehicle:getPartByIndex(i) return self.parts[i + 1] end
    function vehicle:getPartById(id) return self.parts[id] end
    function vehicle:getMaxPassengers() return 2 end
    function vehicle:getCharacter(seat) return self.seats[seat] end
    function vehicle:createVehicleKey() return instanceItem("Base.CarKey") end
    function vehicle:permanentlyRemove()
        for i, other in ipairs(G.vehicles) do
            if other == self then table.remove(G.vehicles, i) end
        end
    end
    G.vehicles[#G.vehicles + 1] = vehicle
    return vehicle
end
function addVehicleDebug(script, _, _, square) return W.newVehicle(script, square.x, square.y) end
function getVehicleById(id)
    for _, vehicle in ipairs(G.vehicles) do
        if vehicle.id == id then return vehicle end
    end
end

function W.newPlayer(name)
    local player = { x = 0, y = 0, inventory = newContainer(50), modData = {}, name = name, class = "IsoPlayer" }
    function player:getUsername() return self.name end
    function player:getDisplayName() return self.name end
    function player:getInventory() return self.inventory end
    function player:getModData() return self.modData end
    function player:getHoursSurvived() return 5 end
    function player:getDescriptor() return nil end
    function player:getVehicle() return self.vehicle end
    function player:isDead() return false end
    function player:getX() return self.x end
    function player:getY() return self.y end
    function player:DistTo(other) return math.sqrt((self.x - other.x) ^ 2 + (self.y - other.y) ^ 2) end
    G.players[#G.players + 1] = player
    return player
end

function W.command(name, player, args) G.fire("OnClientCommand", "RVFHandheld", name, player, args or {}) end

function W.lastTold(command)
    for i = #told, 1, -1 do
        if told[i].command == command then return told[i].args end
    end
end

return W
