require "TimedActions/ISBaseTimedAction"
require "RVFHandheld/State"
require "RVFHandheld/Freight"

local H = RVFHandheld
local State, Freight = H.State, H.Freight
if H.Work then return end

local Work = { jobs = {}, mine = {}, trust = {}, cash = 0, done = 0, signs = {}, tips = {}, forecast = {}, vehicles = {} }
H.Work = Work

local SITE_REACH, VEHICLE_REACH, MOST_VEHICLES = 30, 12, 3
local LOAD_TIME, HAND_OVER_TIME = { FreightPallet = 220 }, 100
local USUAL_LOAD_TIME = 70
local HIT_CHECK_MS, HARD_HIT, KMH_PER_POINT = 100, 14, 6
local NOTICE_MS = 6000
local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

function H.siteName(site)
    return H.text("Place", H.text("site_" .. site.kind), site.town.name)
end

function H.miles(meters)
    return string.format("%.1f", meters / 1609)
end

function H.money(amount)
    return "$" .. H.groupDigits(amount)
end

function H.degrees(celsius)
    if getCore():getOptionDisplayAsCelsius() then return H.text("Celsius", tostring(math.floor(celsius + 0.5))) end
    return H.text("Fahrenheit", tostring(math.floor(celsius * 9 / 5 + 32.5)))
end

function H.direction(dx, dy, isShort)
    local eighth = math.floor(math.deg(math.atan2(dx, -dy)) / 45 + 0.5)
    return H.text((isShort and "CompassShort_" or "Compass_") .. COMPASS[(eighth + 8) % 8 + 1])
end

function H.timeLeft(hours)
    if hours <= 0 then return H.text("Late") end
    if hours < 1 then return H.text("MinutesLeft", tostring(math.max(1, math.floor(hours * 60)))) end
    if hours < 48 then return H.text("HoursLeft", tostring(math.floor(hours))) end
    return H.text("DaysLeft", tostring(math.floor(hours / 24)))
end

function Work.title(job)
    if job.kind == "haul" then return H.text("goods_" .. job.goods) end
    if job.kind == "wanted" then return H.text("want_" .. job.want) end
    return H.text("job_" .. job.kind)
end

function Work.icon(job)
    if job.kind == "haul" then return "goods-" .. job.goods end
    if job.kind == "wanted" then return "want-" .. job.want end
    return "job-" .. job.kind
end

function Work.vehicleName(script)
    local known, short = getScriptManager():getVehicle(script), script:match("([^%.]+)$")
    local model = known and known:getCarModelName() or short
    return getTextOrNull("IGUI_VehicleName" .. model) or short
end

function Work.isMine(job)
    return job.state == "taken" and job.by == H.nameOf(H.player())
end

function Work.nextStop(job)
    local from, to = H.siteById[job.from], H.siteById[job.to]
    if not from or job.state == "open" then return from or to end
    if job.kind == "haul" then return (job.loaded or 0) < job.units and job.done == 0 and from or to end
    if not job.truck or H.metersTo(from, job.truck.x, job.truck.y) < SITE_REACH * 2 then return from end
    return to
end

function Work.metersFromMe(x, y)
    local player = H.player()
    return math.sqrt((x - player:getX()) ^ 2 + (y - player:getY()) ^ 2)
end

function Work.whereToShort(stop)
    local player, meters = H.player(), Work.metersFromMe(stop.x, stop.y)
    if meters < SITE_REACH then return H.text("Here") end
    return H.text("Away", H.miles(meters), (H.direction(stop.x - player:getX(), stop.y - player:getY(), true)))
end

function Work.whereTo(stop)
    local player, meters = H.player(), Work.metersFromMe(stop.x, stop.y)
    if meters < SITE_REACH then return H.text("Here") end
    return H.text("Away", H.miles(meters), H.direction(stop.x - player:getX(), stop.y - player:getY()))
end

local function sortJobs()
    local rank = function(job) return Work.isMine(job) and 0 or job.state == "open" and 1 or 2 end
    for _, job in ipairs(Work.jobs) do
        local stop = Work.nextStop(job)
        job.order = rank(job) * 1000000 + Work.metersFromMe(stop.x, stop.y)
    end
    table.sort(Work.jobs, function(a, b) return a.order < b.order end)
