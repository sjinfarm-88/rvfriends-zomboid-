local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Interface/RVFUI/42/media/lua/client/"

local loaded = {}
function require(name)
    if name == "PRPGE_PlayerCard" then return G.pdaHud end
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFUI/") then dofile(ROOT .. name .. ".lua") end
end

local Base = { Type = "Base" }
Base.__index = Base
function Base:derive(name)
    local cls = setmetatable({}, self)
    cls.__index = cls
    cls.Type = name
    return cls
end
function Base.new(cls, x, y, w, h)
    local o = setmetatable({}, cls)
    o.x, o.y, o.width, o.height, o.visible = x or 0, y or 0, w or 0, h or 0, true
    return o
end
function Base:initialise() end
function Base:instantiate()
    self.javaObject = {
        setConsumeMouseEvents = function(_, on) self.consumes = on end,
        DrawPolygon = function(_, _, ...) G.quads[#G.quads + 1] = { ... } end,
    }
end
for _, f in ipairs({ "X", "Y", "Width", "Height" }) do
    local key = f:lower()
    Base["set" .. f] = function(self, v) self[key] = v end
    Base["get" .. f] = function(self) return self[key] end
end
function Base:setVisible(v) self.visible = v end
function Base:getIsVisible() return self.visible end
function Base:getAbsoluteX() return self.x end
function Base:getAbsoluteY() return self.y end
function Base:isMouseOver() return false end
function Base:addToUIManager() self.inManager = true end
function Base:removeFromUIManager() self.inManager = false end
function Base:setWantKeyEvents(v) self.wantKeyEvents = v end
function Base:bringToTop() end
for _, f in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaledAspect", "drawTextureScaled", "drawTexture", "drawTextCentre" }) do
    Base[f] = function() end
end
function Base:drawText(t) G.drawn = (G.drawn or "") .. "|" .. t end
function Base:drawTextRight(t) G.drawn = (G.drawn or "") .. "|" .. t end
ISUIElement = Base
ISPanel = Base:derive("ISPanel")
ISToolTip = Base:derive("ISToolTip")
ISTextEntryBox = Base:derive("ISTextEntryBox")
G.quads = {}

UIFont = { Small = "S", Medium = "M", Large = "L" }
Keyboard = { KEY_TAB = 15 }
function getTexture(p) return { path = p } end
function getTextManager() return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
function getCore() return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end } end
G.now = 100000
function getTimestampMs() return G.now end
function getMouseX() return 500 end
function getMouseY() return 400 end
G.hours = 10
function getGameTime() return { getWorldAgeHours = function() return G.hours end, getMinutesPerDay = function() return 60 end } end
function getWorld() return { getWorld = function() return G.world or "Save A" end } end
local sounds = {}
function getSoundManager() return { playUISound = function(_, name) sounds[#sounds + 1] = name end } end
local files = {}
function getModStorage()
    return {
        reader = function(_, file)
            local lines, at = files[file], 0
            if not lines then return nil end
            return { readLine = function() at = at + 1; return lines[at] end, close = function() end }
        end,
        writer = function(_, file)
            local lines = {}
            files[file] = lines
            return { writeln = function(_, line) lines[#lines + 1] = line end, close = function() end }
        end,
    }
end

local function javaList(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function near(a, b, slack) return math.abs(a - b) <= (slack or 0.01) end

local player = { x = 0, y = 0, z = 0, yaw = 0, hear = 3.5 }
function player:getX() return self.x end
function player:getY() return self.y end
function player:getZ() return self.z end
function player:getPlayerNum() return 0 end
function player:isDead() return false end
function player:getVehicle() return self.vehicle end
function player:getDirectionAngleRadians() return self.yaw end
function player:getDetectionRange() return self.hear end
G.players = { player }

local symbols = {}
local symbolsApi = {
    getSymbolCount = function() return #symbols end,
    getSymbolByIndex = function(_, i) return symbols[i + 1] end,
    isAuthorHidden = function() return false end,
}
local function note(x, y, text, id)
    local s = { x = x, y = y, textValue = text, id = id }
    function s:isUserDefined() return true end
    function s:isText() return self.textValue ~= nil end
    function s:isTexture() return self.id ~= nil end
    function s:getUntranslatedText() return self.textValue end
    function s:getTranslatedText() return self.textValue end
    function s:getSymbolID() return self.id end
    function s:getAuthor() return nil end
    function s:isAuthorLocalPlayer() return true end
    function s:isShared() return false end
    function s:getWorldX() return self.x end
    function s:getWorldY() return self.y end
    function s:getRed() return 1 end
    function s:getGreen() return 1 end
    function s:getBlue() return 1 end
    return s
end
MapItem = { getSingleton = function() return {} end }
MapSymbolDefinitions = { getInstance = function() return { getSymbolById = function() return { getTexturePath = function() return "icon.png" end } end } end }

local gameStreets = {}
local editorFile
local function editorStreet(s)
    return {
        getNumPoints = function() return #s.points / 2 end,
        getPointX = function(_, i) return s.points[i * 2 + 1] end,
        getPointY = function(_, i) return s.points[i * 2 + 2] end,
        getTranslatedText = function() return s.name end,
        getWidth = function() return s.width end,
    }
end
local streetCalls = {}
UIWorldMap = { new = function() return { getAPIv3 = function() return {
    setMapItem = function() end,
    getSymbolsAPIv2 = function() return symbolsApi end,
    getStreetsAPI = function() return {
        addStreetData = function(_, file) streetCalls[#streetCalls + 1] = "add " .. file end,
        clearStreetData = function() streetCalls[#streetCalls + 1] = "clear" end,
        getEditorAPI = function() return {
            setStreetData = function(_, file) editorFile = file; streetCalls[#streetCalls + 1] = "edit " .. file end,
            getStreetCount = function() return editorFile == "" and 0 or #gameStreets end,
            getStreetByIndex = function(_, i) return editorStreet(gameStreets[i + 1]) end,
        } end,
    } end,
} end } end }
function getLotDirectories() return javaList({ "Muldraugh, KY" }) end
function fileExists(file) return file == "media/maps/Muldraugh, KY/streets.xml" end

local function fakeMenu()
    local m = { options = {}, visible = true }
    function m:addOption(name, _, fn) local o = { name = name, fn = fn }; table.insert(self.options, o); return o end
    function m:getNew() return fakeMenu() end
    function m:addSubMenu(o, sub) o.sub = sub end
    function m:getIsVisible() return self.visible end
    return m
end
local function optionLike(menu, text)
    for _, o in ipairs(menu.options) do if o.name:find(text, 1, true) then return o end end
    return nil
end
local playerMenu = fakeMenu()
playerMenu.visible = false
function getPlayerContextMenu() return playerMenu end
ISContextMenu = { get = function(_, x, y)
    playerMenu = fakeMenu()
    playerMenu.requestX, playerMenu.requestY = x, y
    return playerMenu
end }

local mapCalls = {}
local symbolsTookClick = false
ISWorldMap = {
    IsAllowed = function() return true end,
    prerender = function(self) mapCalls[#mapCalls + 1] = "game prerender" end,
    onRightMouseUp = function(self, x, y) mapCalls[#mapCalls + 1] = "game right click"; return symbolsTookClick end,
}

dofile(ROOT .. "RVFUI/Core.lua")
loaded["RVFUI/Core"] = true
local UI = RVFUI
require "RVFUI/Roads"
local Roads = UI.Roads

local function street(name, width, ...) return { name = name, width = width, points = { ... } } end
local town = {
    street("Oak St", 6, 0, 0, 300, 0),
    street("Elm St", 6, 0, 100, 300, 100),
    street("Pine St", 6, 0, 200, 300, 200),
    street("1st Av", 6, 0, 0, 0, 100, -20, 150, 0, 200),
    street("2nd Av", 6, 150, 0, 150, 200),
    street("3rd Av", 6, 300, 0, 300, 200),
    street("Dock Lane", 4, 305, 100, 400, 100),
    street("Island Road", 6, 2000, 2000, 2100, 2000),
}

G.same(Roads.state, "empty", "no road net before the streets are read")
G.same(Roads.find(0, 0, 300, 200), nil, "and no route without one")
Roads.build(town)
local g = Roads.graph
G.same(Roads.state, "ready", "the road net is built from the street lines")
local degree = {}
for n = 1, #g.nx do degree[#g.links[n]] = (degree[#g.links[n]] or 0) + 1 end
G.same((degree[4] or 0) .. "," .. (degree[3] or 0), "2,3", "streets that cross are joined: two four-way and three three-way corners")
G.same(g.component[1] == g.main, true, "the town is one piece")
local islandAt = Roads.nearest(2050, 2000, 20)
G.same(islandAt ~= nil and islandAt.component ~= g.main, true, "a street far away is its own piece")

local path = Roads.find(0, 0, 300, 200)
local function length(p)
    local total = 0
    for i = 2, #p do total = total + math.sqrt((p[i].x - p[i - 1].x) ^ 2 + (p[i].y - p[i - 1].y) ^ 2) end
    return total
end
G.same(path ~= nil and near(length(path), 500), true, "corner to corner is 500 tiles along the streets")
G.same(path[1].x .. "," .. path[1].y .. " " .. path[#path].x .. "," .. path[#path].y, "0,0 300,200", "from where you stand to the goal")

local dock = Roads.find(10, 100, 400, 100)
G.same(dock ~= nil and near(length(dock), 390), true, "a street that stops 5 tiles short of another still joins it")
G.same(Roads.find(0, 0, 2050, 2000), nil, "no route to a piece the roads do not reach")
G.same(Roads.find(100, 30, 110, 40), nil, "a goal nearer than the road is left to the straight pointer")
local hop = Roads.find(20, 3, 120, -4)
G.same(hop ~= nil and #hop .. " " .. hop[2].leg.name, "4 Oak St", "a short hop along one street: walk on, follow it, walk off")
G.same(hop[1].leg.offRoad and hop[3].leg.offRoad, true, "the walks at both ends are marked as off the road")

Roads.begin(town)
local steps = 0
while not Roads.advance(7) do steps = steps + 1 end
G.same(steps > 5 and #Roads.graph.nx == #g.nx and #Roads.graph.ea == #g.ea, true, "building in small steps gives the same net")
local slow = Roads.newSearch(0, 0, 300, 200)
local runs = 0
while slow:run(1) == "more" do runs = runs + 1 end
G.same(runs > 3 and near(length(slow.path), 500), true, "and a search run a little per frame finds the same way")

G.same(tostring(Roads.isRail("Northern Railroad (Muldraugh - Valley Station)")) .. tostring(Roads.isRail("Old Muldraugh Station Branch Line")) ..
    tostring(Roads.isRail("Railway St")) .. tostring(Roads.isRail("Back Rail Lane")), "truetruefalsefalse", "railroads are told from streets named after them")
local country = {
    street("County Road", 6, 0, 0, 0, 300, 400, 300, 400, 0),
    street("Northern Railroad", 6, 0, 0, 400, 0),
}
Roads.build(country)
G.same(near(length(Roads.find(0, 5, 400, 5)), 410), true, "on foot the railroad is a fair shortcut")
local drive = Roads.find(0, 5, 400, 5, { driving = true })
G.same(drive ~= nil and near(length(drive), 990), true, "a car is kept off the railroad and takes the road round")
local onRail = false
for _, p in ipairs(drive) do if p.leg and p.leg.name == "Northern Railroad" then onRail = true end end
G.same(onRail, false, "with no railroad leg in it")
G.same(Roads.streetAt(200, 3, 10) .. " / " .. tostring(Roads.streetAt(200, 3, 18, true)) .. " / " .. Roads.streetAt(5, 150, 18, true),
    "Northern Railroad / nil / County Road", "the street under the minimap names a railroad on foot, never from a car")

local lanes = {
    street("Back Lane", 3, 0, 0, 200, 0),
    street("Main Road", 12, 0, 0, 0, 30, 200, 30, 200, 0),
}
Roads.build(lanes)
local function uses(p, name)
    for _, point in ipairs(p or {}) do if point.leg and point.leg.name == name then return true end end
    return false
end
G.same(uses(Roads.find(0, 1, 200, 1), "Back Lane"), true, "on foot the shortest way wins")
G.same(uses(Roads.find(0, 1, 200, 1, { driving = true }), "Main Road"), true, "driving prefers the wide road when it costs little")

Roads.build(town)
local plain = Roads.find(0, 100, 300, 100)
G.same(uses(plain, "Elm St") and near(length(plain), 300), true, "straight along Elm St with nothing in the way")
local wary = Roads.find(0, 100, 300, 100, { avoid = { { x = 75, y = 100 } } })
G.same(uses(wary, "Elm St") and length(wary) > 300, true, "a danger note on the street sends the route round the block")
local closest = math.huge
for _, p in ipairs(wary) do closest = math.min(closest, math.sqrt((p.x - 75) ^ 2 + (p.y - 100) ^ 2)) end
G.same(closest >= 60, true, "keeping it at least 60 tiles from the note")

gameStreets = town
local read = Roads.readGame()
G.same(#read .. " " .. read[1].name .. " " .. read[7].width .. " " .. #read[1].points, "8 Oak St 4 4", "the game's street lines are read with names, widths and points")
G.same(table.concat(streetCalls, "|"), "add media/maps/Muldraugh, KY/streets.xml|edit media/maps/Muldraugh, KY/streets.xml|edit |clear",
    "through the map's own street reader, which is handed back afterwards")

require "RVFUI/Route"
local Route = UI.Route
local Notes = UI.MapNotes

local corner = Roads.find(0, 100, 150, 200)
Route.measure(corner)
local turns = Route.steps(corner)
G.same(#turns .. " " .. Route.phrase(turns[1]) .. " / " .. Route.phrase(turns[2]), "2 Turn right onto 2nd Av / Arrive", "a corner reads as a turn onto the next street, then arrival")
G.same(near(turns[1].s, 150) and near(turns[1].angle, 90, 1), true, "placed at the corner, a right angle to the right")
local leftward = Roads.find(150, 200, 0, 100)
Route.measure(leftward)
G.same(Route.phrase(Route.steps(leftward)[1]), "Turn left onto Elm St", "and the same corner the other way is a left")
G.same(Route.classify(10) .. " " .. Route.classify(-30) .. " " .. Route.classify(90) .. " " .. Route.classify(-140) .. " " .. Route.classify(175),
    "straight slight_left right sharp_left uturn", "turns are named by how sharp they are")
local beside = Roads.find(0, 100, 150, 230)
Route.measure(beside)
local besideSteps = Route.steps(beside)
G.same(Route.phrase(besideSteps[#besideSteps]), "Arrive", "a goal well off the road gets its own step first")
G.same(Route.phrase(besideSteps[#besideSteps - 1]):find("Leave the road, goal on your", 1, true) ~= nil, true, "telling you which side to leave the road")
local corner2 = beside[#beside - 1]
G.same(corner2.x .. "," .. corner2.y .. " " .. tostring(corner2.leg.offRoad), "150,200 true", "the walk from the corner to the goal is marked as off the road, whichever street the corner was reached by")
local closeBy = Roads.find(0, 100, 155, 190)
Route.measure(closeBy)
local closeSteps = Route.steps(closeBy)
G.same(Route.phrase(closeSteps[#closeSteps]), "Arrive, on your left", "a goal just beside the road is called out by side")
local through = Roads.find(0, 100, 300, 100)
Route.measure(through)
G.same(#Route.steps(through), 1, "going straight over crossroads on the same street needs no instruction")

local x, y = Route.pointAt(corner, 75)
G.same(near(x, 75) and near(y, 100), true, "a point along the route is found by distance")
local at = Route.locate(corner, 150, 150, 1)
G.same(near(at.s, 200) and near(at.off, 0), true, "your place on the route is the nearest point of it")
G.same(near(Route.locate(corner, 150, 150).s, 200), true, "also when the last place is not known")
G.same(near(Route.locate(corner, 40, 110, 1).off, 10), true, "and it tells how far off the line you are")

Route.trail = {}
for i = 0, 40 do Route.noteTrail(i, 0, false) end
G.same(#Route.trail, 9, "the trail keeps a point every 5 tiles on foot")
Route.noteTrail(1000, 0, false)
G.same(#Route.trail, 1, "and starts again after a jump, like a teleport or a new place")
Route.trail = {}
for i = 0, 300 do Route.noteTrail(i, 0, true) end
G.same(#Route.trail, 21, "driving it keeps one every 15")

local spur = {}
for i = 0, 10 do spur[#spur + 1] = { x = i * 5, y = 0 } end
for i = 1, 8 do spur[#spur + 1] = { x = 50, y = i * 5 } end
for i = 7, 0, -1 do spur[#spur + 1] = { x = 50.5, y = i * 5 + 1 } end
for i = 11, 20 do spur[#spur + 1] = { x = i * 5, y = 0.5 } end
G.same(near(Route.trailLength(spur), 178.6, 0.5), true, "a walk with a side trip into a building is 179 tiles")
local back = Route.trailBack(spur, 101, 1)
Route.measure(back)
G.same(back[#back].x .. "," .. back[#back].y, "0,0", "Back the way I came ends where the trail began")
G.same(back[#back].s < 110, true, "and skips the side trip instead of walking it again")
G.same(Route.trailBack({ { x = 0, y = 0 } }, 5, 5), nil, "no way back without a trail")

symbols = { note(75, 100, "Horde here"), note(500, 500, nil, "Skull"), note(10, 10, "Water tower"), note(20, 20, nil, "Star") }
player.x, player.y = 0, 0
local dangers = Route.dangerNotes(player)
G.same(#dangers .. " " .. dangers[1].x .. " " .. dangers[2].x, "2 75 500", "danger notes are the skull-type symbols and notes that say horde, danger or avoid")
G.same(Route.nearestNote(player).label, "Water tower", "the nearest note is found for the menu")

G.same(Route.minutes(100, false), nil, "no arrival time before your pace is known")
Route.pace = {}
Route.paceAt = nil
Route.notePace(0, 0, 10, false, 1000)
Route.notePace(1.5, 0, 10 + 1 / 150, false, 2000)
G.same(near(Route.pace.foot, 225, 0.5), true, "pace is measured in tiles per game hour while you move")
Route.notePace(1.6, 0, 10 + 2 / 150, false, 3000)
G.same(near(Route.pace.foot, 225, 0.5), true, "standing still does not drag it down")
G.same(near(Route.minutes(225, false), 2.5), true, "225 tiles at that pace is one game hour, 2.5 real minutes on a one-hour day")
G.same(Route.minutesText(0.4) .. "|" .. Route.minutesText(4.6) .. "|" .. Route.minutesText(120), "under a minute of play|about 5 min of play|about 2.0 h of play", "arrival times are rounded for reading, in real minutes of play")

Route.goal, Route.pin = { x = 120.7, y = 80.2, kind = "note", label = "Water\ntower, north" }, { x = 5, y = 6, name = "Chevalier Nyala" }
Route.settings = { avoid = false, trail = true }
local saved = Route.encode()
local again = Route.decode(saved, "Save A")
G.same(again.goal.x .. " " .. again.goal.y .. " " .. again.goal.kind .. " " .. again.goal.label, "120 80 note Water tower, north", "the goal is saved with its name")
G.same(again.pin.name .. tostring(again.settings.avoid) .. tostring(again.settings.trail), "Chevalier Nyalafalsetrue", "with the vehicle pin and your settings")
local other = Route.decode(saved, "Save B")
G.same(tostring(other.goal) .. tostring(other.pin) .. tostring(other.settings.avoid), "nilnilfalse", "another save keeps the settings but not the goal or pin")
Route.goal, Route.pin = nil, nil
Route.settings = { avoid = true, trail = true }

Roads.state, Roads.graph, Roads.job = "empty", nil, nil
Route.pace, Route.paceAt = {}, nil
symbols = {}
gameStreets = {}
for _, s in ipairs(town) do gameStreets[#gameStreets + 1] = s end
for i = 1, 600 do gameStreets[#gameStreets + 1] = street("Farm Road " .. i, 5, 5000 + i * 40, 5000, 5000 + i * 40, 5200) end
player.x, player.y, player.vehicle = 0, 100, nil
G.fire("OnGameStart")
G.same(Route.startAt, G.now + 2000, "the street lines are read two seconds into the game")
Route.to(150, 200, "2nd Av", "point")
G.same(Route.mode .. " " .. tostring(Route.wantSearch), "straight true", "a goal set before the roads are ready points straight at it")
local head, second = Route.lines(Route.guidance(), player.x, player.y)
G.same(head .. " / " .. second, "180 m SE to 2nd Av / Finding the road route", "and says the road route is being found")
G.now = G.now + 2500
local frames = 0
while Roads.state ~= "ready" and frames < 2000 do
    G.now = G.now + 16
    G.fire("OnTick")
    frames = frames + 1
end
G.same(Roads.state == "ready" and frames > 5, true, "the road net is built over many frames, not in one")
G.same(G.logged("roads: "), 1, "and the log says once that it is ready")
G.same(G.logged("links ready for routes (streets read in 0 ms, net built in 0 ms over " .. Route.buildCost.frames .. " frames)"), 1, "with what reading and building cost")
for _ = 1, 5 do
    G.now = G.now + 16
    G.fire("OnTick")
end
G.same(Route.mode, "road", "then the route follows the streets")
head, second = Route.lines(Route.guidance(), player.x, player.y)
G.same(head .. " / " .. second, "150 m  Turn right onto 2nd Av / then arrive   250 m to go", "with the next turn, the one after and what is left")

local function frame(ms)
    G.now = G.now + (ms or 300)
    G.fire("OnTick")
end
player.x = 75
frame()
G.same(near(Route.guidance().distance, 75) and near(Route.guidance().remaining, 175), true, "walking on counts the distance down")
player.x, player.y = 150, 150
frame()
G.same(Route.phrase(Route.guidance().step), "Arrive", "past the corner the next step is the arrival")
local ahead = Route.guidance()
G.same(near(ahead.aheadX, 150) and near(ahead.aheadY, 175), true, "the compass is given a point 25 tiles further along the route")

player.x, player.y = 40, 140
frame()
G.same(Route.offSince ~= nil and Route.search == nil, true, "off the route, it waits a moment first")
frame(3100)
for _ = 1, 5 do frame(16) end
G.same(Route.offSince == nil and near(Route.path[1].x, 40) and near(Route.path[1].y, 140), true, "then plans again from where you are")

player.vehicle = { getX = function() return 40 end, getY = function() return 140 end }
frame()
for _ = 1, 5 do frame(16) end
G.same(Route.plannedAt.driving, true, "getting into a vehicle plans the route for driving")
G.same(Route.pin, nil, "and there is no vehicle pin while you drive")
player.vehicle = nil
frame()
G.same(Route.pin ~= nil and Route.pin.x .. "," .. Route.pin.y .. " " .. Route.pin.name, "40,140 Vehicle", "getting out pins where you left it")
G.same(#Route.trail <= 1, true, "and the trail starts again there")
for _ = 1, 5 do frame(16) end

player.x, player.y = 150, 196
frame()
G.same(Route.goal == nil and Route.justArrived(G.now) ~= nil and Route.justArrived(G.now).label, "2nd Av", "within a few tiles of the goal you have arrived and the route clears")
G.same(Route.justArrived(G.now + 6000), nil, "the arrival note goes after five seconds")

Route.to(2050, 2000, "Island Road", "point")
for _ = 1, 5 do frame(16) end
G.same(Route.mode, "straight", "a goal the roads cannot reach keeps the straight pointer")
head, second = Route.lines(Route.guidance(), player.x, player.y)
G.same(second:find("No road route from here", 1, true) ~= nil, true, "and says so")
Route.clear()
G.same(Route.goal == nil and Route.path == nil, true, "Clear the route removes it")
Route.goal = { x = 150, y = 190, label = "2nd Av", kind = "point" }
frame()
G.same(Route.path ~= nil, true, "a goal that has no line yet gets one on the next look")
Route.clear()

local realClock, realTrack = getTimestampMs, Route.track
Roads.begin(gameStreets)
local ticking = 0
getTimestampMs = function() ticking = ticking + 3; return ticking end
Route.buildRoads()
G.same(Roads.job.phase .. " " .. Roads.job.at, "crossings 20", "when a frame is already short of time, the road net takes one small step and waits")
getTimestampMs = realClock
Roads.build(town)
Route.to(150, 190, "2nd Av", "point")
Route.track = function() error("boom") end
frame()
frame()
G.same(G.logged("routes stopped until the next start after an error") .. " " .. tostring(UI.stopped.routes) .. " " .. tostring(Route.goal), "1 true nil",
    "an error in the route work is logged once and stops the routes instead of repeating every frame")
Route.track, UI.stopped.routes = realTrack, nil

Route.trail = {}
for i = 0, 20 do Route.noteTrail(100 + i * 5, 500, false) end
player.x, player.y = 201, 500
G.same(Route.back(), true, "Back the way I came starts from the trail")
G.same(Route.mode .. " " .. Route.goal.label, "trail where you got out", "and leads to where you got out")
head, second = Route.lines(Route.guidance(), player.x, player.y)
G.same(head .. " / " .. second, "Back the way you came / 101 m to where you got out", "saying how far it is")
Route.pace.foot = 225
head, second = Route.lines(Route.guidance(), player.x, player.y)
G.same(second, "101 m to where you got out, about 1 min of play", "and how long it takes once your pace is known")
Route.pace = {}
frame()
G.same(#Route.trail, 21, "walking back adds nothing to the trail")
player.x = 150
frame()
Route.clear()
G.same(#Route.trail, 11, "clearing it halfway keeps the part not walked back yet")
Route.back()
player.x = 101
frame()
G.same(Route.goal == nil and #Route.trail <= 1, true, "arriving at the start ends the trail")

symbols = { note(10, 110, "Water tower") }
Route.pin = { x = 40, y = 140, name = "Chevalier Nyala" }
Route.trail = {}
for i = 0, 20 do Route.noteTrail(i * 5, 100, false) end
player.x, player.y = 100, 100
local menu = fakeMenu()
Route.fillMenu(menu, player, 150, 198)
local names = {}
for _, o in ipairs(menu.options) do names[#names + 1] = o.name end
G.same(table.concat(names, " | "), "Route here (2nd Av) | Route to my vehicle (Chevalier Nyala, 72 m) | Route to the nearest note (Water tower, 91 m) | " ..
    "Back the way I came (100 m) | [x] Routes steer around danger notes | [x] Show my trail on the maps", "the route menu offers every way to pick a goal")
menu.options[1].fn()
G.same(Route.goal.label .. " " .. Route.goal.kind, "2nd Av point", "Route here names the goal after the street")
local menu2 = fakeMenu()
Route.fillMenu(menu2, player)
G.same(menu2.options[1].name:find("Route here", 1, true), nil, "menus with no spot under the pointer leave Route here out")
G.same(optionLike(menu2, "Clear the route") ~= nil, true, "and offer Clear the route while one is on")
optionLike(menu2, "Route to my vehicle").fn()
G.same(Route.goal.kind .. " " .. Route.goal.label, "vehicle Chevalier Nyala", "Route to my vehicle aims at the pin")
optionLike(menu2, "Routes steer around danger notes").fn()
G.same(Route.settings.avoid, false, "the danger switch is saved")
G.same(files["RVFUI_route.txt"] ~= nil and table.concat(files["RVFUI_route.txt"], ";"):find("avoid=0", 1, true) ~= nil, true, "in the route's own file")
Route.settings.avoid = true
SandboxVars = { MGRS = { style = 1 } }
G.same(Route.hereLabel(900, 900), "grid D4 55", "a spot away from any street is named by its grid when the MGRS grid is on the maps")
SandboxVars = nil
G.same(Route.hereLabel(60, 140), "near Elm St", "without it, by a street within 60 tiles")
G.same(Route.hereLabel(900, 900), "the picked spot", "or plainly when no street is near")
Route.clear()
Route.pin, Route.trail = nil, {}

require "RVFUI/Senses"
local Senses = UI.Senses
local view = {}
RVFUI_viewValue = function(name) return view[name] end
G.same(Senses.view3D(), false, "without Viewpoint's 3D view the game's own sight rule stands")
G.same(near(Senses.arcCos(144), 0.2) and near(Senses.arcCos(nil), 0.2) and near(Senses.arcCos(0), 0.2), true, "the day sight arc is 157 degrees, also before the game has worked it out")
G.same(near(Senses.arcCos(180), 0) and near(Senses.arcCos(18), 0.9) and near(Senses.arcCos(360), -1), true, "wider with Eagle Eyed, narrow in the dark, all round at 360")
local function zed(zx, zy, zz, alpha)
    return { getX = function() return zx end, getY = function() return zy end, getZ = function() return zz or 0 end, isDead = function() return false end,
        getTargetAlpha = function() return alpha == nil and 1 or alpha end }
end
player.x, player.y, player.z, player.yaw = 100, 100, 0, 0
local crowd = javaList({ zed(105, 100), zed(95, 100), zed(98, 100), zed(100, 110), zed(103, 110), zed(110, 100, 0, 0), zed(104, 100, 1), zed(300, 100) })
G.same(#Senses.zombies(player, crowd, 20), 5, "in the game's own view every zombie it shows you counts, on your floor and in range")
view.enabled = 1
RVFUI_cameraYaw = function() return 0 end
G.same(Senses.view3D(), true, "with Viewpoint's 3D view on")
local sensed = Senses.zombies(player, crowd, 20)
local where = {}
for _, z in ipairs(sensed) do where[#where + 1] = z.x .. "," .. z.y end
G.same(table.concat(where, " "), "105,100 98,100 103,110", "only zombies inside your sight arc or within earshot count, not the one behind you nor the one square beside you")
RVFUI_visionArc = function() return 18 end
G.same(#Senses.zombies(player, crowd, 20), 2, "in the dark the arc narrows to what is in front")
RVFUI_visionArc = nil
player.hear = 6.5
G.same(#Senses.zombies(player, crowd, 20), 4, "Keen Hearing reaches the one 5 tiles behind")
player.hear = 3.5

local person = zed(104, 100)
person.npc = true
local withPerson = javaList({ zed(105, 100), person })
G.same(#Senses.zombies(player, withPerson, 20), 2, "without Project A-Life every zombie is a zombie")
ProjectALife = { Interop = { isNpc = function(z) return z.npc == true end } }
G.same(#Senses.zombies(player, withPerson, 20), 1, "an A-Life person (a zombie body the mod drives) is not counted as a zombie")
ProjectALife = nil

local ALife = UI.ALife
G.same(ALife.mapMod(), nil, "without A-Life NPCs on Map there are no map rows to keep fresh")
local function body(uid, generation, dead, corpseOf)
    local data = uid and { ProjectALifeUID = uid, ProjectALifeGeneration = generation, ProjectALifeCorpseOf = corpseOf } or nil
    return { isDead = function() return dead == true end, hasModData = function() return data ~= nil end, getModData = function() return data end }
end
local bodies = { body("a", 1), body("a", 3), body("a", 2), body("b", 1, true), body("c", 1, false, "x"), body(nil), body("", 1) }
local shells = ALife.shells(javaList(bodies))
local found = {}
for uid, s in pairs(shells) do found[#found + 1] = uid .. s.generation .. tostring(s.shell == bodies[2]) end
G.same(table.concat(found, " "), "a3true", "each living person keeps its newest body; dead ones, corpse skins and plain zombies are left out")
local f = ALife.filter(40.2)
G.same(f.radius .. tostring(f.stances.hostile and f.stances.careful and f.stances.neutral and f.stances.friendly), "61true", "rows are asked for as far as the minimap reaches, every stance, when A-Life NPCs on Map has no options")
local theirOptions = {
    radius = { getValue = function() return 30 end },
    stances = { values = { {}, {}, {}, {} }, getValue = function(_, i) return i ~= 2 end },
}
PZAPI = { ModOptions = { getOptions = function(_, id) return id == "ALifeNpcMap" and { getOption = function(_, key) return theirOptions[key] end } or nil end } }
f = ALife.filter(40.2)
G.same(f.radius .. tostring(f.stances.careful) .. tostring(f.stances.friendly), "30falsetrue", "its own radius and stance ticks are kept when they ask for less")
theirOptions.radius = { getValue = function() return 0 end }
G.same(ALife.filter(40.2).radius, 61, "its whole-map radius is narrowed to what the minimap shows")
PZAPI = nil
local asked, sent = {}, {}
ALifeNpcMap = { MODULE = "ALifeNpcMap", rows = {}, shells = {},
    readFilter = function(args) return { from = args } end,
    collect = function(_, filter) asked[#asked + 1] = filter.from.radius; return { { x = 1, y = 2 } } end }
function sendClientCommand(_, module, command, args) sent[#sent + 1] = module .. " " .. command .. " " .. args.radius end
local gameCell = G.cell
G.cell = { getZombieList = function() return javaList(bodies) end }
local worldMap = { shown = true, isVisible = function(self) return self.shown end }
ISWorldMap_instance = worldMap
local function reach() return 10 end
G.same(ALife.feedMap(player, 10000, reach), false, "while the world map is open A-Life NPCs on Map refreshes itself")
worldMap.shown = false
G.same(ALife.feedMap(player, 10000, reach), true, "with only our minimap up, its rows are refreshed for it")
G.same(#ALifeNpcMap.rows .. " " .. table.concat(asked, ","), "1 30", "in single player straight from A-Life")
G.same(ALifeNpcMap.shells.a ~= nil, true, "and the bodies it moves between snapshots are found again")
G.same(ALife.feedMap(player, 10500, reach), false, "at most once a second")
G.client = true
G.same(ALife.feedMap(player, 12000, reach), true, "on a server it asks the server")
G.same(table.concat(sent, ","), "ALifeNpcMap snapshot 30", "with A-Life NPCs on Map's own command")
G.same(ALife.feedMap(player, 13000, reach), false, "every two seconds")
G.client = nil
do
    local crowd = {}
    for i = 1, 200 do crowd[i] = body("p" .. i, 1) end
    G.cell = { getZombieList = function() return javaList(crowd) end }
    ALifeNpcMap.shells = {}
    local function shellCount()
        local n = 0
        for _ in pairs(ALifeNpcMap.shells) do n = n + 1 end
        return n
    end
    ALife.feedMap(player, 20000, reach)
    G.same(shellCount(), 0, "200 bodies are read over several updates, and the last full read stays until the new one is done")
    for t = 1, 3 do ALife.feedMap(player, 20000 + t * 16, reach) end
    G.same(shellCount(), 200, "after four updates every body is found")
end
ALifeNpcMap.rows = { { x = 1, y = 2 } }
worldMap.shown = true
ALife.clearMap()
G.same(#ALifeNpcMap.rows, 1, "with A-Life people off on our minimap, rows the open world map uses are left alone")
worldMap.shown = false
ALife.clearMap()
G.same(#ALifeNpcMap.rows, 0, "once it closes they are cleared, so no dots show on ours")
ALifeNpcMap, ISWorldMap_instance, sendClientCommand = nil, nil, nil
G.cell = gameCell

view.cameraX, view.cameraY, view.frameFovY = 0, 0, math.rad(80)
local cam = Senses.camera(player)
G.same(near(math.deg(cam.half), 56.2, 0.2), true, "an 80 degree tall view on a 16:9 screen is 112 degrees wide")
G.same(tostring(Senses.onScreen(cam, 110, 100)) .. tostring(Senses.onScreen(cam, 100, 110)) .. tostring(Senses.onScreen(cam, 90, 100)), "truefalsefalse", "ahead is on screen, beside and behind are not")
G.same(near(math.deg(Senses.bearing(cam, 100, 110)), 90) and near(math.deg(Senses.bearing(cam, 100, 90)), -90), true, "bearings run clockwise from where you look: south of an east-facing view is to the right")
view.cameraX = -3
G.same(near(Senses.camera(player).x, 97), true, "the third-person camera's place behind you is used")
view.cameraX = 0

require "RVFUI/Scroll"
do
    local Scroll = UI.Scroll
    G.same(Scroll.thumb({ x = 0, y = 0, h = 100, content = 80, scroll = 0 }), nil, "a list that fits draws no scrollbar")
    local bar = { x = 200, y = 50, h = 100, content = 400, scroll = 0 }
    local ty, th = Scroll.thumb(bar)
    G.same(ty .. " " .. th, "0 25", "the thumb is as tall as the share of the list on view, at the top")
    bar.scroll = 300
    G.same((Scroll.thumb(bar)), 75, "and at the bottom when scrolled to the end")
    bar.scroll = 0
    G.same(Scroll.press(bar, 100, 60), nil, "a press away from the bar is the list's own")
    local grab = Scroll.press(bar, 202, 60)
    G.same(grab.scroll, 0, "a press on the thumb grabs it where it is")
    G.same(Scroll.drag(grab, 60 + 25), 100, "dragging it a third of the way scrolls a third of the list")
    G.same(Scroll.drag(grab, 60 + 500), 300, "and never past the end")
    G.same(Scroll.press(bar, 201, 150).scroll, 300, "a press low on the track jumps there")
end

require "RVFUI/Alarm"
local Alarm = UI.Alarm
local list = Alarm.nearestFirst({ { x = 100, y = 108, dist = 8 }, { x = 100, y = 103, dist = 3 }, { x = 110, y = 100, dist = 10 },
    { x = 99, y = 108, dist = 8.1 }, { x = 92, y = 100, dist = 8 } }, 40)
G.same(list[1].dist, 3, "the alarm takes the nearest first")
local arcs = Alarm.arcs(cam, list, 10)
G.same(#arcs, 2, "zombies on screen get no arc, and two close together share one")
G.same(tostring(arcs[1].red) .. " " .. arcs[1].count .. " " .. tostring(arcs[2].red), "true 3 false", "within 4 tiles it is red, further out amber")
G.same(near(math.deg(arcs[1].angle), 90) and near(math.abs(math.deg(arcs[2].angle)), 180), true, "each arc sits where the zombie is, relative to your view")
G.same(#Alarm.arcs(cam, list, 1), 1, "the number of arcs is capped")
G.same(Alarm.alpha(arcs[2], 12, 0) < Alarm.alpha({ dist = 5 }, 12, 0), true, "amber arcs are fainter the further away")
local as = Alarm.decode(Alarm.encode({ range = 16, strength = "faint", sound = true, vehicles = true }))
G.same(as.range .. as.strength .. tostring(as.sound) .. tostring(as.vehicles), "16fainttruetrue", "alarm settings round-trip through the file")
local fallback = Alarm.decode({ "range=99", "strength=blinding" })
G.same(fallback.range .. fallback.strength, "12normal", "an unknown range or strength falls back to 12 tiles, drawn normally")
local amber = Alarm.alpha({ dist = 6 }, 12, 0)
Alarm.settings.strength = "faint"
local faint = Alarm.alpha({ dist = 6 }, 12, 0)
Alarm.settings.strength = "strong"
G.same(near(amber, 0.575) and near(faint, 0.345) and near(Alarm.alpha({ dist = 6 }, 12, 0), 0.8625) and Alarm.alpha({ dist = 1, red = true }, 12, 100) <= 1, true,
    "arcs can be drawn fainter or stronger, never past solid")
Alarm.settings.strength = "normal"

UI.options.hudAlarm = true
G.cell.getZombieList = function() return crowd end
Alarm.ensure()
local layer = Alarm.layer
G.same(layer ~= nil and layer.inManager and layer.consumes, false, "the arcs are drawn by a piece that never takes mouse clicks")
G.quads = {}
layer:render()
G.same(#layer.arcs .. " " .. #G.quads, "2 12", "two zombies sensed off screen draw two arcs of six slices")
local behind, right = G.quads[1], G.quads[7]
G.same(near(behind[1], 960, 60) and behind[2] > 540 + 300, true, "the red arc for the one behind you is at the bottom of the ring")
G.same(right[1] > 960 + 250 and near(right[2], 540, 160), true, "the amber arc for the one on your right is on the right")
Alarm.settings.sound = true
layer:render()
G.same(#sounds, 0, "no tick while nothing new is close")
crowd = javaList({})
layer.nextScan = 0
layer:render()
crowd = javaList({ zed(100, 102) })
layer.nextScan = 0
layer:render()
G.same(sounds[1], "UIHighlightMainMenuItem", "a soft tick when one gets within 4 tiles, if switched on")
Alarm.settings.sound = false
player.vehicle = {}
layer:render()
G.same(#layer.zombies, 0, "no arcs in a vehicle unless asked for")
player.vehicle = nil
view.enabled = 0
G.quads = {}
layer:render()
G.same(#G.quads, 0, "and none in the isometric view, where nothing is behind the camera")
view.enabled = 1
local function rowOf(page, label)
    for _, section in ipairs(UI.Settings.sectionsOf(page)) do
        for _, row in ipairs(section.rows) do if row.label == label then return row end end
    end
end
G.same(UI.Settings.page("arcs") == Alarm.PAGE and Alarm.PAGE.enabled(), true, "the warning arcs have a page in the settings window, usable while they are on")
rowOf(Alarm.PAGE, "Warn within").set(16)
G.same(Alarm.settings.range, 16, "the range is picked on the page")
rowOf(Alarm.PAGE, "Strength").set("faint")
G.same(Alarm.settings.strength, "faint", "and so is how strongly the arcs are drawn")
Alarm.settings.strength = "normal"
G.same(rowOf(Alarm.PAGE, "Warn within").tip:find("see or hear", 1, true) ~= nil, true, "with a line that says what they show")
rowOf(Alarm.PAGE, "In a vehicle").set(true)
G.same(Alarm.settings.vehicles, true, "warning in a vehicle is a switch on the page")
Alarm.PAGE.reset()
G.same(Alarm.settings.range .. Alarm.settings.strength .. tostring(Alarm.settings.vehicles), "12normalfalse", "and Reset puts them all back")
local amenu = fakeMenu()
Alarm.addMenuOption(amenu)
amenu.options[1].fn()
G.same(amenu.options[1].name .. " " .. tostring(UI.Settings.showing("arcs")), "Zombie warning arcs... true", "Zombie warning arcs... in a menu opens that page")
UI.Settings.close()
UI.options.hudAlarm = false
Alarm.ensure()
G.same(Alarm.layer, nil, "switching the alarm off removes it")

require "RVFUI/RouteMap"
local Draw = UI.RouteMap
local x1, y1, x2, y2 = Draw.clip(-10, 5, 30, 5, { x = 0, y = 0, w = 20, h = 10 })
G.same(x1 .. "," .. y1 .. " " .. x2 .. "," .. y2, "0,5 20,5", "a line is cut to the map's edge")
G.same(Draw.clip(-10, 50, 30, 50, { x = 0, y = 0, w = 20, h = 10 }), nil, "and dropped when it misses the map")
local api = {
    worldToUIX = function(_, wx) return (wx - 100) * 2 end,
    worldToUIY = function(_, _, wy) return (wy - 100) * 2 end,
    uiToWorldX = function(_, ux) return ux / 2 + 100 end,
    uiToWorldY = function(_, _, uy) return uy / 2 + 100 end,
}
local canvas = Base.new(Base, 0, 0, 200, 200)
canvas:instantiate()
local v = Draw.view(canvas, api, 10, 10, { x = 10, y = 10, w = 200, h = 200 })
G.same(v.minX .. " " .. v.maxX .. " " .. v.scale, "100 200 2", "the map view knows which part of the world it shows and at what scale")
G.quads = {}
local shown = { { x = 100, y = 150, leg = { name = "", offRoad = true } }, { x = 120, y = 150, leg = { name = "Oak St" } }, { x = 180, y = 150, leg = { name = "Oak St" } },
    { x = 500, y = 150, leg = { name = "Oak St" } }, { x = 500, y = 900 } }
Route.measure(shown)
Draw.path(v, shown, { seg = 1, s = 0 }, Draw.MINIMAP)
G.same(#G.quads, 7, "the walk to the road is dashed, each road piece in view is drawn with an outline, and the rest is skipped")
G.quads = {}
Draw.path(v, shown, { seg = 2, s = 50 }, Draw.MINIMAP)
G.same(#G.quads, 4, "the part already behind you is not drawn")
G.same(near(G.quads[1][1], 110) and near(G.quads[1][2], 110, 3), true, "and the line starts where you are")

player.x, player.y = 0, 100
Roads.build(town)
Route.to(150, 200, "2nd Av", "point")
for _ = 1, 5 do frame(16) end
Route.pin = { x = 140, y = 140, name = "Chevalier Nyala" }
mapCalls = {}
local worldMap = Base.new(Base, 0, 0, 1920, 1080)
worldMap:instantiate()
worldMap.mapAPI = api
G.quads, G.drawn = {}, ""
ISWorldMap.prerender(worldMap)
G.same(mapCalls[1], "game prerender", "the world map still draws its own things first")
G.same(#G.quads, 10, "then the route line in view with its outline, the goal and the vehicle pin")
G.same(G.drawn:find("2nd Av, 250 m to go", 1, true) ~= nil and G.drawn:find("Your vehicle: Chevalier Nyala", 1, true) ~= nil, true, "with the goal and vehicle named beside their markers")

G.same(ISWorldMap.onRightMouseUp(worldMap, 100, 180), true, "right-click on the world map opens a menu")
G.same(playerMenu.requestX .. "," .. playerMenu.requestY .. " " .. playerMenu.options[1].name, "100,180 Route here (2nd Av)", "at the pointer, with Route here for that spot")
playerMenu.options[1].fn()
G.same(Route.goal.x .. "," .. Route.goal.y, "150,190", "and the spot under the pointer becomes the goal")
local debugMenu = ISContextMenu.get(0, 300, 400)
debugMenu:addOption("Show Cell Grid")
local before = ISWorldMap.onRightMouseUp
ISWorldMap.onRightMouseUp(worldMap, 300, 400)
G.same(playerMenu == debugMenu and #debugMenu.options > 1 and debugMenu.options[1].name, "Show Cell Grid", "a menu the game or another mod opened there is added to, not replaced")
symbolsTookClick = true
playerMenu.visible = false
local kept = playerMenu
G.same(ISWorldMap.onRightMouseUp(worldMap, 50, 60), true, "when the map's note tools take the click")
G.same(playerMenu == kept, true, "no route menu opens over them")
symbolsTookClick = false
Route.clear()
Route.pin = nil

local realOnWorldMap, realMapMenu = Draw.onWorldMap, Draw.mapMenu
Draw.onWorldMap = function() error("line boom") end
Draw.mapMenu = function() error("menu boom") end
mapCalls = {}
ISWorldMap.prerender(worldMap)
ISWorldMap.prerender(worldMap)
G.same(#mapCalls .. " " .. G.logged("the route line on the world map stopped until the next start after an error"), "2 1",
    "an error while drawing the route on the world map is logged once, and the map itself keeps drawing")
symbolsTookClick = true
G.same(ISWorldMap.onRightMouseUp(worldMap, 50, 60), true, "an error in the route menu leaves the game's own answer to the click as it was")
symbolsTookClick = false
G.same(ISWorldMap.onRightMouseUp(worldMap, 50, 60), false, "whether the game took the click or not")
G.same(G.logged("the route menu on the world map stopped until the next start after an error"), 1, "and is logged once too")
Draw.onWorldMap, Draw.mapMenu = realOnWorldMap, realMapMenu
UI.stopped["the route line on the world map"], UI.stopped["the route menu on the world map"] = nil, nil

function getActivatedMods() return { contains = function(_, id) return G.pdaMod == true and id == "ProjectRPGExpanded" end } end
dofile(ROOT .. "RVFUI/Strip.lua")
local Strip = UI.Strip
G.same(Strip.bearing(0, -1) .. " " .. Strip.bearing(1, 0) .. " " .. Strip.bearing(0, 1) .. " " .. Strip.bearing(-1, 0), "0 90 180 270", "bearings: north is 0, east 90")
G.same(Strip.offset(350, 10) .. " " .. Strip.offset(10, 350) .. " " .. Strip.offset(180, 0), "-20 20 -180", "the offset from your heading takes the short way round")
player.yaw = -math.pi / 2
view.enabled = 0
G.same(near(Strip.heading(player), 0), true, "in the game's own view the heading is where the character faces: north reads 0")
view.enabled = 1
G.same(Strip.heading(player), 90, "in the 3D view it is where the camera looks")
G.same(Strip.bearing(-1, 0) .. " " .. Strip.offset(10, 350) .. " " .. Notes.direction(-5, 0) .. " " .. Notes.direction(-5, 5) .. " " .. Notes.direction(-1, -9),
    "270 20 W SW N", "bearings to the west stay between 0 and 360")
local ticks = Strip.ticks(0, 720)
local letters = {}
for _, t in ipairs(ticks) do if t.text then letters[#letters + 1] = t.text .. "@" .. t.x end end
G.same(#ticks .. " " .. table.concat(letters, " "), "13 N@360 NE@540 E@720 W@0 NW@180", "the strip shows 90 degrees each side with a tick every 15 and the compass letters")
local mx, beyond, dist = Strip.place({ x = 100, y = 0 }, 0, 0, 0, 720)
G.same(mx .. " " .. beyond .. " " .. dist, "720 0 100", "a marker due east sits at the right end when you face north")
mx, beyond = Strip.place({ x = 0, y = 100 }, 0, 0, 0, 720)
G.same(tostring(mx == 0 or mx == 720) .. " " .. math.abs(beyond), "true 1", "one behind you is pinned to an end with an arrow")
local st = Strip.decode(Strip.encode({ x = 30, y = 40, locked = true, when = "route", notes = false, opacity = 70, size = "large", fade = true }))
G.same(st.x .. st.when .. tostring(st.notes) .. tostring(st.locked) .. st.opacity .. st.size, "30routefalsetrue70large", "strip settings round-trip through the file")
G.same(Strip.decode({ "when=sometimes" }).when, "always", "an unknown setting falls back to always shown")

UI.options.hudStrip = true
Strip.settings = Strip.defaults()
Strip.ensure()
local strip = Strip.panel
G.same(strip ~= nil and strip.inManager, true, "the compass strip is on by default")
player.x, player.y, player.yaw = 0, 100, 0
symbols = { note(60, 100, "Water tower") }
Route.noteCache = nil
G.same(#Route.notes(player), 1, "map notes for routes and the strip are read")
symbols = { note(60, 100, "Water tower"), note(0, 4000, "Far camp") }
player.x = 10
local cached = Route.notes(player)
G.same(#cached .. " " .. cached[1].distance, "1 50", "then kept for a moment, with distances still following you")
G.now = G.now + 1500
G.same(#Route.notes(player), 2, "and read again after a second and a half")
player.x = 0
Route.pin = { x = 40, y = 140, name = "Chevalier Nyala" }
Route.to(150, 200, "2nd Av", "point")
for _ = 1, 5 do frame(16) end
frame(300)
local kinds = {}
for _, m in ipairs(strip.marks) do kinds[#kinds + 1] = m.kind end
G.same(table.concat(kinds, " "), "ahead goal pin note", "it marks the way ahead, the goal, your vehicle and the nearest notes within reach")
strip:prerender()
G.same(strip:getWidth() .. " " .. strip:getX() .. " " .. strip:getY(), "691 614 10", "it sits top centre, about a third of the screen wide")
local pda = { x = 1100, y = 4, w = 330, h = 100, shown = true }
function pda:getX() return self.x end
function pda:getY() return self.y end
function pda:getHeight() return self.h end
function pda:getIsVisible() return self.shown end
G.pdaHud = { card = pda }
strip:prerender()
G.same(strip:getWidth(), 691, "without the Survivor PDA mod nothing is looked for beside it")
G.pdaMod = true
strip:prerender()
G.same(strip:getX() .. " " .. strip:getWidth() .. " " .. strip.full, "614 480 691", "with its card over the right end, the strip stops beside the card and keeps its centre")
G.same(strip:gear().cx < 480, true, "so its gear can be reached")
player.yaw = -math.pi / 4
local byKind = {}
for _, p in ipairs(strip:layoutMarks(0, 100, 0)) do byKind[p.mark.kind] = p end
G.same(byKind.note.x .. " " .. byKind.note.beyond, "480 1", "a marker that lies behind the card is pinned to the end you can see")
player.yaw = 0
pda.x = 700
strip:prerender()
G.same(strip:getWidth(), 691, "a card over the middle is left alone")
pda.x, pda.y = 1100, 700
strip:prerender()
G.same(strip:getWidth(), 691, "and so is one lower on the screen")
pda.y, pda.shown = 4, false
strip:prerender()
G.same(strip:getWidth(), 691, "or a hidden one")
G.pdaMod = false
RVFHandheld = { Card = { shown = { getX = function() return 1200 end, getY = function() return 4 end, getHeight = function() return 90 end, getIsVisible = function() return true end } } }
strip:prerender()
G.same(strip:getWidth(), 580, "our own PDA's card gets the same room")
RVFHandheld = nil
strip:prerender()
G.quads, G.drawn = {}, ""
strip:render()
G.same(G.drawn:find("|E", 1, true) ~= nil and G.drawn:find("|N", 1, true) ~= nil and G.drawn:find("|S", 1, true) ~= nil, true, "facing east it shows N, E and S")
G.same(G.drawn:find("|150 m  Turn right onto 2nd Av", 1, true) ~= nil and G.drawn:find("|then arrive   250 m to go", 1, true) ~= nil, true, "the turn card under it reads the next turn and what follows")
G.same(G.drawn:find("|60 m", 1, true) ~= nil, true, "markers carry their distance")
G.same(#G.quads > 8, true, "with the turn arrow and the markers drawn")
Strip.settings.when = "route"
Route.clear()
frame(6000)
frame(300)
G.same(strip:getIsVisible(), false, "set to routes only, it hides when no route is on")
Strip.settings.when = "always"
frame(300)
G.same(strip:getIsVisible() and strip.line1 == nil, true, "set to always, it stays as a plain compass")
UI.screenCovered = function() return true end
frame(300)
G.same(strip:getIsVisible(), false, "and it steps aside while the inventory screen is open")
UI.screenCovered = nil
local smenu = fakeMenu()
UI.options.hudAlarm = true
Strip.fillMenu(smenu)
G.same(smenu.options[1].name .. " " .. tostring(optionLike(smenu, "Route to my vehicle") ~= nil) .. tostring(optionLike(smenu, "Zombie warning arcs...") ~= nil)
    .. tostring(optionLike(smenu, "Look") == nil and optionLike(smenu, "Show the compass") == nil), "Settings... truetruetrue",
    "its menu starts with Settings, keeps the routes and the arcs, and its own settings moved to the settings window")
rowOf(Strip.PAGE, "Show").set("route")
G.same(Strip.settings.when, "route", "and picking Only while a route is on on its page saves it")
frame(300)
G.same(strip:getIsVisible(), false, "with no route it is hidden")
UI.Settings.open("strip")
frame(300)
G.same(strip:getIsVisible(), true, "but it shows while its settings page is open")
UI.Settings.close()
frame(300)
G.same(strip:getIsVisible(), false, "and hides again when the window closes")
Strip.settings.when = "always"
frame(300)
strip.isMouseOver = function() return true end
strip:prerender()
local sg = strip:gear()
G.same(sg.cx > strip:getWidth() - 40 and sg.cy < 20, true, "pointing at the strip shows a gear at the right end of the compass")
strip:onMouseDown(sg.cx, sg.cy)
G.same(UI.Settings.showing("strip") and strip.moving == nil, true, "and the gear opens the strip's settings page")
UI.Settings.close()
strip.isMouseOver = nil
G.same(rowOf(Strip.PAGE, "Nearest map notes").tip, "Up to 3 of your notes within 600 m, with how far they are.", "the notes line says how many and how far")
UI.options.hudStrip = false
Strip.ensure()
G.same(Strip.panel, nil, "switching the strip off removes it")

local stoppedPieces = 0
for _ in pairs(UI.stopped) do stoppedPieces = stoppedPieces + 1 end
G.same(stoppedPieces, 0, "and nothing behind a guard threw an error along the way")

G.finish()
