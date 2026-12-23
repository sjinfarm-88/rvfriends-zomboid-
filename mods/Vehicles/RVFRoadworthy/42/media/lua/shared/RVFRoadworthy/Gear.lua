require "RVFRoadworthy/Schedule"

-- Running gear: tires, brakes, shocks and exhaust last as many miles as real ones, and the jobs that go with them
local R = RVFRoadworthy
local Gear = {}
R.Gear = Gear

local AA1 = "https://www.aa1car.com/library/car_parts_replaced.htm"
local MICHELIN = "https://www.michelinman.com/auto/auto-tips-and-advice/tire-maintenance/tire-rotation"
local FIFTH_WHEEL = "https://www.truckinginfo.com/articles/why-proper-fifth-wheel-maintenance-is-important"
local ACURA = "https://www.manualslib.com/manual/803928/Acura-Mdx-2002.html?page=291"
local LIGHT = { "car", "pickup", "van", "motorhome", "dieselpickup", "dieselvan" }
local ENGINES = { "semi", "truck", "bus", "coach", "armytruck", "dieselpickup", "dieselvan", "car", "pickup", "van", "motorhome" }

-- Miles until a new part is worn out. Car tires: cars.com, car brakes and shocks: the plan page, exhaust: AA1Car.
-- Truck tires run "hundreds of thousands of miles" (Tire Review); the other truck figures are our estimate
Gear.LIFE = {
    light = { Tire = 50000, Brake = 75000, Suspension = 75000, Muffler = 100000 },
    heavy = { Tire = 200000, Brake = 400000, Suspension = 250000, Muffler = 300000 },
}
-- Steering and braking wear the front tires faster; rough ground, a dry hitch plate and bare pads have no published figure
Gear.FRONT, Gear.REAR = 1.4, 0.6
Gear.OFF_ROAD = 4
Gear.BARE_PADS = 75
Gear.DRY_HITCH = 1
Gear.DAYS_A_PSI = 30

local function each(kinds, plan)
    local on = {}
    for _, kind in ipairs(kinds) do on[kind] = plan end
    return on
end

local function add(id, before, service)
    service.gear, service.skill = true, service.skill or "Mechanics"
    R.addService(id, before, service)
end

add("brakePads", "linings", {
    name = "Replace the brake pads and shoes", icon = "Item_RVFRoadworthy_BrakePads", manual = "diesel",
    on = each(LIGHT, { life = 50000 }), wears = "lining",
    source = AA1 .. " (30,000 to 70,000 miles)",
    place = "wheel", hours = { 2, 3 }, tools = { "Wrench", "LugWrench", "Jack" }, items = { { "RVFRoadworthy.BrakePads", 1 } }, xp = 12,
})
add("tireRotation", "belts", {
    name = "Rotate the tires", icon = "Item_LugWrench", manual = "diesel",
    on = each(LIGHT, { miles = 6000 }),
    source = MICHELIN .. " (5,000 to 7,000 miles); 1994 Pontiac Bonneville manual (6,000 miles)",
    place = "wheel", hours = { 0.5, 1 }, tools = { "LugWrench", "Jack" }, xp = 4,
})
add("batteryTerminals", "belts", {
    name = "Clean the battery terminals", icon = "Item_CarBattery", manual = "diesel",
    on = each(ENGINES, { days = 180 }), source = ACURA .. " (looked at monthly; cleaning them twice a year is our estimate)",
    place = "battery", hours = { 0.15, 0.3 }, tools = { "Wrench" },
    fill = { spring = { "Base.BakingSoda", 1 }, assisted = { "Base.BakingSoda", 1 }, hydraulic = { "Base.BakingSoda", 1 } }, skill = "Electricity", xp = 2,
})
add("hitchPlate", "legs", {
    name = "Grease the fifth wheel plate", icon = "Item_RVFRoadworthy_GreaseGun", manual = "trailers",
    on = { semi = { miles = 30000, days = 90 } }, source = FIFTH_WHEEL,
    place = "hitch", hours = { 0.15, 0.3 }, fill = { spring = { "RVFRoadworthy.GreaseTube", 1 } }, xp = 2,
})

