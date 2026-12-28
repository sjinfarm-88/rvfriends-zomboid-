local S = dofile("tools/lua-tests/handheld_day.lua")
local G, H, shows, answer, lastSent, player = S.G, RVFHandheld, S.shows, S.answer, S.lastSent, S.player
local Work, Way, near, taken = H.Work, H.Way, S.near, S.haul

for _, job in ipairs(S.jobs) do
    if not H.siteById[job.to] or job.from and not H.siteById[job.from] then G.check(false, "the test names a place that is not there: " .. job.id .. " " .. job.to .. " " .. tostring(job.from)) end
end
S.sendState()
G.fire("OnTick")
G.check(lastSent("jobs"), "the PDA asks for the board by itself")
S.fullDay()

H.open()
local window = H.Window.shown
S.wait(2000)
S.draw(window)

local presses = 0
local function push(key)
    presses = presses + 1
    S.pushKey(window, key)
    S.draw(window)
end
local function click(text)
    presses = presses + 1
    S.clickText(window, text)
    S.draw(window)
end
local function job(name, limit)
    G.check(presses <= limit, name .. " takes " .. presses .. " presses, at most " .. limit)
    presses = 0
end

push("jobs")
G.same(Work.jobs[1].id, 1, "my own job stands first")
G.same(Work.jobs[#Work.jobs].id, 7, "a job somebody else has stands last")
shows("GROCERIES", "the board lists the loads")
shows("Warehouse in Muldraugh", "with where they come from")
shows("Grocery store in Rosewood", "and where they go")
shows("31 H LEFT", "how long is left")
shows("NEEDS HAZMAT LICENSE", "which one asks for a perk")
shows("NEEDS 65 TRUST", "or for more trust")
presses = 0
push("jobs")
push("soft2")
G.check(not S.drawnText():find("GASOLINE", 1, true), "a key under the glass leaves the other kinds out")
shows("12, any of these: Bandage, Sterilized Bandage", "a job says what it wants")
S.tells("Bring them to the door and hand them in.", "and how it goes")
click("TAKE IT")
G.same(lastSent("takeJob").id, 3, "and can be taken")
job("taking an errand", 3)
push("soft6")
shows("TAKEN BY DEE", "a job says who has it")
push("soft1")
click("GASOLINE")
click("SEE THE PERK")
G.same(window.page .. " " .. H.SkillPage.selected.id, "skills haul-c0", "a load behind a perk leads to it")

local function part(id, free)
    return { getId = function() return id end, getItemContainer = function() return free and { getFreeCapacity = function() return free end } or nil end }
end
local truckParts = { part("TruckBed", 80), part("GloveBox", 5), part("SeatFrontLeft", 20), part("Engine") }
G.vehicles = { { getId = function() return 77 end, getScriptName = function() return "Base.PickUpTruck" end, getPartCount = function() return #truckParts end,
    getPartByIndex = function(_, i) return truckParts[i + 1] end } }
function player:DistTo() return 3 end
S.wait(1000)
presses = 0
push("jobs")
push("soft5")
click("INTO DASH BULLDRIVER")
G.same(#S.queue, 5, "one click loads all that fits into the vehicle that stands near, piece by piece")
job("loading a truck", 3)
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
S.wait(1000)
S.draw(window)
presses = 0
push("jobs")
push("soft5")
click("HAND IT OVER")
S.queue[#S.queue]:perform()
G.same(lastSent("handOver").id, 1, "the receiver takes it with one click")
job("handing over", 3)
answer("jobNews", { what = "paid", job = taken, amount = 260 })
S.draw(window)
push("radio")
shows("Groceries done. You earned $260.", "and the mail says what it paid")
player.x, player.y = x, y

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

local streets = os.getenv("HANDHELD_STREETS") and dofile(os.getenv("HANDHELD_STREETS")) or {
    { name = "Dixie Highway", width = 15, points = { near.x, near.y + 40, near.x, store.y + 40, store.x, store.y + 40 } }, { name = "Oak St", width = 6, points = { near.x, near.y + 90, near.x + 200, near.y + 90 } } }
getLotDirectories = nil
H.Roads.readGame = function() return streets end
taken.loaded = 8
presses = 0
push("jobs")
click("GROCERIES")
click("SHOW MAP")
G.same(window.page, "map", "a job leads to the map")
local map = window.map
G.check(map:getIsVisible(), "which shows")
shows("Reading the roads", "a map without its roads yet says so")
for _ = 1, 4000 do G.fire("OnTick") end
G.check(#Way.mainRoads() > 0, "looking at the map is enough to get the main roads")
S.draw(window)
G.check(not S.drawnText():find("Reading the roads", 1, true), "and then the word is gone")
click("GO THERE")
job("a route to a job", 4)
for _ = 1, 4000 do G.fire("OnTick") end
G.check(Way.path() and #Way.path() > 2, "the way follows the roads")
G.same(#Way.mainRoads() > 0, true, "the main roads are printed")
S.wait(300)
S.draw(window, "map-route")
shows("DELIVER", "the panel tells what the pin is")
shows("STOP ROUTE", "and the way can be ended")
map.mapAPI:setZoom(13)
S.draw(window, "map-far")
shows("Muldraugh", "the map names the towns")
map.mapAPI:setZoom(11.5)
map.mapAPI:centerOn(8200, 8200)
S.draw(window, "map-far")
map.mapAPI:setZoom(16)
map:goToMe()
S.draw(window, "map-close")
local pin
for _, entry in ipairs(H.MapPage.pins()) do if entry.kind == "vehicle" and entry.id == 11 then pin = entry end end
local px, py = map:spot(pin.x, pin.y)
map:onMouseDown(px, py)
map:onMouseUp(px, py)
G.same(H.MapPage.selected.kind, "vehicle", "a click on a pin picks it")
local ax, ay = map:getAbsoluteX(), map:getAbsoluteY()
G.mouseX, G.mouseY = ax + 400, ay + 300
map:onMouseDown(400, 300)
local before = map.mapAPI.x
G.mouseX = ax + 300
map.mapAPI.uiToWorldX = function(self, ux) return self.x + (ux - map.width / 2) end
map:onMouseMove()
map:onMouseUp(300, 300)
G.check(map.mapAPI.x ~= before and H.MapPage.selected.kind == "vehicle", "dragging moves the map and picks nothing")
G.mouseX, G.mouseY = nil, nil
presses = 0
push("map")
push("soft4")
shows("YOUR SIGNS: 1 OF 3", "Waypost shows how many signs are left")
window.box:setText("Fuel here")
click("PUT IT HERE")
G.same(lastSent("placeSign").text, "Fuel here", "and places one")
job("a sign", 3)
Way.clear()
G.same(Way.goal(), nil, "the way can be cleared")

push("rig")
job("looking at the vehicle", 1)
G.check(not map:getIsVisible() and not window.box:getIsVisible(), "the map stays on its own page")
shows("FUEL 62%", "the garage lists what you drove")
push("soft2")
S.tells("The battery is running low. A long drive charges it.", "and names the weakest part")
push("soft1")
click("STEPVAN")
S.tells("Too far away to read its gauges. The next rank reaches further.", "a far vehicle keeps its gauges to itself")
click("SET BASE HERE")
G.check(lastSent("setBase"), "a base can be set")

presses = 0
push("body")
shows("LEFT FOREARM", "the wounds are listed")
shows("BANDAGE NOW", "with what to do")
shows("BANDAGED", "and what is done")
job("the worst wound", 1)
push("wx")
S.draw(window)
G.check(S.drawnText():find("TOMORROW: STORM", 1, true) ~= nil, "a station key is heard on the dial")
job("tomorrow's weather", 1)
push("card")
shows("$1,240", "the card opens the bank")
click("TAKE CASH")
G.check(lastSent("takeCash"), "which pays out")
shows("CASH PAID OUT", "and says so on the slip")
job("cash", 2)
push("notes")
window.box:setText("Oil for the coach")
click("WRITE IT")
shows("Oil for the coach", "a note is written")
job("a note", 2)
click("Oil for the coach")
shows("CLEAR DONE", "and ticked with a click")
G.same(H.Notes.open(), 0, "so none is open")

push("home")
G.same(H.Me.danger(player), 2, "five dead in the scope are danger two")
local zoom = H.Machine.now.zoom
push("closer")
G.same(H.Machine.now.zoom, zoom + 1, "the scope comes closer")
push("wider")
G.same(H.Machine.now.zoom, zoom, "and goes wider")
push("mic")
S.tells("MIC ON. NOBODY HEARS YOU", "the mic says what it does today")
push("print")
shows("NO PAPER ROLL YET", "and so does the printer")
push("lamp-link")
G.same(window.page .. window.tab, "homecrew", "the green lamp leads to the crew")
push("lamp-msg")
G.same(window.page .. window.tab, "radiomail", "the red one to the mail")
push("lamp-low")
G.same(window.page, "rig", "the amber one to the vehicle")
for _ = 1, 3 do push("back") end
G.same(window.page .. window.tab, "homeme", "the red key walks back")

local kx, ky, kw, kh = H.Rack.box(window, H.RACK.hits.knob)
G.mouseX, G.mouseY = window:getAbsoluteX() + kx + kw / 4, window:getAbsoluteY() + ky + kh - 2
window:onMouseDown(kx + kw / 4, ky + kh - 2)
window:onMouseUp()
S.draw(window)
G.check(not H.Machine.isOn(), "the knob all the way left switches the rack off")
G.check(not S.drawnText():find("YOU|", 1, true), "and the glass is dark")
window:onMouseWheel(-1)
G.check(H.Machine.isOn(), "the wheel over the knob switches it on")
G.mouseX, G.mouseY = nil, nil
local played = table.concat(S.sounds, " ")
G.check(played:find("RVFHandheld_key_full", 1, true) and played:find("RVFHandheld_knob_full", 1, true) and played:find("RVFHandheld_switch_full", 1, true) and played:find("RVFHandheld_tap_full", 1, true), "keys, knob, switch and glass each have a sound")
local script = io.open("mods/Careers/RVFHandheld/42/media/scripts/rvfhandheld_sounds.txt"):read("*a")
for _, sound in ipairs(S.sounds) do G.check(script:find("sound " .. sound .. " ", 1, true), "the game knows " .. sound) end

H.Window.close()
G.fire("OnGameStart")
G.fire("OnTick")
S.draw(H.Card.shown, "card-job")
shows("Groceries: Rosewood", "the card carries the job")
answer("jobs", { jobs = {}, trust = {}, cash = 0, jobsDone = 0 })
H.open("jobs")
S.wait(2000)
S.draw(H.Window.shown)
shows("NO SUCH JOBS TODAY", "an empty board says so")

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
