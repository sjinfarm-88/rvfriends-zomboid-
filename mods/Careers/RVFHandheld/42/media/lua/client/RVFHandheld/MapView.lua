require "ISUI/ISUIElement"
require "ISUI/Maps/ISMapDefinitions"
require "RVFHandheld/Draw"
require "RVFHandheld/Work"
require "RVFHandheld/Way"

local H = RVFHandheld
local Draw, Look, Work, Way = H.Draw, H.Look, H.Work, H.Way
local C = Draw.color
if H.MapView then return end

local View = ISUIElement:derive("RVFHandheldMap")
H.MapView = View

local MOST_ZOOM, FIRST_ZOOM, CLOSE_ZOOM = 20, 13, 15.5
local CLICK_SLACK, PIN = 4, 15
local LINE_EDGE = 60

local INK = { land = { 9, 30, 23 }, unknown = { 6, 18, 14 }, grid = { 9, 26, 20 }, wood = { 13, 44, 32 }, water = { 16, 62, 72 }, trail = { 30, 74, 57 },
    lane = { 44, 104, 80 }, road = { 70, 150, 116 }, rail = { 60, 84, 100 }, house = { 24, 84, 62 }, service = { 34, 116, 86 }, shop = { 52, 142, 104 } }
local HOUSES = { "yes", "Residential" }
local SERVICES = { "CommunityServices", "Industrial", "Hospitality" }
local SHOPS = { "Medical", "RestaurantsAndEntertainment", "RetailAndCommercial" }

local function fill(style, name, key, value, ink, from)
    local layer = style:newPolygonLayer("rvf-" .. name)
    layer:setMinZoom(from or 0)
    layer:setFilter(key, value)
    layer:addFill(0, ink[1], ink[2], ink[3], 255)
end

local function setColor(api, name, ink)
    api[name](api, ink[1] / 255, ink[2] / 255, ink[3] / 255, 1)
end

local function paint(api)
    local style = api:getStyleAPI()
    setColor(api, "setBackgroundRGBA", INK.land)
    setColor(api, "setUnvisitedRGBA", INK.unknown)
    setColor(api, "setUnvisitedGridRGBA", INK.grid)
    style:clear()
    fill(style, "wood", "natural", "forest", INK.wood, 13)
    fill(style, "water", "water", "river", INK.water)
    fill(style, "trail", "highway", "trail", INK.trail, 13.5)
    fill(style, "lane", "highway", "tertiary", INK.lane, 12)
    fill(style, "road2", "highway", "secondary", INK.road)
    fill(style, "road1", "highway", "primary", INK.road)
    fill(style, "rail", "railway", "*", INK.rail, 13)
    for ink, kinds in pairs({ house = HOUSES, service = SERVICES, shop = SHOPS }) do
        for _, kind in ipairs(kinds) do fill(style, kind, "building", kind, INK[ink], 13) end
    end
end

function View:instantiate()
    self.javaObject = UIWorldMap.new(self)
    self.mapAPI = self.javaObject:getAPIv3()
    self.mapAPI:setMapItem(MapItem.getSingleton())
    self.mapAPI:setMaxZoom(MOST_ZOOM)
    self.javaObject:setX(self.x)
    self.javaObject:setY(self.y)
    self.javaObject:setWidth(self.width)
    self.javaObject:setHeight(self.height)
    MapUtils.initDefaultMapData(self)
    self.mapAPI:setBoundsFromWorld()
    paint(self.mapAPI)
    for _, name in ipairs({ "HideUnvisited", "Players", "RemotePlayers", "PlayerNames" }) do self.mapAPI:setBoolean(name, true) end
    for _, name in ipairs({ "Isometric", "Symbols", "ImagePyramid", "MiniMapSymbols", "ShowStreetNames", "LargeStreetLabel" }) do
        self.mapAPI:setBoolean(name, false)
    end
    self:createChildren()
end

function View:new()
    local o = ISUIElement.new(self, 0, 0, 100, 100)
    o.hits = {}
    return o
end

function View:goTo(x, y, isClose)
    self.mapAPI:setZoom(isClose and math.max(CLOSE_ZOOM, self.mapAPI:getZoomF()) or self.mapAPI:getZoomF())
    self.mapAPI:centerOn(x, y)
end

function View:goToMe()
    local player = H.player()
    if player then self:goTo(player:getX(), player:getY()) end
end

function View:firstLook()
    if self.hasLooked then return end
    self.hasLooked = true
    self.mapAPI:setZoom(FIRST_ZOOM)
    self:goToMe()
end

function View:zoom(by)
    self.mapAPI:zoomAt(self.width / 2, self.height / 2, -by)
end

function View:spot(x, y)
    return self.mapAPI:worldToUIX(x, y), self.mapAPI:worldToUIY(x, y)
end

function View:isNear(x, y)
    return x > -LINE_EDGE and y > -LINE_EDGE and x < self.width + LINE_EDGE and y < self.height + LINE_EDGE
end

