-- The PDA's garage, base, signs, tip-offs and forecast on the server
local W = dofile("tools/lua-tests/handheld_world.lua")
local G, command, lastTold = W.G, W.command, W.lastTold
function ZombRand() return 50 end

require "RVFHandheld/Garage"
require "RVFHandheld/Contacts"
local H = RVFHandheld
local Garage, Contacts, record = H.Server.Garage, H.Server.Contacts, H.Server.record

local trevor, dana = W.newPlayer("trevor"), W.newPlayer("dana")
local truck = W.newVehicle("Base.PickUpTruck", 100, 100)
truck.parts.TireRearLeft.condition, truck.parts.TireFrontRight.empty, truck.parts.Battery.charge, truck.fuel = 38, true, 0.18, 62.7

local function give(player, id, rank)
    record(player).ranks[id] = rank
    H.setPerson(player.name, record(player).ranks, {})
end

-- The list of driven vehicles
trevor.vehicle = truck
G.fire("EveryOneMinute")
G.same(#Garage.of(trevor), 0, "a passenger's ride is not noted")
truck.seats[0] = trevor
G.fire("EveryOneMinute")
G.fire("EveryOneMinute")
G.same(#Garage.of(trevor), 1, "a driven vehicle stands on the list once")
truck.modData.RVFHandheldJob, record(trevor).garage = 7, nil
G.fire("EveryOneMinute")
G.same(#Garage.of(trevor), 0, "a lent truck does not")
truck.modData.RVFHandheldJob = nil
G.fire("EveryOneMinute")

trevor.x, trevor.y = 110, 100
command("garage", trevor)
local shown = lastTold("garage").vehicles[1]
G.check(shown.far and not shown.fuel, "without the perk the PDA only knows where it stands")
give(trevor, "haul-a3", 1)
command("garage", trevor)
shown = lastTold("garage").vehicles[1]
G.same(shown.fuel .. " " .. shown.battery .. " " .. shown.engine, "62 18 100", "with Walk-Around it reads fuel, battery and engine")
G.same(table.concat(shown.wheels, " "), "100 0 38 100", "every tire, a missing one as 0")
G.same(shown.tires, 0, "and the worst of them")
trevor.x = 200
command("garage", trevor)
G.check(lastTold("garage").vehicles[1].far, "100 tiles is too far for the first rank")
give(trevor, "haul-a3", 2)
command("garage", trevor)
G.check(not lastTold("garage").vehicles[1].far, "but not for the second")
G.vehicles[1] = nil
command("garage", trevor)
G.check(lastTold("garage").vehicles[1].missing, "the PDA notices when it is not where it was left")
G.vehicles[1] = truck
command("garage", trevor)
G.check(not lastTold("garage").vehicles[1].missing, "and when it is back")
for i = 1, 14 do
    local other = W.newVehicle("Base.CarNormal", 300 + i * 10, 300)
    other.seats[0], trevor.vehicle = trevor, other
    G.fire("EveryOneMinute")
end
G.same(#Garage.of(trevor), 12, "the list holds twelve")
command("forgetVehicle", trevor, { id = Garage.of(trevor)[1].id })
G.same(#Garage.of(trevor), 11, "one can be taken off")
trevor.vehicle = nil

-- Tire Care
local tire = truck.parts.TireFrontLeft
trevor.vehicle, truck.seats[0], tire.amount = truck, trevor, 30
give(trevor, "mech-b1", 1)
G.fire("EveryOneMinute")
tire.condition, tire.amount = 99, 29
G.fire("EveryOneMinute")
G.same(tire.condition .. " " .. tire.amount, "100 30", "a point of wear and air comes back")
tire.condition = 90
G.fire("EveryOneMinute")
G.same(tire.condition, 90, "what a crash broke stays broken")
tire.tire, tire.condition = "another", 89
G.fire("EveryOneMinute")
G.same(tire.condition, 89, "a swapped tire is not the old one")
trevor.vehicle, truck.seats[0] = nil, nil

-- The base, and Fleet Care
trevor.x, trevor.y = 105, 100
command("setBase", trevor)
G.same(lastTold("garage").base.x, 105, "the base is where you stand")
G.fire("EveryHours")
W.hours = W.hours + 72
G.fire("EveryHours")
G.same(truck.parts.TireRearLeft.condition, 38, "without the perk nothing mends")
give(trevor, "mech-c2", 1)
G.fire("EveryHours")
W.hours = W.hours + 72
G.fire("EveryHours")
G.same(truck.parts.TireRearLeft.condition, 44, "three days at the base mend two points a day")
G.fire("EveryHours")
G.same(truck.parts.TireRearLeft.condition, 44, "once")
W.hours = W.hours + 24 * 100
G.fire("EveryHours")
G.same(truck.parts.TireRearLeft.condition, 72, "a long time away counts as two weeks")
G.same(truck.parts.TireFrontRight.condition, 100, "a missing tire stays as it is")

local function day(sky, low, high, clouds)
    return setmetatable({ getTemperature = function() return { getTotalMin = function() return low end, getTotalMax = function() return high end } end,
        getCloudiness = function() return { getDayMean = function() return clouds or 0 end } end }, { __index = function(_, name) return function() return name == sky end end })
end
local days = { day("isHasStorm", 9, 16), day("isHasFog", 2, 8), day("", 4, 12), day("", 4, 12, 0.8), day("isWeatherStarts", 1, 3) }
function getClimateManager() return { getClimateForecaster = function() return { getForecast = function(_, offset) return days[offset] end } end } end

-- Signs
command("placeSign", trevor, { text = "Fuel here" })
command("places", trevor)
G.same(#lastTold("places").signs, 0, "no signs without Waypost")
give(trevor, "nomad-c1", 1)
command("placeSign", trevor, { text = "Fuel\nhere, and a text that is much too long for a sign" })
local sign = lastTold("places").signs[1]
G.same(sign.text, "Fuelhere, and a text that is muc", "a sign is one short line")
for _ = 1, 4 do command("placeSign", trevor, {}) end
G.same(#lastTold("places").signs, 3, "three signs at most")
command("removeSign", dana, { id = sign.id })
G.same(#lastTold("places").signs, 3, "nobody takes down another's sign")
command("removeSign", trevor, { id = sign.id })
G.same(#lastTold("places").signs, 2, "its owner does")

-- Tip-offs
local store = H.siteById["muldraugh-food-1"]
trevor.x, trevor.y = store.x1, store.y1
G.same(Contacts.tip(trevor), nil, "no tips without the perk")
give(trevor, "scav-b2", 2)
W.visited = true
G.same(Contacts.tip(trevor), nil, "no tip for a place somebody has been in")
W.visited = false
G.same(Contacts.tip(trevor), store, "the nearest place nobody has been in")
G.same(lastTold("places").tips[1].site, store.id, "it goes on the map")
G.same(Contacts.tip(trevor), nil, "the next one takes its time")
for _ = 1, 24 * 6 do
    W.hours = W.hours + 1
    G.fire("EveryHours")
end
G.same(#record(trevor).tips, 3, "three tips in a week")
W.hours = W.hours + 24 * 30
Contacts.tip(trevor)
G.same(#record(trevor).tips, 1, "old tips go")

-- The forecast
give(trevor, "nomad-b1", 1)
command("places", trevor)
G.same(#lastTold("places").forecast, 2, "two days ahead at the first rank")
give(trevor, "nomad-b1", 2)
command("places", trevor)
local skies = {}
for i, forecast in ipairs(lastTold("places").forecast) do skies[i] = forecast.sky end
G.same(table.concat(skies, " "), "storm fog clear clouds showers", "five at the second, each with its sky")
G.same(lastTold("places").forecast[1].low, 9, "and its temperatures")
command("places", dana)
G.same(#lastTold("places").forecast, 0, "nobody else sees it")

-- Both mods carry the same road finder
local function roads(path)
    local text = io.open(path):read("*a")
    return text:sub(text:find("\n", text:find("local UI = ", 1, true), true), -1)
end
G.check(roads("mods/Interface/RVFUI/42/media/lua/client/RVFUI/Roads.lua") == roads("mods/Careers/RVFHandheld/42/media/lua/client/RVFHandheld/Roads.lua"),
    "the PDA's road finder is RVF UI's, apart from its first lines")
G.same(G.logged("stopped until the next start"), 0, "no part of the PDA had an error")
G.finish()
