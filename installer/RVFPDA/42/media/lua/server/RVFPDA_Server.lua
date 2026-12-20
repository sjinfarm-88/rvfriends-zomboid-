if isClient and isClient() then return end
require 'RVFPDA_Missions'

local okS, S = pcall(require, 'PRPGE_StoryServer')
if not okS or type(S) ~= 'table' then
    print('[RVFPDA] Survivor PDA story server not found: road missions off')
    return
end
local StoryData = require 'PRPGE_StoryData'
local okP, Places = pcall(require, 'PRPGE_TraderPlaces')
if not okP or type(Places) ~= 'table' then Places = nil end
local okM, Mail = pcall(require, 'PRPGE_MailServer')
if not okM or type(Mail) ~= 'table' then Mail = nil end

local R = RVFPDA
local SV = { MODULE = 'RVFPDA', STORE = 'RVFriendsPDA', NEAR = 45, REACH = 7, VEHICLE_REACH = 8, PLACE_TRIES = 10 }
R.Server = SV

local function log(s) print('[RVFPDA] ' .. tostring(s)) end
local function single() return not ((isClient and isClient()) or (isServer and isServer()) or (isMultiplayer and isMultiplayer())) end
local function user(p) return p and p.getUsername and tostring(p:getUsername() or '') or '' end

function SV.Data()
    local d = ModData.getOrCreate(SV.STORE)
    d.jobs = type(d.jobs) == 'table' and d.jobs or {}
    d.crew = type(d.crew) == 'table' and d.crew or {}
    return d
end

function SV.Online()
    local set = {}
    if single() then
        local p = getSpecificPlayer(0)
        if p then set[user(p)] = p end
        return set
    end
    local list = getOnlinePlayers and getOnlinePlayers()
    if list then
        for i = 0, list:size() - 1 do
            local p = list:get(i)
            local u = user(p)
            if u ~= '' then set[u] = p end
        end
    end
    return set
end

function SV.Reply(p, command, args)
    if single() then
        triggerEvent('OnServerCommand', SV.MODULE, command, args)
    elseif p then
        sendServerCommand(p, SV.MODULE, command, args)
    end
end

local function itemExists(t)
    local ok, it = pcall(function() return getScriptManager():FindItem(t) end)
    return ok and it ~= nil
end

local function vehicleExists(name)
    local ok, v = pcall(function() return getScriptManager():getVehicle(name) end)
    return ok and v ~= nil
end

