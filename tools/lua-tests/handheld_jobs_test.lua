local G = dofile("tools/lua-tests/game.lua")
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

local hours = 100
function getGameTime() return { getWorldAgeHours = function() return hours end } end
function getTimestampMs() return 0 end
function getActivatedMods() return { contains = function() return false end } end
function instanceof(thing, class) return type(thing) == "table" and thing.class == class end
function getText(key, ...) return key .. " " .. table.concat({ ... }, " ") end
local told = {}
function triggerEvent(_, _, command, args) told[#told + 1] = { command = command, args = args } end
SandboxVars = {}
PerkFactory = { getPerk = function() return nil end }
ArrayList = { new = function()
    local list = { items = {} }
    function list:size() return #self.items end
    return list
end }
local gone = {}
function getWorld()
    return { getMetaGrid = function() return { getBuildingsIntersecting = function(_, x, y, _, _, found)
        if not gone[x .. "," .. y] then found.items[1] = {} end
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

local function newVehicle(script, x, y, trunk)
    local vehicle = { script = script, x = x, y = y, modData = {}, seats = {}, parts = {}, id = #G.vehicles + 1 }
    for id, capacity in pairs({ TruckBed = trunk or 100, GloveBox = 10, SeatFrontLeft = 20, GasTank = false, Engine = false, Battery = false }) do
        local part = { id = id, condition = 100, container = capacity and newContainer(capacity) or nil }
        function part:getId() return self.id end
        function part:getItemContainer() return self.container end
        function part:setCondition(value) self.condition = value end
        function part:getContainerCapacity() return 60 end
        function part:setContainerContentAmount(amount) self.amount = amount end
        vehicle.parts[#vehicle.parts + 1] = part
        vehicle.parts[id] = part
    end
    function vehicle:getX() return self.x end
    function vehicle:getY() return self.y end
    function vehicle:getSquare() return G.square(math.floor(self.x), math.floor(self.y)) end
    function vehicle:getModData() return self.modData end
    function vehicle:transmitModData() end
    function vehicle:transmitPartModData() end
    function vehicle:transmitPartCondition() end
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
function addVehicleDebug(script, _, _, square) return newVehicle(script, square.x, square.y) end
function getVehicleById(id)
    for _, vehicle in ipairs(G.vehicles) do
        if vehicle.id == id then return vehicle end
    end
end

require "RVFHandheld/Delivery"
local H = RVFHandheld
local Server, Freight, Board = H.Server, H.Freight, H.Server.Board

local function newPlayer(name)
    local player = { x = 0, y = 0, inventory = newContainer(50), modData = {}, name = name }
    function player:getUsername() return self.name end
    function player:getDisplayName() return self.name end
    function player:getInventory() return self.inventory end
    function player:getModData() return self.modData end
    function player:getHoursSurvived() return 5 end
    function player:getDescriptor() return nil end
    function player:isDead() return false end
    function player:getX() return self.x end
    function player:getY() return self.y end
    function player:DistTo(other) return math.sqrt((self.x - other.x) ^ 2 + (self.y - other.y) ^ 2) end
    G.players[#G.players + 1] = player
    return player
end

local function goTo(player, siteId)
    local site = H.siteById[siteId]
    player.x, player.y = site.x2 + 3, site.y2 + 3
end

local function lastNews(what)
    for i = #told, 1, -1 do
        if told[i].command == "jobNews" and told[i].args.what == what then return told[i].args end
    end
end

-- The places
G.same(#H.SITES, 182, "182 places where jobs start and end")
local kinds = {}
for _, site in ipairs(H.SITES) do kinds[site.kind] = (kinds[site.kind] or 0) + 1 end
for _, goods in ipairs(Freight.GOODS) do
    for _, kind in ipairs(goods.from) do G.check(kinds[kind], goods.id .. " starts at a kind of place that exists: " .. kind) end
    for _, kind in ipairs(goods.to) do G.check(kinds[kind], goods.id .. " goes to a kind of place that exists: " .. kind) end
    G.check(WEIGHT[goods.unit] == Freight.UNIT_WEIGHT[goods.unit], goods.id .. " comes in a unit we know")
end
local senders = {}
for _, sender in ipairs(Freight.SENDERS) do senders[sender] = 0 end
for _, want in ipairs(Freight.WANTED) do
    G.check(senders[want.sender], want.id .. " is asked for by a sender we know")
    if not want.perks then senders[want.sender] = senders[want.sender] + 1 end
end
for sender, errands in pairs(senders) do
    G.check(errands > 0 or sender == "dispatch", "an errand can win back the trust of " .. sender)
    G.check(Freight.LOOT[sender], sender .. " has something for a thank-you parcel")
end
local louisville, irvington = H.siteById["muldraugh-fuel-1"], H.siteById["rosewood-food-1"]
G.same(H.roadMiles(louisville, irvington), H.roadMiles(irvington, louisville), "the road is as long both ways")
G.same(H.metersTo(louisville, louisville.x1, louisville.y1), 0, "a building's own corner is no distance away")

-- Pay
local groceries, gasoline = Freight.goodsById.groceries, Freight.goodsById.gasoline
G.check(Freight.haulPay(groceries, "L", 5) > Freight.haulPay(groceries, "M", 5), "a bigger load pays more")
G.check(Freight.haulPay(gasoline, "M", 5) > Freight.haulPay(groceries, "M", 5), "gasoline pays more than groceries")
G.check(Freight.haulPay(groceries, "M", 5, true) > Freight.haulPay(groceries, "M", 5), "a rush pays more")
G.same(Freight.lateShare(10, 9), 1, "on time pays in full")
G.same(Freight.lateShare(10, 22), 0.75, "half a day late loses a quarter")
G.same(Freight.lateShare(10, 34), 0, "a day late loses the job")
local plain = { kind = "haul", pay = 200, due = 10, condition = 100 }
G.same(Freight.payNow(plain, {}, 50, 5), 200, "at normal trust the pay is what the board says")
G.same(Freight.payNow(plain, { jobPay = 0.25 }, 50, 5), 250, "Better Rates adds a quarter at the top rank")
G.same(Freight.payNow(plain, { ownRig = 1 }, 50, 5), 280, "Own Rig adds 40 percent with an own vehicle")
plain.condition = 50
G.same(Freight.payNow(plain, {}, 50, 5), 100, "a load at half condition pays half")

-- The board
local trevor, dana = newPlayer("trevor"), newPlayer("dana")
goTo(trevor, "muldraugh-fuel-1")
Board.everyTenMinutes()
local count = {}
for _, job in pairs(Board.jobs()) do
    count[job.kind] = (count[job.kind] or 0) + 1
    G.check(job.pay > 0 and job.xp > 0 and job.hours > 0 and H.siteById[job.to] ~= nil, "job " .. job.id .. " (" .. job.kind .. ") has pay, XP, time and a place")
end
G.same(count.haul .. " " .. count.wanted .. " " .. count.clear .. " " .. count.tow, "5 3 1 1", "a full board holds five hauls, three errands, a clearing and a recovery")
hours = hours + 100
Board.everyTenMinutes()
local fresh = 0
for _, job in pairs(Board.jobs()) do if job.id > 10 then fresh = fresh + 1 end end
G.same(fresh, 10, "jobs nobody wants make room for new ones")
local muldraugh = H.siteById["muldraugh-fuel-1"]
muldraugh.stands = nil
gone[muldraugh.x1 .. "," .. muldraugh.y1] = true
G.check(not H.siteStands(muldraugh), "a building a map mod took away gets no jobs")
gone, muldraugh.stands = {}, nil

-- A job that is just what the test needs
local function post(job)
    local data = G.modData.RVFHandheldJobs
    job.id, job.state, job.done, job.untilHour = data.nextId, "open", 0, hours + 50
    job.condition, job.hours, job.xp = job.condition or 100, job.hours or 48, job.xp or 100
    data.nextId = data.nextId + 1
    data.jobs[tostring(job.id)] = job
    return job
end
local function haul(more)
    local job = { kind = "haul", goods = "groceries", unit = "Carton", units = 3, from = "muldraugh-food-1", to = "rosewood-food-1", pay = 200, sender = "dispatch" }
    for key, value in pairs(more or {}) do job[key] = value end
    return post(job)
end
local function command(name, player, args) G.fire("OnClientCommand", "RVFHandheld", name, player, args) end
local function record(player) return Server.record(player) end

local job = haul()
command("takeJob", trevor, { id = job.id })
G.same(job.by, "trevor", "a job can be taken")
command("takeJob", dana, { id = job.id })
G.same(job.by, "trevor", "only once")
G.check(not Board.load(trevor, job.id), "nothing to load far from the sender")
goTo(trevor, job.from)
G.check(Board.load(trevor, job.id), "one carton in the hands")
local van = newVehicle("Base.Van", trevor.x + 2, trevor.y, 100)
command("loadUnit", trevor, { id = job.id, vehicle = van.id })
command("loadUnit", trevor, { id = job.id, vehicle = van.id })
G.same(#van.parts.TruckBed.container.items, 2, "two in the trunk of the van, none on a seat")
command("loadUnit", trevor, { id = job.id, vehicle = van.id })
G.same(job.loaded, 3, "never more than the job has")
command("handOver", trevor, { id = job.id })
G.same(job.done, 0, "no hand-over at the wrong place")
goTo(trevor, job.to)
command("handOver", trevor, { id = job.id })
G.same(job.done, 1, "what is here counts, the van is still away")
G.same(lastNews("part").amount, 1, "and the PDA says so")
van.x, van.y = trevor.x + 10, trevor.y
dana.x, dana.y = trevor.x + 5, trevor.y
command("handOver", trevor, { id = job.id })
G.same(record(trevor).cash, 200, "the rest arrives with the van and the job pays")
G.same(record(trevor).jobsDone, 1, "one job done")
G.same(record(trevor).trust.dispatch, 54, "the sender trusts you more")
G.same(record(dana).xp, 50, "a friend who helped gets half the XP")
G.same(#van.parts.TruckBed.container.items, 0, "the cartons are gone from the van")
G.same(Board.job(job.id), nil, "and the job from the board")

-- On the ground, and too heavy
job = haul({ unit = "FreightPallet", goods = "machines", units = 1, perks = { "haul-c1" } })
G.same(Freight.lock(job, {}, 0, 50), "perk", "machines need a perk")
G.same(Board.take(trevor, job.id), false, "the server checks the perk too")
record(trevor).ranks["haul-c1"] = 1
G.check(Board.take(trevor, job.id), "with the perk it can be taken")
goTo(trevor, job.from)
G.check(not Board.load(trevor, job.id), "a pallet is too heavy for the hands")
G.check(lastNews("noRoom"), "and the PDA says there is no room")
van.x, van.y = trevor.x + 2, trevor.y
G.check(Board.load(trevor, job.id, van.id), "the van takes it")
goTo(trevor, job.to)
local pallet = van.parts.TruckBed.container.items[1]
van.parts.TruckBed.container:Remove(pallet)
G.square(trevor.x + 4, trevor.y, 0):AddWorldInventoryItem(pallet)
command("handOver", trevor, { id = job.id })
G.same(record(trevor).jobsDone, 2, "a pallet set down beside the building counts")
G.same(#G.square(trevor.x + 4, trevor.y, 0).objects, 0, "and is taken inside")

-- Hits, being late and giving up
job = haul({ fragile = 2 })
Board.take(trevor, job.id)
command("hitFreight", trevor, { ids = { job.id }, hardness = 5 })
G.same(job.condition, 90, "a hit costs a fragile load twice as much")
command("hitFreight", trevor, { ids = { job.id }, hardness = 9999 })
G.same(job.condition, 60, "one hit has a limit")
command("hitFreight", dana, { ids = { job.id }, hardness = 5 })
G.same(job.condition, 60, "nobody else can damage it")
command("giveBackJob", trevor, { id = job.id })
G.same(record(trevor).trust.dispatch, 55, "giving a job back costs a little trust")
job = haul()
Board.take(trevor, job.id)
hours = job.due + 25
Board.everyTenMinutes()
G.same(Board.job(job.id), nil, "a day late and the job is lost")
G.check(lastNews("lost"), "and the PDA says so")
G.same(record(trevor).trust.dispatch, 47, "that costs trust")

-- Three at once, trust
for _ = 1, 3 do Board.take(dana, haul().id) end
G.same(Board.take(dana, haul().id), false, "three jobs at once are the most")
record(trevor).trust.dispatch = 5
job = haul({ minTrust = 10 })
G.same(Board.take(trevor, job.id), false, "a sender who was robbed hands out no more loads")
record(trevor).trust.dispatch = 50

-- Opening a load
job = haul()
Board.take(trevor, job.id)
goTo(trevor, job.from)
Board.load(trevor, job.id)
local carton = trevor.inventory.items[#trevor.inventory.items]
G.same(carton.name, "UI_RVFHandheld_Unit UI_RVFHandheld_goods_groceries  Rosewood", "a carton is named after what and where")
local before = #trevor.inventory.items
command("breakSeal", trevor, { item = carton.id })
G.check(#trevor.inventory.items >= before + 1, "a broken seal gives what is inside")
G.same(job.units, 2, "the job has one carton less")
G.same(job.pay, 133, "and pays less")
G.same(record(trevor).trust.dispatch, 40, "the sender remembers")
command("giveBackJob", trevor, { id = job.id })

-- Errands
job = post({ kind = "wanted", want = "bandages", units = 3, to = "muldraugh-medical-1", pay = 60, sender = "relief" })
Board.take(trevor, job.id)
goTo(trevor, job.to)
trevor.inventory.items = {}
local kept = trevor.inventory:AddItem("Base.Bandage")
kept.favorite = true
trevor.inventory:AddItem("Base.Bandage")
command("handOver", trevor, { id = job.id })
G.same(job.done, 1, "one bandage handed in")
G.same(trevor.inventory.items[1], kept, "a favorite stays")
for _ = 1, 4 do trevor.inventory:AddItem("Base.AlcoholBandage") end
command("handOver", trevor, { id = job.id })
G.same(#trevor.inventory.items, 3, "no more taken than were asked for")
G.same(Board.job(job.id), nil, "the errand is done")

-- Clearing
job = post({ kind = "clear", units = 2, to = "muldraugh-church-1", pay = 70, sender = "watch" })
Board.take(trevor, job.id)
goTo(trevor, job.to)
local zombie = { getX = function() return trevor.x end, getY = function() return trevor.y end }
Server.jobKill({ getX = function() return 0 end, getY = function() return 0 end })
Server.jobKill(zombie)
command("handOver", trevor, { id = job.id })
G.same(job.done, 1, "only zombies near the place count")
Server.jobKill(zombie)
Server.jobKill(zombie)
local cash = record(trevor).cash
command("handOver", trevor, { id = job.id })
G.check(record(trevor).cash > cash, "a cleared place pays")

-- Recovery
job = post({ kind = "tow", vehicle = "Base.NoSuchCar", units = 1, from = "muldraugh-food-1", to = "muldraugh-garage-1", pay = 150, sender = "wreckers", perks = { "haul-c1" } })
Board.take(trevor, job.id)
trevor.x, trevor.y = 0, 0
Board.everyMinute()
G.same(job.truck, nil, "no wreck while nobody is near")
goTo(trevor, job.from)
Board.everyMinute()
G.check(job.truck, "the broken-down car waits when you get there")
G.same(G.logged("stopped until the next start"), 0, "without an error")
local wreck = H.Yard.ofJob(job.id)
G.same(wreck.script, "Base.CarNormal", "another car stands in for one the game doesn't have")
G.same(wreck.parts.Battery.condition .. " " .. wreck.parts.GasTank.amount, "0 0", "it does not drive on its own")
G.check(H.metersTo(H.siteById[job.from], wreck.x, wreck.y) > 0, "it stands outside")
Board.everyMinute()
G.same(#G.vehicles, 2, "only one wreck")
goTo(trevor, job.to)
command("handOver", trevor, { id = job.id })
G.check(Board.job(job.id), "no pay without the car")
wreck.x, wreck.y = trevor.x + 3, trevor.y
wreck.parts.TruckBed.container:AddItem("Base.Axe")
command("handOver", trevor, { id = job.id })
G.same(Board.job(job.id), nil, "the garage takes the car")
G.same(#G.vehicles, 1, "and it is gone")
G.same(#wreck:getSquare().objects, 1, "what lay in its trunk stays behind")
G.same(record(trevor).trust.wreckers, 54, "no trust lost over a truck")

-- A lent truck
job = haul({ lent = true })
Board.take(trevor, job.id)
goTo(trevor, job.from)
Board.everyMinute()
local truck = H.Yard.ofJob(job.id)
G.same(truck.script, "Base.StepVan", "a lent truck waits at the sender")
G.same(trevor.inventory.items[#trevor.inventory.items].fullType, "Base.CarKey", "and you have its key")
for _ = 1, 3 do Board.load(trevor, job.id, truck.id) end
G.same(job.loaded, 3, "all three in the truck")
goTo(trevor, job.to)
truck.x, truck.y, truck.seats[0] = trevor.x + 3, trevor.y, trevor
command("handOver", trevor, { id = job.id })
G.check(lastNews("stepOut") and Board.job(job.id), "step out before the truck goes back")
truck.seats[0] = nil
command("handOver", trevor, { id = job.id })
G.same(H.Yard.ofJob(job.id), nil, "then truck and load are taken over")
G.same(record(trevor).trust.dispatch, 41, "a truck brought back costs nothing")

-- Money
record(trevor).cash = 150
command("takeCash", trevor)
command("takeCash", trevor)
G.same(record(trevor).cash, 50, "money comes out in bundles of 100")
G.same(trevor.inventory.items[#trevor.inventory.items].fullType, "Base.MoneyBundle", "as the game's own bundle")

G.finish()
