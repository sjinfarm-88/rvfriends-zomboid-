if isClient() then return end
require "RVFHandheld/Board"
require "RVFHandheld/Yard"

local H = RVFHandheld
local Server, Freight, Yard = H.Server, H.Freight, H.Yard
local Board = Server.Board

local SITE_REACH, FLOOR_REACH, FLOOR_LEVELS = 30, 12, 1
local LOAD_REACH = 15
local KILL_REACH, SPAWN_REACH = 90, 60
local HELPER_REACH, HELPER_SHARE = 40, 0.5
local MOST_HIT, WORST_CONDITION = 15, 20
local THANKS_TRUST, THANKS_ITEMS = 60, 3
local TRUCK_FUEL = 0.5

local function myJob(player, id)
    local job = Board.job(id)
    return job and job.state == "taken" and job.by == H.nameOf(player) and job or nil
end

local function isAt(player, siteId)
    return H.metersTo(H.siteById[siteId], player:getX(), player:getY()) <= SITE_REACH
end

local function newUnit(job)
    local unit = instanceItem("RVFHandheld." .. job.unit)
    unit:getModData().RVFHandheldJob = job.id
    unit:setName(getText("UI_RVFHandheld_Unit", getText("UI_RVFHandheld_goods_" .. job.goods), H.siteById[job.to].town.name))
    return unit
end

local function put(container, item)
    container:AddItem(item)
    if isServer() then sendAddItemToContainer(container, item) end
end

local function take(container, item)
    container:Remove(item)
    if isServer() then sendRemoveItemFromContainer(container, item) end
end

local function holdFor(player, vehicle, weight)
    local best, most = nil, 0
    for _, container in ipairs(Yard.holds(vehicle)) do
        local free = container:getFreeCapacity(player)
        if free > most and container:hasRoomFor(player, weight) then best, most = container, free end
    end
    return best
end

-- vehicleId nil puts the unit into the player's own hands
function Board.load(player, id, vehicleId)
    local job = myJob(player, id)
    if not job or job.kind ~= "haul" or (job.loaded or 0) >= job.units or not isAt(player, job.from) then return false end
    local vehicle = vehicleId and getVehicleById(vehicleId)
    if vehicle and player:DistTo(vehicle) > LOAD_REACH then return false end
    local weight = Freight.UNIT_WEIGHT[job.unit]
    local container = player:getInventory()
    if vehicleId then container = vehicle and holdFor(player, vehicle, weight) end
    if not container or not container:hasRoomFor(player, weight) then
        Board.tell(player, "noRoom", job)
        return false
    end
    put(container, newUnit(job))
    job.loaded = (job.loaded or 0) + 1
    Board.send(player)
    return true
end

local function isUnitOf(job, item)
    return item:getModData().RVFHandheldJob == job.id and item:getFullType() == "RVFHandheld." .. job.unit
end

local function isWanted(job, item)
    if item:isFavorite() or item:isEquipped() then return false end
    for _, fullType in ipairs(Freight.wantedById[job.want].items) do
        if item:getFullType() == fullType then return true end
    end
    return false
end

