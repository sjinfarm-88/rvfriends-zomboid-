-- The PDA's Jobs, Map and Garage pages, in its own window
local S = dofile("tools/lua-tests/handheld_screen.lua")
local G, sent, shows = S.G, S.sent, S.shows
local H, player = S.loadPDA(), S.player
local Work, Way = H.Work, H.Way

local function answer(command, args)
    args.user = "Rex"
    G.fire("OnServerCommand", H.MODULE, command, args)
end
local function lastSent(command)
    for i = #sent, 1, -1 do
        if sent[i].command == command then return sent[i].args end
    end
end

local near = H.siteById["muldraugh-warehouse-1"]
player.x, player.y = near.x2 + 4, near.y2 + 4
S.sendState({ ranks = { ["haul-a1"] = 3, ["haul-a2"] = 3, ["haul-a3"] = 1, ["haul-b1"] = 1, ["haul-c1"] = 1, ["nomad-b1"] = 1, ["nomad-c1"] = 1 } })
G.fire("OnServerCommand", H.MODULE, "ranks", { user = "Rex", ranks = { ["nomad-c1"] = 1 }, picks = {} })
G.fire("OnTick")
G.check(lastSent("jobs"), "the PDA asks for the board by itself")

local taken = { id = 1, kind = "haul", goods = "groceries", unit = "Carton", units = 8, done = 0, loaded = 2, from = "muldraugh-warehouse-1", to = "rosewood-food-1", miles = 2.5,
    pay = 260, xp = 320, sender = "dispatch", state = "taken", by = "Rex", byName = "Rex", due = 40, hours = 58, condition = 92, minTrust = 10 }
local jobs = {
    { id = 2, kind = "haul", goods = "gasoline", unit = "FreightDrum", units = 20, from = "west-fuel-1", to = "rosewood-garage-1", miles = 6.2, pay = 585, xp = 1045,
        sender = "fuel", state = "open", hours = 72, minTrust = 10, done = 0, condition = 100, perks = { "haul-c0" } },
    taken,
    { id = 3, kind = "wanted", want = "bandages", units = 12, to = "muldraugh-medical-1", pay = 85, xp = 185, sender = "relief", state = "open", hours = 72, done = 0 },
    { id = 4, kind = "clear", units = 20, to = "march-church-1", pay = 140, xp = 200, sender = "watch", state = "open", hours = 48, done = 0 },
    { id = 5, kind = "haul", goods = "machines", unit = "FreightPallet", units = 2, from = "muldraugh-warehouse-1", to = "riverside-hardware-1", miles = 5.8, pay = 425, xp = 585,
        sender = "wreckers", state = "open", hours = 28, minTrust = 65, rush = true, done = 0, condition = 100, perks = { "haul-c1" } },
    { id = 6, kind = "haul", goods = "produce", unit = "FreightSack", units = 8, from = "ekron-farm-1", to = "brandenburg-food-1", miles = 2.1, pay = 50, xp = 290, sender = "farmers",
        state = "open", hours = 32, minTrust = 10, lent = true, done = 0, condition = 100 },
    { id = 7, kind = "tow", vehicle = "Base.Van", units = 1, from = "west-diner-1", to = "west-garage-1", miles = 0.6, pay = 65, xp = 285, sender = "wreckers", state = "taken",
        by = "Dee", byName = "Dee", hours = 50, done = 0, perks = { "haul-c1" } },
}
for _, job in ipairs(jobs) do
    if not H.siteById[job.to] or job.from and not H.siteById[job.from] then G.check(false, "the test names a place that is not there: " .. job.id .. " " .. job.to .. " " .. tostring(job.from)) end
end
answer("jobs", { jobs = jobs, trust = { dispatch = 72, wreckers = 55, relief = 20 }, cash = 1240, jobsDone = 14 })
answer("places", { signs = { { id = 1, by = "Rex", text = "Coach parked here", x = near.x1 - 300, y = near.y1 + 200 }, { id = 2, by = "Dee", text = "", x = near.x1 + 500, y = near.y1 } },
    tips = { { site = "march-food-1", day = 0 } }, forecast = { { sky = "storm", low = 9, high = 16 }, { sky = "clear", low = 4, high = 12 } } })
answer("garage", { vehicles = {
    { id = 11, script = "Base.PickUpTruck", x = player.x + 6, y = player.y, hour = 9, fuel = 62, engine = 81, tires = 38, brakes = 73, battery = 18, wheels = { 72, 81, 38, 55 } },
    { id = 12, script = "Base.StepVan", x = near.x1 - 900, y = near.y1 + 700, hour = -20, far = true },
    { id = 13, script = "Base.SmallCar", x = 100, y = 100, hour = -80, far = true, missing = true } }, base = { x = near.x1, y = near.y1 + 400 } })

