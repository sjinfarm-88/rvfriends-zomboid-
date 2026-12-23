if isClient() then return end
require "RVFHandheld/Yard"
require "RVFHandheld/Records"

local H = RVFHandheld
local Server, Yard = H.Server, H.Yard
local Garage = {}
Server.Garage = Garage

local MOST_VEHICLES = 12
local BASE_REACH, CARE_DAYS = 30, 14
local TIRES = { "TireFrontLeft", "TireFrontRight", "TireRearLeft", "TireRearRight" }
local BRAKES = { "BrakeFrontLeft", "BrakeFrontRight", "BrakeRearLeft", "BrakeRearRight" }

local function condition(vehicle, id)
    local part = vehicle:getPartById(id)
    if not part then return nil end
    return id ~= "Engine" and not part:getInventoryItem() and 0 or part:getCondition()
end

local function worst(vehicle, ids)
    local lowest
    for _, id in ipairs(ids) do
        local now = condition(vehicle, id)
        if now and (not lowest or now < lowest) then lowest = now end
    end
    return lowest
end

local function charge(vehicle)
    local part = vehicle:getPartById("Battery")
    local battery = part and part:getInventoryItem()
    return battery and math.floor(battery:getCurrentUsesFloat() * 100) or part and 0 or nil
end

local function wheels(vehicle)
    local out = {}
    for i, id in ipairs(TIRES) do out[i] = condition(vehicle, id) or 0 end
    return out
end

local function look(vehicle, old)
    local tank = vehicle:getPartById("GasTank")
    return { id = vehicle:getSqlId(), script = vehicle:getScriptName(), x = math.floor(vehicle:getX()), y = math.floor(vehicle:getY()),
        hour = Server.hoursNow(), used = old and old.used or Server.hoursNow(), fuel = tank and math.floor(vehicle:getRemainingFuelPercentage()) or nil,
        engine = condition(vehicle, "Engine"), tires = worst(vehicle, TIRES), brakes = worst(vehicle, BRAKES), battery = charge(vehicle),
        wheels = wheels(vehicle) }
end

local function indexOf(garage, id)
    for i, entry in ipairs(garage) do
        if entry.id == id then return i end
    end
    return nil
end

function Garage.of(player)
    local record = Server.record(player)
    record.garage = record.garage or {}
    return record.garage
end

local MOST_WEAR = 2
local tiresBefore = {}

local function isSmallLoss(before, now)
    return now < before and now >= before - MOST_WEAR
end

-- What a tire lost since the last minute comes back with the perk's chance; a crash takes more at once and stays
local function careForTires(player, vehicle)
    local care, before, now = H.bonus(player, "tireCare"), tiresBefore[H.nameOf(player)] or {}, {}
    for _, id in ipairs(TIRES) do
        local part = vehicle:getPartById(id)
        local tire = part and part:getInventoryItem()
        if tire and care > 0 then
            local old = before[tire:getID()]
            if old and isSmallLoss(old.condition, part:getCondition()) and ZombRandFloat(0, 1) < care then
                part:setCondition(old.condition)
                vehicle:transmitPartCondition(part)
                vehicle:updatePartStats()
            end
            if old and isSmallLoss(old.air, part:getContainerContentAmount()) and ZombRandFloat(0, 1) < care then
                part:setContainerContentAmount(old.air, false, true)
            end
            now[tire:getID()] = { condition = part:getCondition(), air = part:getContainerContentAmount() }
        end
    end
    tiresBefore[H.nameOf(player)] = now
end

function Garage.noteDriven(player)
    local vehicle = player:getVehicle()
    if not vehicle or vehicle:getDriver() ~= player then return end
    careForTires(player, vehicle)
    if vehicle:getModData().RVFHandheldJob then return end
    local garage = Garage.of(player)
    local at = indexOf(garage, vehicle:getSqlId())
    local entry = look(vehicle)
    if at then table.remove(garage, at) end
    table.insert(garage, 1, entry)
    garage[MOST_VEHICLES + 1] = nil
end

-- A place that is loaded without the vehicle on it means that somebody moved it
local function refresh(garage)
    local standing = {}
    for _, vehicle in ipairs(Yard.vehicles()) do standing[vehicle:getSqlId()] = vehicle end
    for i, entry in ipairs(garage) do
        if standing[entry.id] then
            garage[i] = look(standing[entry.id], entry)
        else
            entry.missing = getCell():getGridSquare(entry.x, entry.y, 0) ~= nil or nil
        end
    end
end

function Garage.send(player)
    local garage, reach, list = Garage.of(player), H.bonus(player, "garageReach"), {}
    refresh(garage)
    for _, entry in ipairs(garage) do
        local shown = entry
        if math.max(math.abs(entry.x - player:getX()), math.abs(entry.y - player:getY())) > reach then
            shown = { id = entry.id, script = entry.script, x = entry.x, y = entry.y, hour = entry.hour, missing = entry.missing, far = true }
        end
        list[#list + 1] = shown
    end
    Server.send(player, "garage", { user = H.nameOf(player), vehicles = list, base = Server.record(player).base })
end

function Garage.forget(player, id)
    local garage = Garage.of(player)
    local at = indexOf(garage, id)
    if at then table.remove(garage, at) end
    Garage.send(player)
end

function Garage.setBase(player)
    Server.record(player).base = { x = math.floor(player:getX()), y = math.floor(player:getY()) }
    Garage.send(player)
end

local function mend(vehicle, points)
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local isThere = part:getInventoryItem() ~= nil or part:getId() == "Engine"
        if isThere and part:getCondition() < 100 then
            part:setCondition(math.min(100, part:getCondition() + points))
            vehicle:transmitPartCondition(part)
        end
    end
end

-- Days nobody was near count too, up to two weeks
function Garage.care(player)
    local perDay, base = H.bonus(player, "fleetCare"), Server.record(player).base
    if perDay <= 0 or not base then return end
    for _, vehicle in ipairs(Yard.vehicles()) do
        if math.max(math.abs(vehicle:getX() - base.x), math.abs(vehicle:getY() - base.y)) <= BASE_REACH then
            local data, today = vehicle:getModData(), H.day()
            local days = math.min(CARE_DAYS, today - (data.RVFHandheldCared or today))
            if days > 0 then mend(vehicle, math.floor(perDay * days + 0.5)) end
            data.RVFHandheldCared = today
        end
    end
end

Events.EveryOneMinute.Add(function()
    for _, player in ipairs(H.livingPlayers()) do Garage.noteDriven(player) end
end)
Events.EveryHours.Add(function()
    for _, player in ipairs(H.livingPlayers()) do Garage.care(player) end
end)

local commands = {}
function commands.garage(player) Garage.send(player) end
function commands.forgetVehicle(player, args) Garage.forget(player, args.id) end
function commands.setBase(player) Garage.setBase(player) end
Server.listen(commands)