local function chance(odds)
    return ZombRandFloat(0, 1) < odds
end

function Gear.ours(vehicle)
    local set = SandboxVars.RVFRoadworthy
    return (not set or set.Gear ~= 2) and R.enginesOurs() and R.kindOf(vehicle) ~= nil
end

local function lives(kind)
    local brakes = R.KINDS[kind].brakes
    return (brakes == "spring" or brakes == "assisted") and Gear.LIFE.heavy or Gear.LIFE.light
end

-- Which parts of a vehicle wear is the same for all of its script, so it is looked up once
local worn = {}

local function partsOf(vehicle)
    local script = vehicle:getScript():getName()
    if worn[script] then return worn[script] end
    local list = {}
    for i = 0, vehicle:getPartCount() - 1 do
        local id = vehicle:getPartByIndex(i):getId()
        for name in pairs(Gear.LIFE.light) do
            if string.find(id, "^" .. name) then list[#list + 1] = { index = i, name = name, front = string.find(id, "Front") ~= nil } end
        end
    end
    worn[script] = list
    return list
end

-- How much faster than on an even road, with good care, this part wears
local function pace(part, state, rough, now)
    if part.name == "Brake" then return (state.lining or 0) >= 1 and Gear.BARE_PADS or 1 end
    local by = rough and part.name ~= "Muffler" and Gear.OFF_ROAD or 1
    if part.name ~= "Tire" then return by end
    if R.SERVICES.tireRotation.on[state.kind] then return by * (part.front and Gear.FRONT or Gear.REAR) end
    return part.front and by * (1 + Gear.DRY_HITCH * R.State.late(state, "hitchPlate", now)) or by
end

local function wear(vehicle, state, miles, now)
    local rough, changed, life = vehicle:isDoingOffroad(), false, lives(state.kind)
    for _, entry in ipairs(partsOf(vehicle)) do
        local part = vehicle:getPartByIndex(entry.index)
        if part:getInventoryItem() and part:getCondition() > 0 and chance(miles * 100 / life[entry.name] * pace(entry, state, rough, now)) then
            part:setCondition(part:getCondition() - 1)
            vehicle:transmitPartCondition(part)
            changed = true
        end
    end
    if changed then vehicle:updatePartStats() end
end

local function seep(vehicle, minutes)
    local psi = minutes / 60 / 24 / Gear.DAYS_A_PSI
    for _, entry in ipairs(partsOf(vehicle)) do
        local part = vehicle:getPartByIndex(entry.index)
        local lost = entry.name == "Tire" and part:getInventoryItem() and math.floor(psi) + (chance(psi % 1) and 1 or 0) or 0
        if lost > 0 then part:setContainerContentAmount(math.max(0, part:getContainerContentAmount() - lost), false, true) end
    end
end

function Gear.step(vehicle, state, miles, minutes, now)
    state.crust = R.State.late(state, "batteryTerminals", now)
    if not Gear.ours(vehicle) then return end
    if miles > 0 then wear(vehicle, state, miles, now) end
    if minutes > 0 then seep(vehicle, minutes) end
end

function Gear.rotate(vehicle)
    for _, side in ipairs({ "Left", "Right" }) do
        local a, b = vehicle:getPartById("TireFront" .. side), vehicle:getPartById("TireRear" .. side)
        if a and b and a:getInventoryItem() and b:getInventoryItem() then
            local worn, air = a:getCondition(), a:getContainerContentAmount()
            a:setCondition(b:getCondition())
            a:setContainerContentAmount(b:getContainerContentAmount(), false, true)
            b:setCondition(worn)
            b:setContainerContentAmount(air, false, true)
            vehicle:transmitPartCondition(a)
            vehicle:transmitPartCondition(b)
        end
    end
    vehicle:updatePartStats()
end
