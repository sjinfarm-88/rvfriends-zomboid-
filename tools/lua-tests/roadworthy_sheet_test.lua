local G = dofile("tools/lua-tests/game.lua")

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
        drawnArt[name:match("([%w_]+)%.png$")] = true
        local file = io.open((MOD:gsub("media/$", "")) .. name)
        if file then file:close() else unknownArt[#unknownArt + 1] = name end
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
UIFont = { Small = 1, Medium = 2, Large = 3 }
local TALL = { 19, 23, 29 }
function getTextManager()
    return { MeasureStringX = function(_, font, text) return #text * TALL[font] * 0.45 end, getFontHeight = function(_, font) return TALL[font] end }
end
local screen = { w = 2560, h = 1440 }
function getCore() return { getScreenWidth = function() return screen.w end, getScreenHeight = function() return screen.h end } end
Keyboard = { KEY_ESCAPE = 1, KEY_W = 17 }
JoypadState = { players = {} }
local function perk(name) return { getName = function() return name end } end
Perks = { Mechanics = perk("Mechanics"), Electricity = perk("Electrical"), Maintenance = perk("Maintenance") }
ISAttachTrailerToVehicle = { new = function() return { maxTime = 100 } end }
ISDetachTrailerFromVehicle = { new = function() return { maxTime = 100 } end }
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

local carries, level, sits = {}, 3, nil
local player = { x = 0 }
function player:getPlayerNum() return 0 end
function player:getVehicle() return sits end
function player:isDead() return false end
function player:getX() return self.x end
function player:getY() return 0 end
function player:getPerkLevel() return level end
local read = {}
function player:isRecipeActuallyKnown(name) return read[name] == true end
function player:getInventory()
    return {
        getItemCountRecurse = function(_, type) return carries[type] or 0 end,
        getUsesTypeRecurse = function(_, type) return carries[type] or 0 end,
    }
end

for _, name in ipairs({ "Kinds", "Air", "Schedule", "Log", "State", "Jobs" }) do dofile(MOD .. "lua/shared/RVFRoadworthy/" .. name .. ".lua") end
local R = RVFRoadworthy
local snaps, started = {}, nil
R.Client = { of = function(vehicle) return snaps[vehicle] end, ask = function() end }
for _, name in ipairs({ "Menu", "Rig", "Sheet" }) do dofile(MOD .. "lua/client/RVFRoadworthy_" .. name .. ".lua") end
R.Menu.start = function(_, vehicle, id) started = { vehicle = vehicle, id = id } end

local function rig(...)
    local cars = {}
    for i, name in ipairs({ ... }) do
        local car = { data = {} }
        cars[i] = car
        function car:getId() return i end
        function car:getScript() return { getName = function() return name end, getCarModelName = function() end } end
        function car:getPartById(part) return part == "airBrake" and name == "Truck" or nil end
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
truck.done = { airDrain = { miles = 412306, at = 4975 }, brakeAdjust = { miles = 412306 - 16870, at = 0 } }
trailer.rear, trailer.lining = 112, 0.29
trailer.done = { airDrain = { miles = trailer.miles, at = 4924 }, brakeAdjust = { miles = trailer.miles - 9200, at = 4000 } }
show(semi)

local order = {}
for i, entry in ipairs(sheet.work) do order[i] = entry.index .. entry.id end
G.same(table.concat(order, " "),
    "1airLines 2airDrain 1brakeAdjust 1airDrain 1linings 2brakeAdjust 2linings 1chassis 1dryer 2hubOil 2bearings 2legs 1cage 2cage", "the split hose first, then by how late, wound back brakes last")
G.check(said["Semi truck + Semi trailer"], "both vehicles are named")
G.check(said["412,306 miles   Air at 118 psi   Loses 6 psi a minute"], "the headline gives the mileage and the air")
G.check(said["Semi truck: 16,870 of 15,000 miles"], "a job by distance says how far")
G.check(said["Semi trailer: Last done 3 days ago, a daily job"], "a daily job says how long ago")
G.check(said["Semi truck: 72% worn"], "linings say how worn they are")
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
truck.done.airDrain.at = 4000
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
    { "CarNormal", "Trailer54FlyingCloud" }, { "SemiTruck" }, { "SemiTrailerBox" }, { "Trailer87Scamp" },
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

local box = rig("SemiTrailerBox")[1]
local function coupling(daysAgo)
    box.state.done.legs.at = 5000 - 24 * daysAgo
    look({ box })
    return ISAttachTrailerToVehicle.new(ISAttachTrailerToVehicle, player, semi[1], box).maxTime
end
G.same(coupling(10), 100, "coupling takes its usual time with greased landing legs")
G.same(coupling(400), 400, "and four times as long with dry ones")
G.same(ISDetachTrailerFromVehicle.new(ISDetachTrailerFromVehicle, player, box).maxTime, 400, "uncoupling too")

snaps = {}
sheet = R.Sheet.show(player, semi[1])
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

G.finish()