H.open("jobs")
local window = H.Window.shown
S.draw(window, "jobs")
G.same(Work.jobs[1].id, 1, "my own job stands first")
G.same(Work.jobs[#Work.jobs].id, 7, "a job somebody else has stands last")
shows("Groceries, 8 pieces", "the board lists the loads")
shows("Warehouse in Muldraugh to Grocery store in Rosewood", "with where they go")
shows("31 h left", "how long is left")
shows("Needs Hazmat License", "and which perk a load asks for")
shows("Needs 65 trust", "or how much trust")
shows("Taken by Dee", "and who has a taken one")
S.clickText(window, "Errands")
S.draw(window)
G.check(not S.drawnText():find("Gasoline", 1, true), "a filter leaves the others out")
S.clickText(window, "All")
S.draw(window)
S.clickText(window, "Bandages wanted")
S.draw(window, "jobs-errand")
shows("Carry the items there and hand them in.", "a job says how it goes")
S.clickText(window, "Take the job")
G.same(lastSent("takeJob").id, 3, "and can be taken")
S.clickText(window, "Gasoline, 20 pieces")
S.draw(window, "jobs-locked")
shows("Learn Hazmat License first.", "a load behind a perk says so")
S.clickText(window, "Show it on the tree")
G.same(window.page .. " " .. H.PerkPage.selected.id, "perks haul-c0", "and leads to it")
window:showPage("jobs")

-- Loading and handing over
S.clickText(window, "Groceries, 8 pieces")
local function part(id, free)
    return { getId = function() return id end, getItemContainer = function() return free and { getFreeCapacity = function() return free end } or nil end }
end
local truckParts = { part("TruckBed", 80), part("GloveBox", 5), part("SeatFrontLeft", 20), part("Engine") }
G.vehicles = { { getId = function() return 77 end, getScriptName = function() return "Base.PickUpTruck" end, getPartCount = function() return #truckParts end,
    getPartByIndex = function(_, i) return truckParts[i + 1] end } }
function player:DistTo() return 3 end
S.wait(1000)
S.draw(window, "jobs-loading")
shows("Dash Bulldriver (5 fit)", "the job offers the vehicle that stands near, with what fits")
S.clickText(window, "Dash Bulldriver (5 fit)")
G.same(#S.queue, 5, "one click loads all that fits, piece by piece")
G.check(S.queue[1]:isValid(), "while the player stands there")
S.queue[1]:perform()
G.same(lastSent("loadUnit").vehicle, 77, "each piece goes into that vehicle")
answer("jobNews", { what = "noRoom", job = taken })
G.check(G.halo:find("no more room", 1, true), "a full vehicle is told over the head")
local menu = {}
G.fire("OnFillWorldObjectContextMenu", 0, { addOption = function(_, text) menu[#menu + 1] = text end }, {}, false)
G.same(menu[1], "Load Groceries into Dash Bulldriver", "a right click on the ground loads too")
local store = H.siteById[taken.to]
local x, y = player.x, player.y
player.x, player.y = store.x1 - 5, store.y1
S.draw(window)
S.clickText(window, "Hand it over")
S.queue[#S.queue]:perform()
G.same(lastSent("handOver").id, 1, "the receiver takes it with one click")
answer("jobNews", { what = "paid", job = taken, amount = 260 })
S.draw(window)
shows("Groceries done. You earned $260.", "and the PDA says what it paid")
player.x, player.y = x, y

-- A crash
local speed = 60
player.vehicle = { getDriver = function() return player end, getCurrentSpeedKmHour = function() return speed end }
S.wait(200)
G.fire("OnTick")
speed = 55
S.wait(200)
G.fire("OnTick")
G.same(lastSent("hitFreight"), nil, "braking does not hurt the load")
speed = 10
S.wait(200)
G.fire("OnTick")
G.same(lastSent("hitFreight").hardness, 7.5, "a crash does, by the speed it took")
player.vehicle = nil

-- The map
local streets = os.getenv("HANDHELD_STREETS") and dofile(os.getenv("HANDHELD_STREETS")) or {
    { name = "Dixie Highway", width = 15, points = { near.x, near.y + 40, near.x, store.y + 40, store.x, store.y + 40 } }, { name = "Oak St", width = 6, points = { near.x, near.y + 90, near.x + 200, near.y + 90 } } }
getLotDirectories = nil
H.Roads.readGame = function() return streets end
taken.loaded = 8
S.draw(window)
S.clickText(window, "Show on the map")
G.same(window.page, "map", "a job leads to the map")
local map = window.map
G.check(map:getIsVisible(), "which shows")
S.draw(window)
S.clickText(window, "Show the way")
for _ = 1, 4000 do G.fire("OnTick") end
G.check(Way.path() and #Way.path() > 2, "the way follows the roads")
G.same(#Way.mainRoads() > 0, true, "the main roads are printed")
S.draw(window, "map")
shows("Groceries", "the panel tells what the pin is")
shows("On the way to Groceries", "and where the way leads")
S.draw(map, "map-view")
shows("Muldraugh", "the map names the towns")
map.mapAPI:setZoom(11.5)
map.mapAPI:centerOn(8200, 8200)
S.draw(map, "map-far")
map.mapAPI:setZoom(16)
map:goToMe()
S.draw(map, "map-close")
local pin
for _, entry in ipairs(H.MapPage.pins()) do if entry.kind == "vehicle" and entry.id == 11 then pin = entry end end
local px, py = map:spot(pin.x, pin.y)
map:onMouseDown(px, py)
map:onMouseUp(px, py)
G.same(H.MapPage.selected.kind, "vehicle", "a click on a pin picks it")
G.mouseX, G.mouseY = 400, 300
map:onMouseDown(400, 300)
local before = map.mapAPI.x
G.mouseX = 300
map.mapAPI.uiToWorldX = function(self, ux) return self.x + (ux - map.width / 2) end
map:onMouseMove()
map:onMouseUp(300, 300)
G.check(map.mapAPI.x ~= before and H.MapPage.selected.kind == "vehicle", "dragging moves the map and picks nothing")
G.mouseX, G.mouseY = nil, nil
S.draw(window, "map-vehicle")
shows("Your signs: 1 of 3", "Waypost shows how many signs are left")
window.signBox:setText("Fuel here")
S.clickText(window, "Put a sign where I stand")
G.same(lastSent("placeSign").text, "Fuel here", "and places one")
Way.clear()
G.same(Way.goal(), nil, "the way can be cleared")

-- The garage
S.clickText(window, "Garage")
G.check(not map:getIsVisible() and not window.signBox:getIsVisible(), "the map stays on its own page")
S.draw(window, "garage")
shows("62% fuel", "the garage lists what you drove")
shows("The battery is running low. A long drive charges it.", "and names the weakest part")
S.clickText(window, "StepVan")
S.draw(window, "garage-far")
shows("Too far away to read its gauges. The next rank reaches further.", "a far vehicle keeps its gauges to itself")
S.clickText(window, "My base is here")
G.check(lastSent("setBase"), "a base can be set")

-- Home and the card
S.clickText(window, "Home")
S.draw(window, "home-jobs")
shows("Groceries to the Grocery store in Rosewood", "Home names the next stop")
shows("48 to 61", "and the forecast of Weather Eye")
window.onClose()
G.fire("OnGameStart")
G.fire("OnTick")
S.draw(H.Card.shown, "card-job")
shows("Groceries: Rosewood", "the card carries the job")
answer("jobs", { jobs = {}, trust = {}, cash = 0, jobsDone = 0 })
H.open("jobs")
S.draw(H.Window.shown, "jobs-none")
shows("Nothing here right now. New jobs come in every few hours.", "an empty board says so")

G.same(#S.missing, 0, "every text is there " .. table.concat(S.missing, " "))
for _, group in ipairs({ { H.Freight.GOODS, "goods_" }, { H.Freight.WANTED, "want_" } }) do
    for _, entry in ipairs(group[1]) do H.text(group[2] .. entry.id) end
end
for _, sender in ipairs(H.Freight.SENDERS) do H.text("sender_" .. sender) end
for _, site in ipairs(H.SITES) do H.siteName(site) end
for unit in pairs(H.Freight.UNIT_WEIGHT) do H.text("unit_" .. unit) end
for i = 0, 7 do H.direction(math.sin(i * math.pi / 4), -math.cos(i * math.pi / 4)) end
G.same(H.direction(1, 0) .. " " .. H.direction(0, 1) .. " " .. H.direction(-1, -1), "east south northwest", "the compass points the right way")
G.same(#S.missing, 0, "and for every kind of job " .. table.concat(S.missing, " "))
G.finish()
