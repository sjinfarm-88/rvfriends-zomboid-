require "RVFRoadworthy/Schedule"

local R = RVFRW
local Shop = {}
R.Shop = Shop

-- (https://www.fcpeuro.com/blog/dealer-vs-diy)
Shop.MOST = 0.5
Shop.IN_A_SHOP = 0.15
Shop.REACH = 5
Shop.LIFT = "RVFRoadworthy.TwoPostLift"
Shop.TOOLS = {
    jack = { items = { "FloorJack" }, light = true, standsFor = { ["Base.Jack"] = true } },
    air = { items = { "AirCompressor", "ImpactWrench" }, power = true, loud = true, standsFor = { ["Base.LugWrench"] = true } },
    creeper = { items = { "Creeper" } },
    lamp = { items = { "WorkLight" }, power = true },
    drain = { items = { "OilDrain" }, standsFor = { ["Base.Bucket"] = true } },
    lift = { items = { "TwoPostLift" }, light = true, power = true, standsFor = { ["Base.Jack"] = true } },
}
Shop.ORDER = { "lift", "jack", "air", "creeper", "lamp", "drain" }
local LIFT_DOES = { jack = true, creeper = true }
Shop.LIGHT = { car = true, pickup = true, van = true, dieselpickup = true, dieselvan = true }
local SHOPS = { mechanic = true, firegarage = true, policegarage = true }
local FITTED_OUT = 3
local LOUD = { radius = 20, every = 7000, sound = "RVFImpactWrench" }

local BY_PLACE = {
    wheel = { jack = 0.1, air = 0.1, lift = 0.2, lamp = 0.05 },
    gearbox = { jack = 0.1, air = 0.05, creeper = 0.1, lift = 0.25, lamp = 0.05 },
    engine = { air = 0.05, lamp = 0.05 },
    cooling = { lamp = 0.05 },
    fuel = { creeper = 0.05, lift = 0.1, jack = 0.05 },
    intake = { lamp = 0.05 },
    chassis = { creeper = 0.15, lamp = 0.05 },
    exhaust = { jack = 0.1, creeper = 0.1, lift = 0.25, lamp = 0.05 },
}
local BY_JOB = {
    tireRotation = { jack = 0.15, air = 0.25, lift = 0.25 },
    engineOil = { jack = 0.1, creeper = 0.1, lift = 0.25, drain = 0.15 },
    gearboxFluid = { jack = 0.1, creeper = 0.1, lift = 0.25, drain = 0.1 },
    gearbox = { jack = 0.05, air = 0.15, creeper = 0.05, lift = 0.2, lamp = 0.05 },
    starter = { jack = 0.1, air = 0.05, creeper = 0.1, lift = 0.2, lamp = 0.05 },
    takeStarter = { jack = 0.1, air = 0.05, creeper = 0.1, lift = 0.2, lamp = 0.05 },
    fuelPump = { jack = 0.1, creeper = 0.1, lift = 0.25 },
    takeFuelPump = { jack = 0.1, creeper = 0.1, lift = 0.25 },
    drainFuel = { drain = 0.1, creeper = 0.05 },
    coolant = { drain = 0.15 },
    waterPump = { drain = 0.05, air = 0.05, lamp = 0.05 },
    radiator = { drain = 0.05, lamp = 0.05 },
    swap_gearbox = { jack = 0.05, air = 0.1, creeper = 0.05, lift = 0.2, lamp = 0.05 },
    swap_springs = { jack = 0.1, air = 0.15, lift = 0.2 },
    swap_exhaust = { jack = 0.1, creeper = 0.1, lift = 0.3, lamp = 0.05 },
    swap_out = { air = 0.15, lift = 0.1, jack = 0.05 },
    swap_fit = { air = 0.15, lift = 0.1, jack = 0.05 },
    pullEngine = { air = 0.15, lift = 0.1, jack = 0.05 },
    refitEngine = { air = 0.15, lift = 0.1, jack = 0.05 },
    tapStarter = {}, topUp = {}, plugIn = {}, sprayFluid = {}, fluidHolder = {}, treatFuel = {}, coolantTest = {}, clearWax = {}, exhaustFluid = {},
}

local function helps(id)
    return BY_JOB[R.wordsFor(id)] or BY_PLACE[R.SERVICES[id].place] or {}
end

local wanted = {}
for _, tool in pairs(Shop.TOOLS) do
    for i, name in ipairs(tool.items) do
        tool.items[i] = "RVFRoadworthy." .. name
        wanted[tool.items[i]] = true
    end
end

local LOOK_AGAIN_MS = 500
local looks = {}

local function isShop(square, kinds)
    local room = square and square:getRoom()
    if not room then return false end
    return SHOPS[room:getName()] == true or kinds >= FITTED_OUT
end

function Shop.around(vehicle)
    local id, ms = vehicle:getId(), getTimestampMs()
    local last = looks[id]
    if last and ms - last.at < LOOK_AGAIN_MS then return last end
    local found, kinds = { at = ms, items = {} }, 0
    local x, y, z = math.floor(vehicle:getX()), math.floor(vehicle:getY()), math.floor(vehicle:getZ())
    for sx = x - Shop.REACH, x + Shop.REACH do
        for sy = y - Shop.REACH, y + Shop.REACH do
            local square = getCell():getGridSquare(sx, sy, z)
            local objects = square and square:getWorldObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                local object = objects:get(i)
                local item = object:getItem()
                local type = item and item:getFullType()
                local beside = type == Shop.LIFT and not R.Lift.over(vehicle, object)
                if wanted[type] and not beside and not found.items[type] then found.items[type], kinds = true, kinds + 1 end
            end
        end
    end
    found.power = R.Cold.outlet(vehicle) ~= nil
    found.shop = isShop(getCell():getGridSquare(x, y, z), kinds)
    looks[id] = found
    return found
end

local function ready(tool, look, character)
    if tool.power and not look.power then return false end
    for _, type in ipairs(tool.items) do
        if not look.items[type] and character:getInventory():getItemCountRecurse(type) == 0 then return false end
    end
    return true
end

function Shop.helping(character, vehicle, id)
    local saves, list, sum = helps(id), {}, 0
    local kind, look
    for _, name in ipairs(Shop.ORDER) do
        local tool = Shop.TOOLS[name]
        if saves[name] then
            look, kind = look or Shop.around(vehicle), kind or R.kindOf(vehicle)
            local covered = LIFT_DOES[name] and list.lift
            if not covered and (not tool.light or Shop.LIGHT[kind]) and ready(tool, look, character) then
                list[#list + 1] = { id = name, saves = saves[name], icon = tool.items[#tool.items] }
                list[name], sum = true, sum + saves[name]
            end
        end
    end
    if look and look.shop then
        list[#list + 1] = { id = "shop", saves = Shop.IN_A_SHOP }
        sum = sum + Shop.IN_A_SHOP
    end
    local most = math.min(1, Shop.MOST / math.max(sum, 0.01))
    for _, one in ipairs(list) do one.saves = one.saves * most end
    return list, sum * most
end

function Shop.instead(character, vehicle, id, type)
    local kind
    for name, tool in pairs(Shop.TOOLS) do
        if tool.standsFor and tool.standsFor[type] then
            kind = kind or R.kindOf(vehicle)
            if (not tool.light or Shop.LIGHT[kind]) and ready(tool, Shop.around(vehicle), character) then return name end
        end
    end
    return nil
end

local FROM_ABOVE = { swap_out = true, swap_fit = true, pullEngine = true, refitEngine = true }

function Shop.lifts(character, vehicle, id)
    if FROM_ABOVE[R.wordsFor(id)] then return false end
    return Shop.helping(character, vehicle, id).lift == true
end

function Shop.noise(character, vehicle, id)
    local list = Shop.helping(character, vehicle, id)
    return list.air and LOUD or nil
end
