if isClient() then return end
require "RVFHandheld/Records"
require "RVFHandheld/Freight"

local H = RVFHandheld
local Server, Freight = H.Server, H.Freight
local Board = {}
Server.Board = Board

local STORE = "RVFHandheldJobs"
local OPEN_HOURS_LEAST, OPEN_HOURS_MORE = 18, 36
local NEAR_MILES, NEAR_SHARE = 4, 0.6
local START_TRUST, MOST_TRUST = 50, 100
local TRUST = { done = 4, late = -2, lost = -8, givenBack = -3, opened = -10, truckKept = -20 }
local LEAST_TRUST, RUSH_TRUST, RUSH_CHANCE, LENT_CHANCE = 10, 65, 0.25, 0.35
local TRIES = 40

local function store()
    local data = ModData.getOrCreate(STORE)
    data.jobs, data.nextId = data.jobs or {}, data.nextId or 1
    return data
end

function Board.jobs()
    return store().jobs
end

function Board.job(id)
    return Board.jobs()[tostring(id)]
end

local function oneOf(list)
    return list[ZombRand(#list) + 1]
end

local function chance(share)
    return ZombRand(1000) < share * 1000
end

local function sitesOf(kinds, near)
    local out = {}
    for _, site in ipairs(H.SITES) do
        for _, kind in ipairs(kinds) do
            if site.kind == kind and (not near or H.straight(site, near) <= NEAR_MILES * 1609) and H.siteStands(site) then out[#out + 1] = site end
        end
    end
    return out
end

local function someone()
    local players = H.livingPlayers()
    local player = players[1] and oneOf(players)
    return player and { x = player:getX(), y = player:getY() }
end

-- Most jobs start near somebody who plays, the rest anywhere on the map
local function pickSite(kinds)
    local near = chance(NEAR_SHARE) and someone() or nil
    local sites = near and sitesOf(kinds, near) or {}
    if #sites == 0 then sites = sitesOf(kinds) end
    return sites[1] and oneOf(sites)
end

local make = {}

function make.haul()
    local goods, size = oneOf(Freight.GOODS), oneOf(Freight.SIZE_ORDER)
    local from, to = pickSite(goods.from), pickSite(goods.to)
    if not from or not to or from == to then return nil end
    local miles = H.roadMiles(from, to)
    local rush = chance(RUSH_CHANCE)
    local lent = size == "M" and not rush and goods.unit ~= "FreightPallet" and chance(LENT_CHANCE)
    return { goods = goods.id, size = size, unit = goods.unit, units = Freight.units(goods, size), from = from.id, to = to.id, miles = miles,
        pay = Freight.haulPay(goods, size, miles, rush, lent), xp = Freight.haulXp(size, miles), sender = goods.sender, perks = goods.perks,
        fragile = goods.fragile, rush = rush or nil, lent = lent or nil, minTrust = rush and RUSH_TRUST or LEAST_TRUST, condition = 100,
        hours = Freight.hoursToDo(miles, rush, goods.days) }
end

function make.wanted()
    local want = oneOf(Freight.WANTED)
    local to = pickSite(want.to)
    if not to then return nil end
    local pay = Freight.errandPay(want.count, want.worth)
    return { want = want.id, units = want.count, to = to.id, pay = pay, xp = 100 + pay, sender = want.sender, perks = want.perks, hours = 72 }
end

function make.clear()
    local to, count = pickSite(Freight.CLEAR.to), oneOf(Freight.CLEAR.counts)
    if not to then return nil end
    return { units = count, to = to.id, pay = Freight.errandPay(count, Freight.CLEAR.worth), xp = 80 + count * 6, sender = Freight.CLEAR.sender, hours = 48 }
end

function make.tow()
    local from, to = pickSite(Freight.TOW.from), pickSite(Freight.TOW.to)
    if not from or not to then return nil end
    local miles = H.roadMiles(from, to)
    return { units = 1, vehicle = oneOf(Freight.TOW.vehicles), from = from.id, to = to.id, miles = miles, pay = Freight.towPay(miles),
        xp = Freight.haulXp("L", miles), sender = Freight.TOW.sender, perks = Freight.TOW.perks, hours = Freight.hoursToDo(miles) }
end

local function isTwin(job)
    for _, other in pairs(Board.jobs()) do
        if other.kind == job.kind and other.to == job.to and other.goods == job.goods and other.want == job.want then return true end
    end
    return false
end

function Board.add(kind)
    for _ = 1, TRIES do
        local job = make[kind]()
        if job then job.kind = kind end
        if job and not isTwin(job) then
            local data = store()
            job.id, job.state, job.done = data.nextId, "open", 0
            job.untilHour = Server.hoursNow() + OPEN_HOURS_LEAST + ZombRand(OPEN_HOURS_MORE)
            job.pay = math.floor(job.pay * H.sandbox("JobPay", 1))
            data.nextId = data.nextId + 1
            data.jobs[tostring(job.id)] = job
            return job
        end
    end
    return nil
end

-- What a full board of ten holds; the rest of a bigger board are hauls
local MIX = { "haul", "wanted", "haul", "clear", "haul", "wanted", "haul", "tow", "haul", "wanted" }

local function openOf(kind)
    local open = 0
    for _, job in pairs(Board.jobs()) do
        if job.state == "open" and (not kind or job.kind == kind) then open = open + 1 end
    end
    return open
end

function Board.fill()
    local size, wanted = H.sandbox("BoardSize", 10), {}
    for i = 1, size do
        local kind = MIX[i] or "haul"
        wanted[kind] = (wanted[kind] or 0) + 1
    end
    local added = 0
    for kind, count in pairs(wanted) do
        for _ = openOf(kind) + 1, count do
            if Board.add(kind) then added = added + 1 end
        end
    end
    return added
end

function Server.trust(record, sender)
    record.trust = record.trust or {}
    return record.trust[sender] or START_TRUST
end

function Server.changeTrust(record, sender, why)
    local trust = H.clamp(Server.trust(record, sender) + TRUST[why], 0, MOST_TRUST)
    record.trust[sender] = trust
    return trust
end

function Board.heldBy(name)
    local held = {}
    for _, job in pairs(Board.jobs()) do
        if job.state == "taken" and job.by == name then held[#held + 1] = job end
    end
    return held
end

function Board.send(player)
    local record, list = Server.record(player), {}
    for _, job in pairs(Board.jobs()) do list[#list + 1] = job end
    record.trust = record.trust or {}
    Server.send(player, "jobs", { user = H.nameOf(player), jobs = list, trust = record.trust, cash = record.cash or 0, jobsDone = record.jobsDone or 0 })
end

function Board.sendAll()
    for _, player in ipairs(H.players()) do Board.send(player) end
end

function Board.tell(player, what, job, amount)
    Server.send(player, "jobNews", { user = H.nameOf(player), what = what, job = job, amount = amount })
end

function Board.remove(job)
    Board.jobs()[tostring(job.id)] = nil
end

function Board.take(player, id)
    local job, record = Board.job(id), Server.record(player)
    local name = H.nameOf(player)
    if not job or Freight.lock(job, record.ranks, #Board.heldBy(name), Server.trust(record, job.sender)) then
        Board.send(player)
        return false
    end
    job.state, job.by, job.byName = "taken", name, player:getDisplayName()
    job.due = Server.hoursNow() + job.hours
    H.log("job " .. job.id .. " taken by " .. name .. ": " .. job.kind .. " to " .. job.to)
    Board.sendAll()
    return true
end

function Board.finish(job, player, why)
    local record = Server.record(player)
    if why then Server.changeTrust(record, job.sender, why) end
    if job.truck and not job.truckBack then Server.changeTrust(record, job.sender, "truckKept") end
    Board.remove(job)
    H.log("job " .. job.id .. " ended: " .. (why or "nothing done"))
    Board.sendAll()
end

function Board.giveBack(player, id)
    local job = Board.job(id)
    if not job or job.state ~= "taken" or job.by ~= H.nameOf(player) then return false end
    Board.finish(job, player, (job.loaded or 0) > 0 and "lost" or "givenBack")
    return true
end

local function clearOldJobs(now)
    local over = {}
    for _, job in pairs(Board.jobs()) do
        if job.state == "open" and now >= job.untilHour then over[#over + 1] = job end
    end
    for _, job in ipairs(over) do Board.remove(job) end
    return #over > 0
end

local function endLateJobs(player, now)
    for _, job in ipairs(Board.heldBy(H.nameOf(player))) do
        if Freight.lateShare(job.due, now) <= 0 then
            Board.tell(player, "lost", job)
            Board.finish(job, player, "lost")
        end
    end
end

function Board.everyTenMinutes()
    if H.sandbox("BoardSize", 10) == 0 or not H.players()[1] then return end
    local now = Server.hoursNow()
    local changed = clearOldJobs(now)
    for _, player in ipairs(H.players()) do endLateJobs(player, now) end
    if Board.fill() > 0 or changed then Board.sendAll() end
end

function Server.pay(player, amount)
    local record = Server.record(player)
    record.cash = (record.cash or 0) + amount
end

local BUNDLE = 100

function Board.takeCash(player)
    local record = Server.record(player)
    if (record.cash or 0) < BUNDLE then return false end
    record.cash = record.cash - BUNDLE
    Server.give(player, "Base.MoneyBundle")
    Board.send(player)
    return true
end

function Server.give(player, fullType)
    if not getScriptManager():FindItem(fullType) then return nil end
    local item = player:getInventory():AddItem(fullType)
    if item and isServer() then sendAddItemToContainer(player:getInventory(), item) end
    return item
end

Events.EveryTenMinutes.Add(Board.everyTenMinutes)