-- loot entry: { fullType, count, fallback fullType when the first is not in this game }
function SV.LootList(place)
    local out = {}
    for _, e in ipairs(place.loot or {}) do
        local t = itemExists(e[1]) and e[1] or (e[3] and itemExists(e[3]) and e[3]) or nil
        if t then out[#out + 1] = { t = t, n = e[2] or 1 } end
    end
    return out
end

function SV.VehicleScript(place)
    for _, name in ipairs(place.vehicles or {}) do
        if vehicleExists(name) then return name end
    end
    return nil
end

SV.SITE = {
    gas = 'the gas station', warehouse = 'the warehouse', motel = 'the motel', house = 'a house',
    pharmacy = 'the pharmacy', clinic = 'the clinic', hospital = 'the hospital', garage = 'the garage',
    gunstore = 'the gun shop', office = 'the office building', church = 'the church', hardware = 'the hardware store',
    supermarket = 'the supermarket', grocery = 'the grocery', store = 'the store', school = 'the school',
    army = 'the army post', police = 'the police station', bar = 'the bar', restaurant = 'the diner',
    factory = 'the factory',
}
SV.DIRS = { 'east', 'south-east', 'south', 'south-west', 'west', 'north-west', 'north', 'north-east' }

function SV.Direction(px, py, x, y)
    local a = math.atan2(y - py, x - px)
    local i = math.floor(a / (math.pi / 4) + 0.5)
    if i < 0 then i = i + 8 end
    if i >= 8 then i = i - 8 end
    return SV.DIRS[i + 1]
end

function SV.Label(spot, px, py)
    local site = SV.SITE[spot.site] or 'a building'
    local town = Places and Places.Town(spot.x, spot.y) or ''
    if town ~= '' then site = site .. ' in ' .. town end
    local km = math.sqrt((spot.x - px) ^ 2 + (spot.y - py) ^ 2) / 1000
    return string.format('%s, %.1f km %s of where you stood', site, km, SV.Direction(px, py, spot.x, spot.y))
end

function SV.FindSpot(place, px, py)
    if Places and Places.Find then
        Places.LIKES.RVF = place.likes
        local ok, spot = pcall(Places.Find, 'RVF', px, py, place.band)
        if ok and spot then return spot end
    end
    local lo, hi = place.band[1], place.band[2]
    for _ = 1, 8 do
        local a = ZombRandFloat(0, math.pi * 2)
        local dist = ZombRandFloat(lo, hi)
        local x, y = math.floor(px + math.cos(a) * dist), math.floor(py + math.sin(a) * dist)
        if not Places or Places.Reach(px, py, x, y) then return { x = x, y = y, z = 0 } end
    end
    return nil
end

local function jobsOf(u)
    local d = SV.Data()
    d.jobs[u] = d.jobs[u] or {}
    return d.jobs[u]
end

function SV.Marks(u)
    local out = {}
    for mid, job in pairs(jobsOf(u)) do
        if job.armed then
            out[#out + 1] = { mid = tonumber(mid), st = job.st, x = job.vx or job.x, y = job.vy or job.y, kind = job.kind, label = job.label }
        end
    end
    return out
end

function SV.SendMarks(u)
    local p = SV.Online()[u]
    if p then SV.Reply(p, 'Marks', { list = SV.Marks(u) }) end
end

function SV.Pick(u, m, p)
    local place = R.ROAD[m.st]
    if not (place and p) then return nil end
    local px, py = math.floor(p:getX()), math.floor(p:getY())
    local spot = SV.FindSpot(place, px, py)
    if not spot then return nil end
    local job = { st = m.st, kind = place.kind, x = spot.x, y = spot.y, z = spot.z or 0, r = spot.r, label = SV.Label(spot, px, py) }
    jobsOf(u)[tostring(m.mid)] = job
    return job
end

S.HOOKS.rvf_pick = function(u, m)
    m.vars = m.vars or {}
    local job = SV.Pick(u, m, SV.Online()[u])
    m.vars.group = job and job.label or 'a place I will send once you answer'
end

S.HOOKS.rvf_arm = function(u, m)
    local job = jobsOf(u)[tostring(m.mid)]
    if not job then return end
    job.armed = true
    SV.SendMarks(u)
end

local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

function SV.PlaceCache(job, place)
    local cell = getCell()
    local r = type(job.r) == 'table' and job.r or { x = job.x - 3, y = job.y - 3, w = 7, h = 7 }
    local w, h = math.min(40, math.max(1, r.w or 1)), math.min(40, math.max(1, r.h or 1))
    local boxes, floor, missing = {}, {}, 0
    for x = r.x, r.x + w - 1 do
        for y = r.y, r.y + h - 1 do
            local sq = cell:getGridSquare(x, y, job.z or 0)
            if not sq then
                missing = missing + 1
            else
                floor[#floor + 1] = sq
                local objs = sq:getObjects()
                for i = 0, objs:size() - 1 do
                    local o = objs:get(i)
                    if o and not (instanceof(o, 'IsoWorldInventoryObject') or instanceof(o, 'IsoDeadBody') or instanceof(o, 'IsoPlayer')) then
                        for k = 0, (o:getContainerCount() or 0) - 1 do
                            local c = o:getContainerByIndex(k)
                            if c then boxes[#boxes + 1] = c end
                        end
                    end
                end
            end
        end
    end
    job.tries = (job.tries or 0) + 1
    if #boxes == 0 and (#floor == 0 or (missing > 0 and job.tries < SV.PLACE_TRIES)) then return false end
    local loot = SV.LootList(place)
    if #boxes > 0 then
        local c = boxes[ZombRand(#boxes) + 1]
        for _, e in ipairs(loot) do
            for _ = 1, e.n do
                local it = c:AddItem(e.t)
                if it and isServer() and c:isExplored() then sendAddItemToContainer(c, it) end
            end
        end
    else
        local sq = floor[ZombRand(#floor) + 1]
        for _, e in ipairs(loot) do
            for _ = 1, e.n do sq:AddWorldInventoryItem(e.t, ZombRandFloat(0.2, 0.8), ZombRandFloat(0.2, 0.8), 0) end
        end
    end
    return true
end

local function openGround(sq)
    local ok, good = pcall(function()
        return sq:isFree(false) and sq:getRoom() == nil and sq:isOutside() and sq:getVehicleContainer() == nil
    end)
    return ok and good == true
end

function SV.ParkSquare(script, x, y)
    local cell = getCell()
    local C = RVFCareers
    if C and C.findStrip then
        local len, wide = 7, 3
        pcall(function()
            local e = getScriptManager():getVehicle(script):getExtents()
            len, wide = math.ceil(e:z()) + 1, math.ceil(e:x()) + 1
        end)
        local strip, unloaded = C.findStrip(x, y, 0, len, wide)
        if not strip then return nil, unloaded end
        local half = math.floor(len / 2)
        if strip.alongY then return cell:getGridSquare(strip.x, strip.y + half, 0), false, IsoDirections.N end
        return cell:getGridSquare(strip.x + half, strip.y, 0), false, IsoDirections.W
    end
    for rad = 2, 30 do
        for _ = 1, 8 do
            local sq = cell:getGridSquare(x + ZombRand(-rad, rad + 1), y + ZombRand(-rad, rad + 1), 0)
            if sq and openGround(sq) then return sq, false, IsoDirections.N end
        end
    end
    return nil, true
end

function SV.SetFuel(v, share)
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        local id = part:getId()
        if id and string.find(id, 'GasTank') and part:getContainerCapacity() > 0 then
            part:setContainerContentAmount(part:getContainerCapacity() * share)
            v:transmitPartModData(part)
        end
    end
end

function SV.PlaceVehicle(job, place)
    local script = SV.VehicleScript(place)
    if not script then return false end
    local sq, unloaded, dir = SV.ParkSquare(script, job.x, job.y)
    job.tries = (job.tries or 0) + 1
    if not sq then
        if not unloaded then job.tries = job.tries + 2 end
        return false
    end
    local ok, v = pcall(function() return addVehicleDebug(script, dir, nil, sq) end)
    if not (ok and v and v:getSquare()) then return false end
    local fuel = place.fuel or { 0.3, 0.5 }
    pcall(SV.SetFuel, v, ZombRandFloat(fuel[1], fuel[2]))
    job.vx, job.vy, job.scriptName = math.floor(v:getX()), math.floor(v:getY()), script:match('%.(.+)$') or script
    log(job.st .. ': ' .. script .. ' parked at ' .. job.vx .. ',' .. job.vy)
    return true
end

function SV.FindVehicle(job)
    local list = ArrayList.new()
    list:addAll(getCell():getVehicles())
    local best, bd = nil, 15
    for i = 0, list:size() - 1 do
        local v = list:get(i)
        local d = dist(v:getX(), v:getY(), job.vx, job.vy)
        if d < bd and v:getScript() and v:getScript():getName() == job.scriptName then
            best, bd = v, d
        end
    end
    return best
end

function SV.GiveKey(p, job)
    local v = SV.FindVehicle(job)
    if not v then return end
    local key = v:createVehicleKey()
    if not key then return end
    local inv = p:getInventory()
    inv:AddItem(key)
    if isServer() then sendAddItemToContainer(inv, key) end
end

function SV.Found(m)
    m.wait = { to = 'found', at = S.Hours() }
end

function SV.Process(p, u, m, job)
    local place = R.ROAD[m.st]
    local px, py = p:getX(), p:getY()
    if not job.placed then
        if job.giveUp or dist(px, py, job.x, job.y) > SV.NEAR then return end
        local ok, done = pcall(job.kind == 'vehicle' and SV.PlaceVehicle or SV.PlaceCache, job, place)
        if not ok then log(m.st .. ': placing failed: ' .. tostring(done)) end
        if ok and done then
            job.placed = true
            SV.SendMarks(u)
        elseif (job.tries or 0) >= SV.PLACE_TRIES then
            job.giveUp = true
            log(m.st .. ': no room for the reward near ' .. job.x .. ',' .. job.y)
        end
        return
    end
    local reach = SV.REACH
    local tx, ty = job.x, job.y
    if job.kind == 'vehicle' then
        reach, tx, ty = SV.VEHICLE_REACH, job.vx, job.vy
    elseif type(job.r) == 'table' then
        reach = reach + math.max(job.r.w or 0, job.r.h or 0) / 2
    end
    if dist(px, py, tx, ty) <= reach then
        if job.kind == 'vehicle' then pcall(SV.GiveKey, p, job) end
        SV.Found(m)
        jobsOf(u)[tostring(m.mid)] = nil
        SV.SendMarks(u)
    end
end

function SV.Missions()
    local online = SV.Online()
    local d = S.Data()
    for u, jobs in pairs(SV.Data().jobs) do
        local b = d.users[u]
        local changed = false
        for mid, job in pairs(jobs) do
            local m = b and S.Find(b, tonumber(mid))
            if not m or m.state ~= 'active' then
                jobs[mid] = nil
                changed = changed or job.armed
            end
        end
        if changed then SV.SendMarks(u) end
    end
    for u, p in pairs(online) do
        local b = d.users[u]
        for _, m in ipairs(b and b.list or {}) do
            if m.state == 'active' and R.ROAD[m.st] and m.step == 'go' and m.wait and m.wait.to == 'lost' then
                local job = jobsOf(u)[tostring(m.mid)]
                if job then
                    SV.Process(p, u, m, job)
                elseif not m.rvfNoPlace then
                    m.rvfNoPlace = true
                    local picked = SV.Pick(u, m, p)
                    if picked then
                        picked.armed = true
                        m.vars = m.vars or {}
                        m.vars.group = picked.label
                        if Mail and Mail.Reply and S.View then Mail.Reply(p, 'StoryUpd', { m = S.View(m) }) end
                        SV.SendMarks(u)
                    else
                        log(m.st .. ': no place found, the mission ends quietly')
                        m.wait = { to = 'no', at = S.Hours() }
                    end
                end
            end
        end
    end
end

local function finishedAt(b, id)
    local last = nil
    for _, m in ipairs(b.list) do
        if m.st == id then
            if m.state == 'active' then return nil, true end
            last = m.h1 or last
        end
    end
    return last, false
end

function SV.Careers()
    local C = RVFCareers
    if not (C and C.professionKey) then return end
    local now = S.Hours()
    local day = math.floor(now / 24) + 1
    local d = S.Data()
    for u, p in pairs(SV.Online()) do
        local key = C.professionKey(p)
        local b = S.User(d, u)
        local busy = false
        for _, c in ipairs(R.CAREER) do
            local _, active = finishedAt(b, c.id)
            busy = busy or active
        end
        for _, c in ipairs(R.CAREER) do
            if busy then break end
            if c.career == key and not b.started[c.id] and day >= c.minDay then
                local ready = c.stage == 1
                if c.stage > 1 then
                    local prev = c.id:sub(1, -2) .. tostring(c.stage - 1)
                    if b.started[prev] then
                        local h1 = finishedAt(b, prev)
                        ready = (h1 or 0) + c.gap <= now
                    end
                end
                if ready then
                    S.Start(u, c.id)
                    busy = true
                end
            end
        end
    end
end

local function crewName(p)
    local ok, name = pcall(function()
        local desc = p:getDescriptor()
        return desc:getForename() .. ' ' .. desc:getSurname()
    end)
    return ok and name or user(p)
end

local function careerName(p)
    local ok, name = pcall(function()
        return CharacterProfessionDefinition.getCharacterProfessionDefinition(p:getDescriptor():getCharacterProfession()):getUIName()
    end)
    return ok and name or ''
end

function SV.QuietEnding(m)
    local story = StoryData.STORIES[m.st]
    local step = story and story.steps[m.ending]
    return step ~= nil and step.silent == true
end

function SV.Crew()
    local now = S.Hours()
    local d = SV.Data()
    local stories = S.Data()
    for u, p in pairs(SV.Online()) do
        local c = d.crew[u] or { km = 0, done = 0 }
        d.crew[u] = c
        c.name = crewName(p)
        c.career = careerName(p)
        c.kills = p:getZombieKills()
        c.hours = p:getHoursSurvived()
        c.seen = now
        local rpg = p:getModData().RPGSkillTree
        c.level = type(rpg) == 'table' and tonumber(rpg.level) or c.level
        local b = stories.users[u]
        local counted, ended = c.counted or {}, {}
        for _, m in ipairs(b and b.list or {}) do
            local mid = tostring(m.mid)
            if m.state ~= 'active' then
                if not counted[mid] and m.state == 'done' and not SV.QuietEnding(m) then c.done = (c.done or 0) + 1 end
                ended[mid] = true
            end
        end
        c.counted = ended
        local v = p:getVehicle()
        local driving = v ~= nil and v:getDriver() == p
        local x, y = p:getX(), p:getY()
        if driving and c.lx then
            local moved = dist(x, y, c.lx, c.ly)
            if moved < 600 then c.km = (c.km or 0) + moved / 1000 end
        end
        if driving then c.lx, c.ly = x, y else c.lx, c.ly = nil, nil end
    end
end

function SV.CrewList()
    local online = SV.Online()
    local out = {}
    for u, c in pairs(SV.Data().crew) do
        out[#out + 1] = { u = u, name = c.name, career = c.career, level = c.level, kills = c.kills, hours = c.hours,
            km = math.floor((c.km or 0) * 10 + 0.5) / 10, done = c.done or 0, seen = c.seen, online = online[u] ~= nil }
    end
    return out
end

local function fuelShare(v)
    local part = v:getPartById('GasTank')
    if not part or part:getContainerCapacity() <= 0 then return nil end
    return part:getContainerContentAmount() / part:getContainerCapacity()
end

function SV.Convoy()
    local out = {}
    for u, p in pairs(SV.Online()) do
        local e = { u = u, name = crewName(p), x = math.floor(p:getX()), y = math.floor(p:getY()) }
        pcall(function() e.health = math.floor(p:getBodyDamage():getOverallBodyHealth() + 0.5) end)
        local v = p:getVehicle()
        if v then
            pcall(function()
                e.vehicle = v:getScript():getName()
                e.driver = v:getDriver() == p
                e.speed = math.floor(math.abs(v:getCurrentSpeedKmHour()) + 0.5)
                e.fuel = fuelShare(v)
                local towed = v:getVehicleTowing()
                e.towing = towed and towed:getScript():getName() or nil
            end)
        end
        out[#out + 1] = e
    end
    return out
end

function SV.Handle(p, command)
    local u = user(p)
    if command == 'Marks' then
        SV.Reply(p, 'Marks', { list = SV.Marks(u) })
    elseif command == 'Crew' then
        SV.Reply(p, 'Crew', { list = SV.CrewList(), now = S.Hours() })
    elseif command == 'Convoy' then
        SV.Reply(p, 'Convoy', { list = SV.Convoy() })
    end
end

local lastCareerHour = -1
function SV.EveryMinute()
    local ok, err = pcall(SV.Missions)
    if not ok then log('missions: ' .. tostring(err)) end
    ok, err = pcall(SV.Crew)
    if not ok then log('crew: ' .. tostring(err)) end
    local hour = math.floor(S.Hours())
    if hour ~= lastCareerHour then
        lastCareerHour = hour
        ok, err = pcall(SV.Careers)
        if not ok then log('careers: ' .. tostring(err)) end
    end
end

Events.EveryOneMinute.Add(SV.EveryMinute)
Events.OnClientCommand.Add(function(module, command, p, args)
    if module == SV.MODULE then SV.Handle(p, command, args) end
end)

return SV