end

local ASK_AGAIN_MS, askedAt = 1000, 0

function Work.refresh()
    if not State.ready or getTimestampMs() - askedAt < ASK_AGAIN_MS then return end
    askedAt = getTimestampMs()
    State.send("jobs")
    State.send("places")
    State.send("garage")
end

function Work.find(id)
    for _, job in ipairs(Work.jobs) do
        if job.id == id then return job end
    end
    return nil
end

local receive = {}

local function isKnown(job)
    for _, id in ipairs(job.perks or {}) do
        if not H.perkById[id] then return false end
    end
    if not H.siteById[job.to] or job.from and not H.siteById[job.from] then return false end
    if job.kind == "haul" then return Freight.goodsById[job.goods] ~= nil and Freight.UNIT_WEIGHT[job.unit] ~= nil end
    return job.kind ~= "wanted" or Freight.wantedById[job.want] ~= nil
end

function receive.jobs(args)
    Work.jobs, Work.mine, Work.trust = {}, {}, args.trust
    Work.cash, Work.done, Work.ready = args.cash, args.jobsDone, true
    for _, job in ipairs(args.jobs) do
        if isKnown(job) then Work.jobs[#Work.jobs + 1] = job end
    end
    sortJobs()
    for _, job in ipairs(Work.jobs) do
        if Work.isMine(job) then Work.mine[#Work.mine + 1] = job end
    end
end

function receive.jobNews(args)
    local job = args.job
    local amount = args.what == "paid" and H.money(args.amount) or tostring(args.amount or "")
    local text = H.text("news_" .. args.what, Work.title(job), amount, tostring(job.units - job.done))
    Work.notice = { text = text, at = getTimestampMs() }
    State.tell(text)
    if args.what == "noRoom" and Work.isLoading then ISTimedActionQueue.clear(H.player()) end
end

function receive.places(args)
    Work.signs, Work.tips, Work.forecast = args.signs, args.tips, args.forecast
end

function receive.garage(args)
    Work.vehicles, Work.base = args.vehicles, args.base
end

function receive.tip(args)
    local site = H.siteById[args.site]
    if site then State.tell(H.text("TipHeard", H.siteName(site))) end
end

State.listen(receive)

function Work.noticeNow()
    local notice = Work.notice
    return notice and getTimestampMs() - notice.at < NOTICE_MS and notice.text or nil
end

function Work.take(job) State.send("takeJob", { id = job.id }) end
function Work.giveBack(job) State.send("giveBackJob", { id = job.id }) end

function Work.isAt(siteId)
    local site, player = H.siteById[siteId], H.player()
    return site ~= nil and player ~= nil and H.metersTo(site, player:getX(), player:getY()) <= SITE_REACH
end

function Work.canLoad(job)
    return job.kind == "haul" and Work.isMine(job) and (job.loaded or 0) < job.units and Work.isAt(job.from) and not H.player():getVehicle()
end

function Work.canHandOver(job)
    if not Work.isMine(job) or not Work.isAt(job.to) or H.player():getVehicle() then return false end
    return job.kind ~= "clear" or job.done >= job.units
end

local function room(vehicle)
    local most = 0
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local container = part:getItemContainer()
        if container and not part:getId():find("Glove") and not part:getId():find("Seat") then
            most = most + container:getFreeCapacity(H.player())
        end
    end
    return math.floor(most)
end

function Work.vehiclesNear()
    local player, each, out = H.player(), getCell():getVehicles():iterator(), {}
    while each:hasNext() do
        local vehicle = each:next()
        local far = player:DistTo(vehicle)
        if far <= VEHICLE_REACH then
            local free = room(vehicle)
            if free > 0 then out[#out + 1] = { id = vehicle:getId(), name = Work.vehicleName(vehicle:getScriptName()), room = free, far = far } end
        end
    end
    table.sort(out, function(a, b) return a.far < b.far end)
    for i = #out, MOST_VEHICLES + 1, -1 do out[i] = nil end
    return out
end

local FreightAction = ISBaseTimedAction:derive("RVFHandheldFreightAction")

function FreightAction:isValid()
    local job = Work.find(self.jobId)
    return job ~= nil and (self.isLoad and Work.canLoad(job) or not self.isLoad and Work.canHandOver(job))
end

function FreightAction:start()
    self:setActionAnim("Loot")
    self.character:reportEvent("EventLootItem")
    Work.isLoading = self.isLoad
end

function FreightAction:stop()
    Work.isLoading = false
    ISBaseTimedAction.stop(self)
end

function FreightAction:perform()
    if self.isLoad then
        State.send("loadUnit", { id = self.jobId, vehicle = self.vehicleId })
    else
        State.send("handOver", { id = self.jobId })
    end
    ISBaseTimedAction.perform(self)
end

function FreightAction:new(job, isLoad, vehicleId, time)
    local action = ISBaseTimedAction.new(self, H.player())
    action.jobId, action.isLoad, action.vehicleId, action.maxTime = job.id, isLoad, vehicleId, time
    action.stopOnWalk, action.stopOnRun = true, true
    return action
end

function Work.load(job, vehicle)
    local weight, left = Freight.UNIT_WEIGHT[job.unit], job.units - (job.loaded or 0)
    local count = vehicle and math.min(left, math.floor(vehicle.room / weight)) or 1
    for _ = 1, math.max(1, count) do
        ISTimedActionQueue.add(FreightAction:new(job, true, vehicle and vehicle.id, LOAD_TIME[job.unit] or USUAL_LOAD_TIME))
    end
end

function Work.handOver(job)
    ISTimedActionQueue.add(FreightAction:new(job, false, nil, HAND_OVER_TIME))
end

local function addWorldMenu(playerIndex, context, _, isTest)
    if isTest or playerIndex ~= 0 then return end
    for _, job in ipairs(Work.mine) do
        if Work.canLoad(job) then
            for _, vehicle in ipairs(Work.vehiclesNear()) do
                context:addOption(H.text("LoadInto", Work.title(job), vehicle.name), job, Work.load, vehicle)
            end
            context:addOption(H.text("LoadHands", Work.title(job)), job, Work.load)
        elseif Work.canHandOver(job) then
            context:addOption(H.text("HandOverThis", Work.title(job)), job, Work.handOver)
        end
    end
end

local function addSealMenu(_, context, items)
    for _, entry in ipairs(items) do
        local item = type(entry) == "table" and entry.items and entry.items[1] or entry
        if instanceof(item, "InventoryItem") and item:getFullType() ~= H.ITEM and item:getFullType():find("^RVFHandheld%.") and item:getModData().RVFHandheldJob then
            context:addOption(H.text("BreakSeal"), nil, function() State.send("breakSeal", { item = item:getID() }) end)
            return
        end
    end
end

local checkedAt, lastSpeed = 0, 0

local function watchCrashes()
    local now = getTimestampMs()
    if now - checkedAt < HIT_CHECK_MS then return end
    checkedAt = now
    local player = H.player()
    local vehicle = player and player:getVehicle()
    local speed = vehicle and vehicle:getDriver() == player and math.abs(vehicle:getCurrentSpeedKmHour()) or 0
    local lost = lastSpeed - speed
    lastSpeed = speed
    if not vehicle or lost < HARD_HIT then return end
    local ids = {}
    for _, job in ipairs(Work.mine) do
        if job.kind == "haul" and (job.loaded or 0) > 0 then ids[#ids + 1] = job.id end
    end
    if ids[1] then State.send("hitFreight", { ids = ids, hardness = lost / KMH_PER_POINT }) end
end

local askAt = 0
local ASK_AGAIN_MS = 5000

local function askOnce()
    local now = getTimestampMs()
    if Work.ready or not State.ready or now < askAt then return end
    askAt = now + ASK_AGAIN_MS
    Work.refresh()
end

Events.OnTick.Add(askOnce)
Events.OnTick.Add(watchCrashes)
Events.OnCreatePlayer.Add(function() Work.ready = false end)
Events.OnFillWorldObjectContextMenu.Add(addWorldMenu)
Events.OnFillInventoryObjectContextMenu.Add(addSealMenu)
