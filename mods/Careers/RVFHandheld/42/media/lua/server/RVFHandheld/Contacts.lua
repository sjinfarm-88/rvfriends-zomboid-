if isClient() then return end
require "RVFHandheld/Records"
require "RVFHandheld/Sites"

local H = RVFHandheld
local Server = H.Server
local Contacts = {}
Server.Contacts = Contacts

local SIGNS = "RVFHandheldSigns"
local SIGN_LETTERS = 32
local WEEK, TIP_DAYS = 7, 7
local TIP_KINDS = { warehouse = true, medical = true, police = true, hardware = true, food = true, garage = true }

local function signs()
    local store = ModData.getOrCreate(SIGNS)
    store.list, store.nextId = store.list or {}, store.nextId or 1
    return store
end

local function weatherOf(day)
    if day:isHasBlizzard() then return "blizzard" end
    if day:isHasStorm() or day:isHasTropicalStorm() then return "storm" end
    if day:isHasHeavyRain() then return "rain" end
    if day:isWeatherStarts() then return day:isChanceOnSnow() and "snow" or "showers" end
    if day:isHasFog() then return "fog" end
    return day:getCloudiness():getDayMean() > 0.5 and "clouds" or "clear"
end

function Contacts.forecast(player)
    local list, forecaster = {}, getClimateManager():getClimateForecaster()
    for offset = 1, H.bonus(player, "forecast") do
        local day = forecaster:getForecast(offset)
        if not day then break end
        list[offset] = { sky = weatherOf(day), low = day:getTemperature():getTotalMin(), high = day:getTemperature():getTotalMax() }
    end
    return list
end

function Contacts.send(player)
    Server.send(player, "places", { user = H.nameOf(player), signs = signs().list, tips = Server.record(player).tips or {}, forecast = Contacts.forecast(player) })
end

function Contacts.sendAll()
    for _, player in ipairs(H.players()) do Contacts.send(player) end
end

local function signsBy(name)
    local count = 0
    for _, sign in ipairs(signs().list) do
        if sign.by == name then count = count + 1 end
    end
    return count
end

function Contacts.placeSign(player, text)
    local name, store = H.nameOf(player), signs()
    if signsBy(name) >= H.bonus(player, "signs") then return false end
    text = tostring(text or ""):gsub("[%c]", ""):sub(1, SIGN_LETTERS)
    store.list[#store.list + 1] = { id = store.nextId, by = name, text = text, x = math.floor(player:getX()), y = math.floor(player:getY()) }
    store.nextId = store.nextId + 1
    Contacts.sendAll()
    return true
end

function Contacts.removeSign(player, id)
    for i, sign in ipairs(signs().list) do
        if sign.id == id and sign.by == H.nameOf(player) then
            table.remove(signs().list, i)
            Contacts.sendAll()
            return true
        end
    end
    return false
end

local function isUntouched(site)
    local buildings = H.buildingsAt(site)
    if buildings:size() == 0 then return false end
    for i = 0, buildings:size() - 1 do
        if buildings:get(i):isHasBeenVisited() then return false end
    end
    return true
end

local function findTip(player, known)
    local best, least
    for _, site in ipairs(H.SITES) do
        local far = H.metersTo(site, player:getX(), player:getY()) * (0.5 + ZombRand(100) / 100)
        if TIP_KINDS[site.kind] and not known[site.id] and (not least or far < least) and isUntouched(site) then best, least = site, far end
    end
    return best
end

function Contacts.tip(player)
    local perWeek = H.bonus(player, "tips")
    if perWeek <= 0 then return nil end
    local record, today = Server.record(player), H.day()
    local tips, known, thisWeek, last = record.tips or {}, {}, 0, -WEEK
    for i = #tips, 1, -1 do
        local tip = tips[i]
        if today - tip.day >= TIP_DAYS or H.siteById[tip.site] == nil then
            table.remove(tips, i)
        else
            known[tip.site], thisWeek, last = true, thisWeek + 1, math.max(last, tip.day)
        end
    end
    record.tips = tips
    if thisWeek >= perWeek or today - last < math.floor(WEEK / perWeek) then return nil end
    local site = findTip(player, known)
    if not site then return nil end
    tips[#tips + 1] = { site = site.id, day = today }
    Server.send(player, "tip", { user = H.nameOf(player), site = site.id })
    Contacts.send(player)
    return site
end

Events.EveryHours.Add(function()
    for _, player in ipairs(H.livingPlayers()) do Contacts.tip(player) end
end)

local commands = {}
function commands.places(player) Contacts.send(player) end
function commands.placeSign(player, args) Contacts.placeSign(player, args.text) end
function commands.removeSign(player, args) Contacts.removeSign(player, args.id) end
Server.listen(commands)