local function collect(found, container, fits, most)
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if #found >= most then return end
        if fits(item) then
            found[#found + 1] = { item = item, container = container }
        elseif instanceof(item, "InventoryContainer") then
            collect(found, item:getInventory(), fits, most)
        end
    end
end

local function collectFloor(found, site, player, fits, most)
    local cell = getCell()
    local px, py = math.floor(player:getX()), math.floor(player:getY())
    for z = 0, FLOOR_LEVELS do
        for x = px - FLOOR_REACH, px + FLOOR_REACH do
            for y = py - FLOOR_REACH, py + FLOOR_REACH do
                local square = cell:getGridSquare(x, y, z)
                local objects = square and square:getWorldObjects()
                for i = 0, objects and objects:size() - 1 or -1 do
                    local object = objects:get(i)
                    if #found < most and fits(object:getItem()) then found[#found + 1] = { item = object:getItem(), object = object, square = square } end
                end
            end
        end
    end
end

-- Everything of the job that stands at the place: carried, in or on any vehicle there, or on the ground
function Board.found(player, job)
    local most, site, found = job.units - job.done, H.siteById[job.to], {}
    if job.kind == "wanted" then
        collect(found, player:getInventory(), function(item) return isWanted(job, item) end, most)
        return found
    end
    local function fits(item) return isUnitOf(job, item) end
    for _, vehicle in ipairs(Yard.near(site, SITE_REACH)) do
        for _, container in ipairs(Yard.holds(vehicle)) do collect(found, container, fits, most) end
    end
    collect(found, player:getInventory(), fits, most)
    collectFloor(found, site, player, fits, most)
    return found
end

local function clearAway(found)
    for _, entry in ipairs(found) do
        if entry.object then
            entry.square:transmitRemoveItemFromSquare(entry.object)
            entry.object:removeFromWorld()
            entry.object:removeFromSquare()
        else
            take(entry.container, entry.item)
        end
    end
end

local function thank(player, job, trust)
    if trust < THANKS_TRUST then return end
    local loot = Freight.LOOT[job.sender]
    for _ = 1, THANKS_ITEMS do Server.give(player, loot[ZombRand(#loot) + 1]) end
end

local function reward(player, job)
    local record = Server.record(player)
    local trust = Server.trust(record, job.sender)
    local now = Server.hoursNow()
    local pay = Freight.payNow(job, H.bonusesOf(player), trust, now)
    Server.pay(player, pay)
    Server.addXp(player, job.xp, "job")
    for _, other in ipairs(H.livingPlayers()) do
        if other ~= player and other:DistTo(player) <= HELPER_REACH then Server.addXp(other, job.xp * HELPER_SHARE, "job") end
    end
    record.jobsDone = (record.jobsDone or 0) + 1
    local late = Freight.lateShare(job.due, now) < 1
    Board.tell(player, "paid", job, pay)
    thank(player, job, trust)
    Board.finish(job, player, late and "late" or "done")
end

local function truckAtPlace(job)
    local truck = Yard.ofJob(job.id)
    return truck and H.metersTo(H.siteById[job.to], truck:getX(), truck:getY()) <= SITE_REACH and truck or nil
end

local function refuse(player, job, why)
    Board.tell(player, why, job)
    return false
end

local function handOverTow(player, job)
    local vehicle = truckAtPlace(job)
    if not vehicle then return refuse(player, job, "nothingHere") end
    if not Yard.isEmpty(vehicle) then return refuse(player, job, "stepOut") end
    Yard.takeAway(vehicle)
    job.done, job.truckBack = 1, true
    reward(player, job)
    return true
end

local function handOverGoods(player, job)
    local found = Board.found(player, job)
    if #found == 0 then return refuse(player, job, "nothingHere") end
    local isLast = job.done + #found >= job.units
    local truck = isLast and job.truck and truckAtPlace(job)
    if truck and not Yard.isEmpty(truck) then return refuse(player, job, "stepOut") end
    clearAway(found)
    job.done = job.done + #found
    if truck then
        Yard.takeAway(truck)
        job.truckBack = true
    end
    if isLast then
        reward(player, job)
    else
        Board.tell(player, "part", job, #found)
        Board.send(player)
    end
    return true
end

function Board.handOver(player, id)
    local job = myJob(player, id)
    if not job or not isAt(player, job.to) then return false end
    if job.kind == "tow" then return handOverTow(player, job) end
    if job.kind ~= "clear" then return handOverGoods(player, job) end
    if job.done < job.units then return false end
    reward(player, job)
    return true
end

function Board.hit(player, ids, hardness)
    if type(ids) ~= "table" then return end
    for _, id in ipairs(ids) do
        local job = myJob(player, id)
        if job and job.kind == "haul" then
            local loss = H.clamp(tonumber(hardness) or 0, 0, MOST_HIT) * (job.fragile or 1)
            job.condition = math.max(WORST_CONDITION, job.condition - loss)
        end
    end
    Board.send(player)
end

local function whereIs(player, itemId)
    return player:getInventory():getItemWithIDRecursiv(itemId)
end

function Board.breakSeal(player, itemId)
    local item = whereIs(player, itemId)
    local jobId = item and item:getModData().RVFHandheldJob
    if not jobId or not item:getFullType():find("^RVFHandheld%.") then return false end
    local job = Board.job(jobId)
    local record = Server.record(player)
    local loot = Freight.LOOT[job and job.sender or "dispatch"]
    take(item:getContainer(), item)
    for _ = 1, 2 + ZombRand(3) do Server.give(player, loot[ZombRand(#loot) + 1]) end
    if job then
        Server.changeTrust(record, job.sender, "opened")
        job.units = job.units - 1
        job.loaded = math.max(0, (job.loaded or 1) - 1)
        job.pay = math.floor(job.pay * job.units / (job.units + 1))
        if job.units <= job.done then Board.finish(job, player, "lost") end
    end
    Board.sendAll()
    return true
end

function Server.jobKill(zombie)
    for _, job in pairs(Board.jobs()) do
        if job.kind == "clear" and job.state == "taken" and job.done < job.units
            and H.metersTo(H.siteById[job.to], zombie:getX(), zombie:getY()) <= KILL_REACH then
            job.done = job.done + 1
            for _, player in ipairs(H.players()) do
                if H.nameOf(player) == job.by then Board.send(player) end
            end
        end
    end
end

local function takerNear(job, site)
    for _, player in ipairs(H.livingPlayers()) do
        if H.nameOf(player) == job.by and H.metersTo(site, player:getX(), player:getY()) <= SPAWN_REACH then return player end
    end
    return nil
end

local function giveKey(player, truck)
    local key = truck:createVehicleKey()
    if key then put(player:getInventory(), key) end
end

local function parkFor(job)
    local site = H.siteById[job.from]
    local player = takerNear(job, site)
    if not player or not Yard.isLoaded(site) then return end
    local script = Yard.firstKnown(job.kind == "tow" and { job.vehicle, "Base.CarNormal" } or Freight.LENT_TRUCKS)
    local vehicle = script and Yard.park(script, site, job.id)
    job.parkTries = (job.parkTries or 0) + 1
    if not vehicle then return end
    if job.kind == "tow" then
        Yard.killEngine(vehicle)
    else
        Yard.setTank(vehicle, TRUCK_FUEL)
        giveKey(player, vehicle)
    end
    job.truck = { x = math.floor(vehicle:getX()), y = math.floor(vehicle:getY()) }
    H.log("job " .. job.id .. ": " .. script .. " parked at " .. job.truck.x .. "," .. job.truck.y)
    Board.sendAll()
end

local PARK_TRIES = 10

function Board.everyMinute()
    for _, job in pairs(Board.jobs()) do
        if job.state == "taken" and (job.lent or job.kind == "tow") then
            if not job.truck and (job.parkTries or 0) < PARK_TRIES then
                H.guard("park a vehicle for a job", function() parkFor(job) end)
            elseif job.truck then
                local vehicle = Yard.ofJob(job.id)
                if vehicle then job.truck.x, job.truck.y = math.floor(vehicle:getX()), math.floor(vehicle:getY()) end
            end
        end
    end
end

local commands = {}
function commands.jobs(player) Board.send(player) end
function commands.takeJob(player, args) Board.take(player, args.id) end
function commands.giveBackJob(player, args) Board.giveBack(player, args.id) end
function commands.loadUnit(player, args) Board.load(player, args.id, args.vehicle) end
function commands.handOver(player, args) Board.handOver(player, args.id) end
function commands.hitFreight(player, args) Board.hit(player, args.ids, args.hardness) end
function commands.breakSeal(player, args) Board.breakSeal(player, args.item) end
function commands.takeCash(player) Board.takeCash(player) end

Server.listen(commands)
Events.EveryOneMinute.Add(Board.everyMinute)
