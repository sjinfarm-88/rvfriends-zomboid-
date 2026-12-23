if isClient() then return end

local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")
require("RVFGuns_Server")

local Server = RVFGuns.Server
local Time = {}

local SWEEP_HOURS = 1 / 6
local TELL_OWNER_EVERY = 5

local carriedGuns = {}

local function weather()
    return ModData.getOrCreate("RVFGuns")
end

local function now()
    return getGameTime():getWorldAgeHours()
end

local function mark(care, place, inBag)
    care.at, care.place, care.inBag, care.rainAt = now(), place, inBag, weather().rainHours or 0
end

local function isGunInstance(item)
    return Gun.info(item) ~= nil
end

-- Rain on a carried gun is counted as it falls; on one left outdoors it is read from the world's rain so far.
function Time.settle(care, rainedOnCarrier)
    if not care.at then return end
    local exposure = { hours = now() - care.at, place = care.place, inBag = care.inBag, rainHours = 0 }
    if care.place == "ground" then
        exposure.rainHours = (weather().rainHours or 0) - (care.rainAt or 0)
    elseif care.place == "carried" then
        exposure.place = "indoors"
        exposure.rainHours = rainedOnCarrier and SWEEP_HOURS or 0
    end
    Care.passTime(care, exposure)
end

local function step(value)
    return math.floor(value / TELL_OWNER_EVERY)
end

local function carriedBy(player, gun, inHand, rainedOn)
    local care, isNew = Gun.startCare(gun)
    Care.takeOverCondition(care, gun:getCondition())
    local oil, rust = step(care.oil), step(care.rust)
    Time.settle(care, rainedOn)
    mark(care, "carried", gun:getContainer() ~= player:getInventory())
    if isNew then syncHandWeaponFields(player, gun) end
    if isNew or step(care.oil) ~= oil or step(care.rust) ~= rust then syncItemFields(player, gun) end
    if inHand then
        Server.showLook(player, gun)
    else
        Gun.updateLook(gun)
    end
end

local function whereabouts(gun)
    local lying, container = gun:getWorldItem(), gun:getContainer()
    if lying then
        local square = lying:getSquare()
        return square and square:isOutside() and "ground" or "indoors", false
    end
    if not container then return nil end
    local outermost = container:getOutermostContainer()
    if instanceof(outermost:getParent(), "IsoPlayer") then return nil end
    if outermost:getVehiclePart() then return "car", false end
    local square = outermost:getSquare()
    local inTheOpen = outermost:getWorldItem() or instanceof(outermost:getParent(), "IsoDeadBody")
    return inTheOpen and square and square:isOutside() and "ground" or "indoors", container ~= outermost or outermost:getWorldItem() ~= nil
end

local function wasPutAway(gun)
    local place, inBag = whereabouts(gun)
    local care = Gun.careOf(gun)
    if not place or not care then return end
    Time.settle(care, false)
    mark(care, place, inBag)
end

local function players()
    local list = {}
    if isServer() then
        local online = getOnlinePlayers()
        for i = 0, online:size() - 1 do list[#list + 1] = online:get(i) end
    else
        for i = 0, getNumActivePlayers() - 1 do list[#list + 1] = getSpecificPlayer(i) end
    end
    return list
end

function Time.sweep()
    local raining = getClimateManager():isRaining()
    if raining then weather().rainHours = (weather().rainHours or 0) + SWEEP_HOURS end

    local stillCarried = {}
    for _, player in ipairs(players()) do
        if not player:isDead() then
            local rainedOn = raining and player:isOutside() and not player:getVehicle()
            local guns = player:getInventory():getAllEvalRecurse(isGunInstance)
            for i = 0, guns:size() - 1 do
                local gun = guns:get(i)
                stillCarried[gun:getID()] = gun
                carriedBy(player, gun, gun == player:getPrimaryHandItem(), rainedOn)
            end
        end
    end
    for id, gun in pairs(carriedGuns) do
        if not stillCarried[id] then wasPutAway(gun) end
    end
    carriedGuns = stillCarried
end

local function wasTakenInHand(character, item)
    if instanceof(character, "IsoPlayer") and Gun.info(item) then
        carriedGuns[item:getID()] = item
        carriedBy(character, item, true, false)
    end
end

Events.EveryTenMinutes.Add(Time.sweep)
Events.OnEquipPrimary.Add(wasTakenInHand)

return Time