function View:lineOn(x1, y1, x2, y2, width, color, alpha)
    x1, y1 = self:spot(x1, y1)
    x2, y2 = self:spot(x2, y2)
    if math.max(x1, x2) > 0 and math.min(x1, x2) < self.width and math.max(y1, y2) > 0 and math.min(y1, y2) < self.height then
        Draw.line(self, x1, y1, x2, y2, width, color, alpha)
    end
end

local ROADS_UNTIL = 14.5

function View:drawAtlas()
    if self.mapAPI:getZoomF() >= ROADS_UNTIL then return end
    for _, road in ipairs(Way.mainRoads()) do self:lineOn(road.x1, road.y1, road.x2, road.y2, road.wide and 3 or 1.5, C.half, 0.9) end
end

function View:drawWay()
    local path = Way.path()
    for i = 2, path and #path or 0 do self:lineOn(path[i - 1].x, path[i - 1].y, path[i].x, path[i].y, 5, C.key, 0.95) end
end

function View:label(text, x, y, color)
    local width, height = Look.textWidth(text) + 8, Look.fontHeight()
    Draw.rect(self, x - width / 2, y, width, height, C.ink, 0.7)
    Draw.centered(self, text, x, y, color)
end

-- A town's name moves up until no pin covers it
function View:drawTowns(pins)
    if self.mapAPI:getZoomF() >= ROADS_UNTIL then return end
    local height, spots = Look.fontHeight(), {}
    for i, pin in ipairs(pins) do
        local x, y = self:spot(pin.x, pin.y)
        spots[i] = { x = x, y = y }
    end
    table.sort(spots, function(a, b) return a.y > b.y end)
    for _, town in ipairs(H.TOWNS) do
        local x, y = self:spot(town.x, town.y)
        local reach, top = Look.textWidth(town.name) / 2 + PIN * 1.3, y - height / 2
        for _, spot in ipairs(spots) do
            if math.abs(spot.x - x) < reach and spot.y + PIN * 1.3 > top and spot.y - PIN * 1.3 < top + height then top = spot.y - PIN * 1.3 - height - 2 end
        end
        if self:isNear(x, y) then self:label(town.name, x, top, C.text) end
    end
end

-- pin: { id, icon, x, y, color, name, isOn }
function View:drawPin(pin)
    local x, y = self:spot(pin.x, pin.y)
    if not self:isNear(x, y) then return end
    local size = pin.isOn and PIN * 1.3 or PIN
    local over = Draw.isOver(self, x - size, y - size, size * 2, size * 2)
    Draw.disc(self, x, y, size + 2, C.ink)
    Draw.disc(self, x, y, size, pin.isOn and C.key or pin.color)
    Draw.icon(self, pin.icon, x, y, size * 1.4, C.ink)
    if over or pin.isOn then self:label(pin.name, x, y + size + 3, pin.isOn and C.key or C.text) end
    Draw.Hits.add(self, x - size, y - size, size * 2, size * 2, function() self.onPick(pin) end)
end

function View:drawMe()
    local player = H.player()
    if not player then return end
    local x, y = self:spot(player:getX(), player:getY())
    Draw.disc(self, x, y, 9, C.ink)
    Draw.disc(self, x, y, 7, C.text)
    Draw.disc(self, x, y, 3, C.key)
end

function View:prerender()
    Draw.Hits.clear(self)
end

function View:render()
    self:setStencilRect(0, 0, self.width, self.height)
    self:drawAtlas()
    self:drawWay()
    local pins = self.pins()
    self:drawTowns(pins)
    for _, pin in ipairs(pins) do self:drawPin(pin) end
    self:drawMe()
    self:clearStencilRect()
    Draw.frame(self, 0, 0, self.width, self.height, C.line)
end

function View:onMouseDown(x, y)
    local api = self.mapAPI
    self.drag = { x = x, y = y, zoom = api:getZoomF(), cx = api:getCenterWorldX(), cy = api:getCenterWorldY(), wx = api:uiToWorldX(x, y), wy = api:uiToWorldY(x, y) }
    return true
end

function View:onMouseMove()
    local from = self.drag
    if not from then return false end
    local x, y, api = self:getMouseX(), self:getMouseY(), self.mapAPI
    if not from.moved and math.abs(x - from.x) <= CLICK_SLACK and math.abs(y - from.y) <= CLICK_SLACK then return true end
    from.moved = true
    api:centerOn(from.cx + from.wx - api:uiToWorldX(x, y, from.zoom, from.cx, from.cy), from.cy + from.wy - api:uiToWorldY(x, y, from.zoom, from.cx, from.cy))
    return true
end
View.onMouseMoveOutside = View.onMouseMove

function View:onMouseUp(x, y)
    local from = self.drag
    self.drag = nil
    if not from or from.moved then return true end
    local hit = Draw.Hits.at(self, x, y)
    if hit then hit.action() else self.onPick(nil) end
    return true
end

function View:onMouseUpOutside()
    self.drag = nil
    return true
end

function View:onMouseWheel(del)
    self.mapAPI:zoomAt(self:getMouseX(), self:getMouseY(), del)
    return true
end
