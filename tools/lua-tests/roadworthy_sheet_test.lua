local G = dofile("tools/lua-tests/game.lua")
local ourMods = dofile("tools/lua-tests/our_mods.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/media/"
local texts, unknownTexts, unknownArt, said, drawnArt = {}, {}, {}, {}, {}
for line in io.lines(MOD .. "lua/shared/Translate/EN/IG_UI.json") do
    local key, value = line:match('^%s*"([^"]+)"%s*:%s*"(.*)"')
    if key then texts[key] = value end
end

function require() end
function getTextOrNull(key, ...)
    local value = texts[key]
    if not value then return nil end
    for i = 1, select("#", ...) do
        local with = tostring((select(i, ...)))
        value = value:gsub("%%" .. i, function() return with end)
    end
    return (value:gsub("%%%%", "%%"))
end
function getText(key, ...)
    local value = getTextOrNull(key, ...)
    if not value then unknownTexts[#unknownTexts + 1] = key end
    return value or key
end
function getTexture(name)
    if name:find("^media/ui/RVFRoadworthy/") then
        drawnArt[name:match("rvfr_([%w_]+)%.png$")] = true
        if not ourMods.has("RVFRoadworthy", "42/" .. name) then unknownArt[#unknownArt + 1] = name end
    end
    return name
end

local ms = 0
function getTimestampMs() return ms end
function getItemNameFromFullType(type) return type end
function getScriptManager()
    return { FindItem = function() return { getNormalTexture = function() return "item" end } end }
end
function getGameTime() return { getWorldAgeHours = function() return 5000 end, getMinutesPerDay = function() return 90 end,
        getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return 9 end } end
function ZombRandFloat(low, high) return low + (high - low) * 0.4 end
UIFont = { Small = 1, Medium = 2, Large = 3, Handwritten = 4 }
local TALL = { 19, 23, 29, 40 }
function getTextManager()
    return { MeasureStringX = function(_, font, text) return #text * TALL[font] * 0.45 end, getFontHeight = function(_, font) return TALL[font] end }
end
local screen = { w = 2560, h = 1440 }
function getCore() return { getScreenWidth = function() return screen.w end, getScreenHeight = function() return screen.h end } end
Keyboard = { KEY_ESCAPE = 1, KEY_W = 17 }
JoypadState = { players = {} }
local function perk(name) return { getName = function() return name end } end
Perks = { Mechanics = perk("Mechanics"), Electricity = perk("Electrical"), Maintenance = perk("Maintenance"), MetalWelding = perk("Welding") }
local function coupler(first, second)
    local class = { start = function() end }
    function class:new(_, a, b) return setmetatable({ maxTime = 100, [first] = a, [second] = b }, { __index = self }) end
    return class
end
ISAttachTrailerToVehicle, ISDetachTrailerFromVehicle = coupler("vehicleA", "vehicleB"), coupler("vehicle", "attachment")
local raining = false
function getClimateManager() return { isRaining = function() return raining end } end
ISVehicleMenu = {}
ISBaseTimedAction = { derive = function(class) return setmetatable({}, { __index = class }) end }

local outside = 0
local function drawn(x, y, w, h)
    if x < -1 or y < -1 or x + w > screen.w + 1 or y + h > screen.h + 1 then outside = outside + 1 end
end
ISUIElement = {}
function ISUIElement:derive() return setmetatable({}, { __index = self }) end
function ISUIElement.new(class, x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, { __index = class }) end
function ISUIElement:instantiate() self.javaObject = { DrawTexture = function() end } end
function ISUIElement:addToUIManager() self.up = true end
function ISUIElement:removeFromUIManager() self.up = false end
for _, name in ipairs({ "initialise", "setWantKeyEvents", "setAlwaysOnTop", "setVisible", "update", "drawLine" }) do
    ISUIElement[name] = function() end
end
function ISUIElement:setWidth(v) self.width = v end
function ISUIElement:setHeight(v) self.height = v end
function ISUIElement:getMouseX() return -1 end
function ISUIElement:getMouseY() return -1 end
function ISUIElement:drawRect(...) drawn(...) end
function ISUIElement:drawTextureScaled(_, ...) drawn(...) end
function ISUIElement:drawTextureScaledAspect(_, ...) drawn(...) end
local function write(self, text, x, y)
    drawn(x, y, 0, 0)
    said[text] = true
end
ISUIElement.drawText, ISUIElement.drawTextCentre, ISUIElement.drawTextRight = write, write, write

function ISUIElement:drawTextZoomed(text, x, y, zoom)
    write(self, text, x, y)
    drawn(x, y, #text * 18 * zoom, 40 * zoom)
end

Fluid = { Bleach = 1 }
local carries, level, sits = {}, 3, nil
local player = { x = 0 }
function player:getPlayerNum() return 0 end
function player:getVehicle() return sits end
function player:DistToProper() return 3 end
function player:isDead() return false end
function player:getX() return self.x end
function player:getY() return 0 end
function player:getPerkLevel() return level end
local read = {}
local bag = {}
function player:isRecipeActuallyKnown(name) return read[name] == true end
function player:getInventory()
    return {
        getItemCountRecurse = function(_, type) return carries[type] or 0 end,
        getUsesTypeRecurse = function(_, type) return carries[type] or 0 end,
        getAllTypeRecurse = function(_, type) return G.list(bag[type] or {}) end,
        containsTypeRecurse = function(_, type) return (carries[type] or 0) > 0 end,
    }
end

for _, name in ipairs({ "Kinds", "Air", "Schedule", "Swap", "Hoist", "Log", "Fuel", "Cold", "Exhaust", "Parts", "Salvage", "Engine", "Petrol", "Sensors", "State", "Shop", "Jobs" }) do dofile(MOD .. "lua/shared/RVFRoadworthy/" .. name .. ".lua") end
local R = RVFRW
local near = { items = {} }
R.Shop.around = function() return near end
local snaps, started = {}, nil
R.Client = { of = function(vehicle) return snaps[vehicle] end, ask = function() end, log = function(_, vehicle) return vehicle.state.log end }
for _, name in ipairs({ "Menu", "Rig", "Sheet", "Binder" }) do dofile(MOD .. "lua/client/RVFRoadworthy_" .. name .. ".lua") end
R.Menu.start = function(_, vehicle, id) started = { vehicle = vehicle, id = id } end

local function rig(...)
    local cars = {}
    for i, name in ipairs({ ... }) do
        local car = { data = {} }
        cars[i] = car
        function car:getId() return i end
        function car:getScript() return { getName = function() return name end, getCarModelName = function() end } end
        function car:getPartById(part) 
            if part == "airBrake" then return name == "Truck" or nil end
            return not name:find("Trailer") or nil
        end
        function car:getModData() return self.data end
        function car:getSquare() return true end
        function car:getX() return 0 end
        function car:getY() return 0 end
        function car:getVehicleTowing() return cars[i + 1] end
        function car:getVehicleTowedBy() return cars[i - 1] end
        car.state = R.State.of(car)
    end
    return cars
end

local function look(cars)
    for i, car in ipairs(cars) do
        if car.state then
            snaps[car] = R.State.snapshot(car.state, 5000, true, R.State.brakes(car.state, 5000, i > 1 and (cars[i - 1].state or false) or nil))
        end
    end
end

local sheet
local function draw()
    ms = ms + 1000
    said, drawnArt, outside = {}, {}, 0
    sheet:prerender()
    sheet:render()
end

local function show(cars)
    look(cars)
    sheet = R.Sheet.show(player, cars[1])
    draw()
end

local semi = rig("SemiTruck", "SemiTrailerBox")
local truck, trailer = semi[1].state, semi[2].state
truck.miles, truck.front, truck.rear, truck.parked, truck.leakRear, truck.lining = 412306, 118, 118, false, 6.2, 0.72
truck.water, truck.done = 0.52, { brakeAdjust = { miles = 412306 - 16870, at = 0 } }
trailer.rear, trailer.lining = 112, 0.29
truck.turboWorn, truck.fuelWater = 0.6, 0.7
trailer.water, trailer.done = 0.9, { brakeAdjust = { miles = trailer.miles - 9200, at = 4000 } }
show(semi)

local order = {}
for i, entry in ipairs(sheet.work) do order[i] = entry.index .. entry.id end
G.same(table.concat(order, " "),
    "1airLines 2airDrain 1brakeAdjust 1airDrain 1linings 1fuelWater 2brakeAdjust 1turbo 1alternator 1starter 1waterPump 2linings 1engineOil 1fuelFilter 1engineAir 1coolantTest 1coolant 1belts 1chassis 1dryer 1compressor 2hubOil 2bearings 2legs 1cage 2cage", "the split hose first, then by how late, wound back brakes last")
G.check(said["Semi truck + Semi trailer"], "both vehicles are named")
G.check(said["412,306 miles   Air at 118 psi   Loses 6 psi a minute"], "the headline gives the mileage and the air")
G.check(said["Semi truck: 16,870 of 15,000 miles"], "a job by distance says how far")
G.check(said["Semi trailer: Water at 100% of the limit"], "the tanks say how wet they are")
G.check(said["Semi truck: Getting thin"], "with Mechanics 3 linings say roughly how worn they are")
level = 5
sheet.readAt = nil
draw()
G.check(said["Semi truck: 72% worn"], "with Mechanics 5 to the percent")
level = 2
sheet.readAt = nil
draw()
G.check(said["Semi truck: Hard to judge below Mechanics 3"] and said["Not sure"], "below that nobody can tell")
level = 3
draw()
G.check(said["You need: Base.Wrench, Base.RubberHose, Base.NutsBolts"], "the button says what is missing")
G.check(drawnArt.semi and drawnArt.semitrailer and drawnArt.semi_tanks and drawnArt.how_hose, "truck, trailer, tanks and the picture of the work are drawn")
G.same(snaps[semi[2]].lowAir, false, "a trailer with a full tank isn't low on air")
G.same(outside, 0, "nothing is drawn outside the screen")

local function middle(box) return box.x + box.w / 2, box.y + box.h / 2 end
sheet:onMouseDown(middle(sheet.button))
G.same(started, nil, "without the parts the button does nothing")
sheet:onMouseDown(middle(sheet.rows[3]))
carries["Base.Wrench"] = 1
draw()
G.same(sheet:chosenEntry().id, "brakeAdjust", "a click on a job shows it")
G.check(said["Do the work"] and said["1 h 12 min"] and said["About 5 minutes of your own time."], "it can be done now, and says how long it takes")
truck.water = 1
look(semi)
draw()
G.same(sheet:chosenEntry().id .. sheet:chosenEntry().index, "brakeAdjust1", "the shown job stays when the order changes")
for _, box in ipairs(sheet.callouts) do
    if box.entry.index == 2 then sheet:onMouseDown(middle(box)) end
end
draw()
G.same(sheet:chosenEntry().id .. sheet:chosenEntry().index, "airDrain2", "a click on a label in the drawing shows that job")
sheet:onMouseWheel(1)
draw()
G.same(sheet.scroll, 1, "the wheel scrolls to the next jobs")
for _ = 1, 9 do sheet:onMouseWheel(1) end
draw()
G.same(sheet.scroll, math.ceil((#sheet.work - 8) / 2), "and no further than the end")
sheet:onMouseDown(middle(sheet.button))
G.check(started and started.vehicle == semi[2] and started.id == "airDrain" and not sheet.up, "the button starts the work and closes the sheet")

show(semi)
G.same(sheet:isKeyConsumed(Keyboard.KEY_W), false, "walking keys still walk")
G.same(sheet:isKeyConsumed(Keyboard.KEY_ESCAPE), true, "Esc is ours while the sheet is open")
sheet:onKeyRelease(Keyboard.KEY_ESCAPE)
G.same(sheet.up, false, "Esc closes the sheet")
show(semi)
player.x = 30
sheet:update()
G.same(sheet.up, false, "walking away closes the sheet")
player.x = 0
R.Menu.showSheet(player, semi[2])
G.same(R.Sheet.open.vehicle, semi[2], "the menu opens the sheet")
R.Sheet.open:onRightMouseUp()
G.same(R.Sheet.open, nil, "a right click closes it")

local every = {
    { "Truck" }, { "87fordB700", "TrailerKI5cargoLarge" }, { "TRV_TourCoach", "TrailerKI5utilityLarge" }, { "78amgeneralM35A2", "TrailerM1082" },
    { "CarNormal", "Trailer54FlyingCloud" }, { "SemiTruck" }, { "SemiTrailerBox" }, { "Trailer87Scamp" }, { "CarNormal" }, { "PickUpTruck", "TrailerHome" }, { "Van" }, { "86bounder", "TrailerKI5cargoLarge" },
}
level = 1
local bad = {}
for _, size in ipairs({ { 2560, 1440 }, { 1920, 1080 }, { 1366, 768 }, { 3440, 1440 }, { 1280, 1024 } }) do
    screen.w, screen.h = size[1], size[2]
    for _, names in ipairs(every) do
        local cars = rig(unpack(names))
        for _, car in ipairs(cars) do
            if car.state then car.state.hotHub = R.KINDS[car.state.kind].trailer end
            if car.state and car.state.front then car.state.caged, car.state.leakRear = names[1] == "Truck" or nil, 4 end
        end
        show(cars)
        for i = 1, #sheet.work do
            sheet.chosen = sheet.work[i].key
            draw()
            if outside > 0 or #sheet.detail.steps ~= (sheet.detail.unread and 0 or 4) or not sheet:spot(sheet.work[i]) then
                bad[#bad + 1] = names[1] .. " " .. sheet.work[i].key .. " " .. size[1]
            end
        end
        sheet:close()
    end
end
G.same(table.concat(bad, ", "), "", "every job of every vehicle has its steps, its place in the drawing and fits five screen sizes")
G.same(table.concat(unknownTexts, " "), "", "no text is missing")
G.same(table.concat(unknownArt, " "), "", "no picture is missing")

screen.w, screen.h, level = 2560, 1440, 5
local coach = rig("TRV_TourCoach")
coach[1].state.done.roof.at = 5000 - 24 * 500
show(coach)
sheet.chosen = "1roof"
carries["RVFRoadworthy.CaulkingGun"], carries["RVFRoadworthy.RoofSealant"] = 1, 2
draw()
G.check(said["Do the work"] and drawnArt.coach_roof, "the roof can be sealed in dry weather and lights up in the drawing")
raining = true
draw()
G.check(said["Wait until the rain stops"], "not in the rain")
sheet:close()

raining = false
local motorhome = rig("86bounder")
motorhome[1].state.done.chassis.at = 5000 - 24 * 500
show(motorhome)
sheet.chosen = "1chassis"
draw()
G.check(drawnArt.motorhome and drawnArt.motorhome_chassis and not drawnArt.motorhome_rear, "a motorhome lights up its chassis and has no air lines")
sheet:close()

local box = rig("SemiTrailerBox")[1]
local function started(action)
    action.action = { setTime = function(_, time) action.told = time end }
    action:start()
    return action.told or action.maxTime
end
local function coupling(legs, plate, fromTrailer)
    box.state.done.legs.at = 5000 - 24 * legs
    snaps = {}
    local action = ISAttachTrailerToVehicle:new(player, fromTrailer and box or semi[1], fromTrailer and semi[1] or box)
    look({ semi[1], box })
    snaps[semi[1]].used.hitchPlate = plate / 90
    return started(action)
end
G.same(coupling(10, 10), 100, "coupling takes its usual time with greased landing legs")
G.same(coupling(400, 10), 400, "and four times as long with dry ones, even when nobody looked at the trailer before")
G.same(coupling(10, 400), 200, "a dry fifth wheel sticks and takes twice as long")
G.same(coupling(400, 10, true), 400, "picked at the trailer it is the same")
local towing = semi[1].getVehicleTowing
semi[1].getVehicleTowing = function() return box end
coupling(400, 10)
G.same(started(ISDetachTrailerFromVehicle:new(player, semi[1])), 400, "uncoupling too")
semi[1].getVehicleTowing = towing

snaps = {}
sheet = R.Sheet.show(player, semi[1])
G.check(sheet.moveWithMouse, "the window gives the mouse back in the 3D view")
draw()
G.same(#sheet.work, 0, "it opens empty while the server has not answered yet")
level, read = 5, {}
show(semi)
sheet.chosen = "1linings"
sheet.readAt = nil
draw()
G.check(sheet.detail.unread and #sheet.detail.steps == 0 and not sheet:chosenEntry().job.enabled, "without the manual a big job keeps its steps to itself")
G.check(said["Read the Air Brakes manual first, or reach Mechanics 8"], "and the button says what to read")
read[R.MANUALS.airBrakes] = true
sheet.readAt = nil
draw()
G.same(#sheet.detail.steps, 4, "once read, the steps are there")
G.check(said["you have read it"], "and the list says so")

said = {}
sheet:onMouseDown(middle(sheet.binder))
local binder = R.Sheet.open
sheet = binder
G.check(binder ~= nil and binder.tabs == nil and binder.manual == "airBrakes", "the button opens the binder")
draw()
G.check(drawnArt.page_linings, "at the page of the job that was chosen")
G.check(said["Semi truck"], "and the log of that vehicle")
semi[1].state.log = nil
draw()
G.check(said["Nothing written down yet"], "which may be empty")

local log, brakesToRoof = {}, {}
for _, id in ipairs(R.SERVICE_ORDER) do if not R.SERVICES[id].engine then table.insert(brakesToRoof, id) end end
for i, id in ipairs(brakesToRoof) do
    log[i] = { day = R.Log.today() - 20 + i, miles = 100000 + i, id = id, by = i < 5 and "R.T." or "Trevor, Dee, Ann", parts = { { "Base.NutsBolts", 1 }, { "Base.RubberHose", 1 } } }
end
semi[1].state.log = log
said = {}
draw()
G.check(said["Resealed the roof"] and said["1 hose"] and said["7/03/93"] and not said["New air hose"], "the newest lines show first")
G.check(said["Trevor, Dee, Ann"], "with who did it")
for _ = 1, 9 do binder:onMouseWheel(-1) end
draw()
G.check(said["New air hose"], "older ones by scrolling")

local seen = {}
for _, tab in ipairs({ 1, 2, 3, 4 }) do
    for _, name in pairs(R.MANUALS) do read[name] = true end
    binder:onMouseDown(middle(binder.tabs[tab]))
    for _ = 1, 40 do
        draw()
        seen[binder.manual .. binder.page] = true
        if binder.forward then binder:onMouseDown(middle(binder.forward)) end
    end
end
local count = 0
for _ in pairs(seen) do count = count + 1 end
G.same(count, 48, "every page of the four manuals can be turned to")
read = {}
draw()
G.check(said["Diesel Engines manual"] and binder.forward == nil, "an unread manual stays shut and says where to look")
binder:onMouseDown(middle(binder.other))
draw()
G.same(binder.index, 2, "the arrow changes to the trailer's log")

local lost, places = {}, { ["1brakeAdjust"] = "airBrakes2", ["1bearings"] = "trailers3", ["1linings"] = "trailers7", ["1roof"] = "house1" }
for _, name in pairs(R.MANUALS) do read[name] = true end
show(rig("Trailer54FlyingCloud"))
places["1brakeAdjust"] = "trailers6"
for key, at in pairs(places) do
    local entry
    for _, work in ipairs(sheet.work) do if work.key == key then entry = work end end
    local book = R.Binder.show(player, sheet.vehicle, entry)
    if book.manual .. book.page ~= at then lost[#lost + 1] = key .. " at " .. book.manual .. book.page end
end
G.same(table.concat(lost, ", "), "", "a camper's jobs open at the pages for electric brakes")

for _, at in ipairs({ { "drainFuel", "car", "petrol10" }, { "drainFuel", "semi", "diesel11" }, { "glowPlugs", "dieselpickup", "diesel12" }, { "clearWax", "bus", "diesel13" }, { "plugIn", "semi", "diesel14" }, { "fluidHolder", "bus", "diesel15" }, { "exhaustFluid", "coach", "diesel16" } }) do
    local book = R.Binder.show(player, sheet.vehicle, { index = 1, key = "1roof", id = at[1], snap = { kind = at[2] } })
    if book.manual .. book.page ~= at[3] then lost[#lost + 1] = at[1] .. " at " .. book.manual .. book.page end
end
G.same(table.concat(lost, ", "), "", "wrong fuel and winter work open at their own pages")

for _, size in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 3440, 1440 }, { 1280, 1024 } }) do
    screen.w, screen.h = size[1], size[2]
    sheet = R.Sheet.open
    draw()
    if outside > 0 then lost[#lost + 1] = size[1] end
end
G.same(table.concat(lost, ", "), "", "the binder fits every screen size")
R.Sheet.open:onKeyRelease(Keyboard.KEY_ESCAPE)
G.check(R.Sheet.open and R.Sheet.open.detail == nil and R.Sheet.open.binder == nil, "Esc goes back to the service sheet")
R.Sheet.open:close()

snaps[semi[1]].used = { airDrain = 0.9, brakeAdjust = 0.5 }
snaps[semi[1]].since = { brakeAdjust = { miles = 7500, days = 3 } }
snaps[semi[1]].miles = 100000
local due, good = R.Rig.due(semi[1], snaps[semi[1]])
G.same(table.concat(due, ", "), "air tanks: due soon, brakes: 107,500 mi", "what is next, the most urgent first")
G.check(good, "nothing waiting: it gets the roadworthy stamp")
snaps[semi[1]].used.brakeAdjust = 1.1
due, good = R.Rig.due(semi[1], snaps[semi[1]])
G.check(due[1] == "brakes: now" and not good, "and none when a job is due")
local fresh = rig("CarNormal")
fresh[1].state.miles, fresh[1].state.splitCoolant = 84000, nil
for _, done in pairs(fresh[1].state.done) do done.miles, done.at, done.lasts = 83900, 4990, nil end
fresh[1].state.done.coolant.lasts = 1.25
show(fresh)
local nextUp = table.concat(R.Rig.due(fresh[1], snaps[fresh[1]]), ", ")
G.check(nextUp:find("engine oil: 88,900 mi", 1, true) and nextUp:find("coolant: 121,400 mi", 1, true) and nextUp:find("air filter: 113,900 mi", 1, true),
    "right after a service the next one is a whole interval away: " .. nextUp)
snaps[fresh[1]].used.alternator = 0.5
local plain = table.concat(R.Rig.due(fresh[1], snaps[fresh[1]], { getPerkLevel = function() return 9 end }), ", ")
local master = table.concat(R.Rig.due(fresh[1], snaps[fresh[1]], { getPerkLevel = function() return 10 end }), ", ")
G.check(not plain:find("alternator", 1, true) and master:find("alternator: 141,500 mi", 1, true), "Maintenance 10 sees the next part to fail coming")
local worn = { used = {}, since = {}, miles = 84000, kind = "car" }
for id, service in pairs(R.SERVICES) do
    if not service.offered or service.pressing then worn.used[id] = 1.2 end
end
local everything, nameless = R.Rig.due(fresh[1], worn), {}
for _, words in ipairs(everything) do
    if words:find("IGUI_", 1, true) or words:find("Due_", 1, true) then nameless[#nameless + 1] = words end
end
G.same(table.concat(nameless, ", "), "", "every job that can be due has its words")
local all = "|" .. table.concat(everything, "|")
G.check(all:find("|alternator: now", 1, true) and not all:find("ebuild", 1, true) and not all:find("older", 1, true), "a worn part is listed once, not again for mending it")
sheet:close()

RVFVehicles = { engines = { d8_73 = { fuel = "diesel" } }, factoryEngine = function() return "i4_23" end, refresh = function() end }
local ranger = rig("RVF_Ranger91_Long2WD")
local swap = ranger[1].state
swap.mountCracked, swap.engine = true, { id = "d8_73", diesel = true, miles = 0, hours = 0, from = { miles = swap.miles, hours = 0 } }
swap.kind = "dieselpickup"
swap.swap = { to = "d8_73", recipe = "d8", done = {} }
show(ranger)
G.check(said["Weld the cracked engine mounts"] and said["Diesel pickup"], "a truck with a diesel swapped in has a sheet of its own")
for _, step in ipairs(R.Swap.STEPS) do
    swap.swap.done, swap.swap.engine = {}, {}
    for _, before in ipairs(R.Swap.STEPS) do swap.swap.done[before.id] = before.id ~= step.id or nil end
    look(ranger)
    ms = ms + 1000
    sheet:prerender()
    for i, entry in ipairs(sheet.work) do
        if entry.id == R.Swap.id("d8", step.id) then
            sheet.chosen = entry.key
            draw()
            G.same(#R.Rig.steps(entry, player), 4, "the sheet explains how to: " .. entry.name)
        end
    end
end
sheet:close()
for _, name in ipairs({ "showRadialMenuOutside", "FillMenuOutsideVehicle" }) do ISVehicleMenu[name] = function() end end
ISInventoryTransferAction, ISGrabItemAction, ISWorldObjectContextMenu = { isValid = function() end }, { isValid = function() end }, {}
function isClient() return false end
dofile(MOD .. "lua/shared/RVFRoadworthy/HoistJob.lua")
for _, name in ipairs({ "Hoist", "SwapSheet" }) do dofile(MOD .. "lua/client/RVFRoadworthy_" .. name .. ".lua") end
local function engine(name, hp, lbft, kg, fuel) return { name = name, hp = hp, lbft = lbft, kg = kg, fuel = fuel } end
RVFVehicles.engines = {
    i4_23 = engine("2.3 four", 100, 133, 181, "gasoline"), v6_29 = engine("2.9 V6", 140, 170, 166, "gasoline"), v6_30 = engine("3.0 V6", 145, 165, 160, "gasoline"),
    v6_40 = engine("4.0 V6", 160, 225, 170, "gasoline"), v8_50 = engine("5.0 V8", 215, 288, 209, "gasoline"),
    d4_39 = engine("3.9 diesel four", 105, 267, 365, "diesel"), d8_73 = engine("7.3 diesel V8", 185, 338, 465, "diesel"),
}
local around = { hoists = {}, engines = {}, pallets = {}, beds = {} }
function R.Hoist.look() return around end
local truck = rig("RVF_Ranger91_Long2WD")
local held = truck[1].state
truck[1].getZ = function() return 0 end
function R.Client.send(_, command, _, args)
    if command == "planSwap" then R.Swap.plan(held, truck[1], args.engine) else R.Swap.cancel(held) end
    look(truck)
end
show(truck)
sheet:onMouseDown(middle(sheet.swap))
sheet = R.Sheet.open
draw()
G.check(#sheet.cards == 7 and said["In it now"] and said["Fit a 7.3 diesel V8"] and said["1,025"], "the button on the sheet opens the swap screen")
local lacks = {}
for _, need in ipairs(sheet.needed) do lacks[need.name] = not need.have end
G.check(lacks["Engine hoist close by"] and lacks["7.3 diesel V8 engine"] and lacks["Welding 7"] and lacks["Base.BlowTorch, 44 uses"] and lacks["Base.RubberHose x3"],
    "all that the whole swap takes is on one list, parts added up")
for i, card in ipairs(sheet.cards) do
    sheet:onMouseDown(middle(sheet.cards[i]))
    draw()
    G.check(sheet.engine == card.id and outside == 0, "every engine can be looked at: " .. card.id)
end
sheet:onMouseDown(middle(sheet.button))
draw()
G.check(held.swap.to == "d8_73" and sheet.planned and said["Go to the next job"], "the button plans the swap")
sheet:onMouseDown(middle(sheet.drop))
draw()
G.check(not held.swap and said["Plan this swap"], "and the plan can be dropped")
R.Client.send(player, "planSwap", truck[1], { engine = "d8_73" })
draw()
sheet:onMouseDown(middle(sheet.bars[1]))
sheet = R.Sheet.open
draw()
G.same(sheet.chosen, truck[1]:getId() .. "swap_d8_out", "a job that can start leads to its page on the service sheet")
held.engine, held.built = { id = "none", diesel = false, miles = 0, hours = 0, from = { miles = 0, hours = 0 } }, "i4_23"
for _, step in ipairs({ "out", "mounts" }) do held.swap.done[step] = true end
local lifted = 0
local function loose(id, on)
    local square = { getZ = function() return 0 end }
    local item = { getID = function() return #around.engines + 1 end, getActualWeight = function() return 90 end }
    around.engines[#around.engines + 1] = { item = item, on = on, engine = { id = id, miles = 88200, hours = 0, condition = 71, on = on, hoist = 9 },
        object = { getWorldPosX = function() return 0 end, getWorldPosY = function() return 0 end, getSquare = function() return square end } }
end
around.hoists[1] = { item = { getID = function() return 9 end } }
loose("d8_73", "hoist")
loose("i4_23", "pallet")
R.Lifts.start = function(_, work) lifted = work end
for _, size in ipairs({ { 2560, 1440 }, { 1920, 1080 }, { 1280, 720 }, { 3440, 1440 } }) do
    screen.w, screen.h = size[1], size[2]
    look(truck)
    R.SwapSheet.show(player, truck[1])
    sheet = R.Sheet.open
    draw()
    G.check(outside == 0 and not sheet.drop and #sheet.offers == 4, "with work begun it fits " .. size[1] .. " x " .. size[2])
end
sheet:onMouseDown(middle(sheet.offers[1]))
G.same(lifted, "down", "engines close by can be moved from here")
R.SwapSheet.show(player, truck[1])
sheet = R.Sheet.open
draw()
sheet:pick("v8_50")
draw()
G.check(sheet.locked and said["First finish the 7.3 diesel V8 engine"], "a swap that was begun has to be finished")
sheet:onKeyRelease(Keyboard.KEY_ESCAPE)
G.check(R.Sheet.open and not R.Sheet.open.cards, "Esc goes back to the service sheet")
R.Sheet.open:close()
G.same(table.concat(unknownTexts, " ") .. table.concat(unknownArt, " "), "", "no text or picture is missing from the binder")

carries, level = {}, 5
local donor = rig("CarNormal")
local gives = donor[1].state
gives.altWorn, gives.starterWorn, gives.radiatorLeak = 0.5, 0.9, nil
show(donor)
G.check(said["Take parts off"], "a car offers its parts through a button of their own")
for _, entry in ipairs(sheet.work) do G.check(not R.SERVICES[entry.id].strip, "and keeps them out of the service list: " .. entry.id) end
sheet:onMouseDown(middle(sheet.stripper))
draw()
G.same(#sheet.work, 5, "the button lists the five parts")
G.check(said["57,500 of 115,000 miles"] and said["Back to service"], "Mechanics 5 reads the miles of a part")
level = 2
sheet.readAt = nil
draw()
G.check(said["Hard to judge below Mechanics 3"], "nobody else can tell")
carries["RVFRoadworthy.Multimeter"] = 1
sheet.readAt = nil
draw()
G.check(said["Charges at 14.2 volts"] and said["Battery holds 9.8 volts while it cranks"], "a meter can")
sheet:onMouseDown(middle(sheet.stripper))
gives.gone = { starter = true }
gives.starterWorn = 1
look(donor)
sheet.readAt, sheet.chosen = nil, "1alternator"
bag["RVFRoadworthy.Alternator"] = { { getModData = function() return { RVFWorn = 0.5 } end } }
carries["RVFRoadworthy.Alternator"] = 1
draw()
G.check(said["Missing"] and said["Somebody took it off"], "a part that was taken shows as missing")
G.check(said["Charges at 14.2 volts"], "a used part in the bag says how good it is")
G.same(table.concat(unknownTexts, " ") .. table.concat(unknownArt, " "), "", "all of it has its texts and pictures")

sheet:close()
local slow = rig("CarNormal")
level, carries = 4, { ["RVFRoadworthy.CarOil"] = 1, ["RVFRoadworthy.CarOilFilter"] = 1, ["Base.Wrench"] = 1 }
show(slow)
sheet.chosen, sheet.readAt = "1engineOil", nil
draw()
local full = sheet:chosenEntry().job.minutes
G.check(#sheet.detail.tools == 0 and not sheet:chosenEntry().job.enabled, "an oil change takes its full time without shop tools, and a bucket")
near = { items = { ["RVFRoadworthy.FloorJack"] = true, ["RVFRoadworthy.OilDrain"] = true }, power = true, shop = true }
carries["RVFRoadworthy.CarOil"] = 9
sheet.readAt = nil
draw()
G.check(full == 72 and sheet:chosenEntry().job.minutes == 43 and said["43 minutes"] and said["-7 min"] and said["-11 min"], "a floor jack, a drain and a repair shop each take their share off")
G.check(sheet:chosenEntry().job.enabled and said["oil drain"], "and the drain stands in for the bucket")
G.same(table.concat(unknownTexts, " "), "", "with all their texts")
G.finish()
