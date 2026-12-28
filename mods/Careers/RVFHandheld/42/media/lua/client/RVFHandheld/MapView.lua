require "ISUI/ISUIElement"
require "ISUI/Maps/ISMapDefinitions"
require "RVFHandheld/Glass"
require "RVFHandheld/Work"
require "RVFHandheld/Way"

local H = RVFHandheld
local Draw, Letters, Way = H.Draw, H.Letters, H.Way
local C = H.Glass.color
if H.MapView then return end

local View = ISUIElement:derive("RVFHandheldMap")
H.MapView = View

local MOST_ZOOM, FIRST_ZOOM, CLOSE_ZOOM = 20, 13, 15.5
local CLICK_SLACK, PIN, LABEL = 4, 20, 23
local ROUTE = { r = 0.93, g = 0.18, b = 0.47 }
local LINE_EDGE = 60

local INK = { land = { 157, 144, 112 }, unknown = { 38, 42, 32 }, grid = { 48, 53, 40 }, wood = { 84, 105, 66 }, water = { 46, 93, 112 }, trail = { 131, 116, 84 },
    lane = { 176, 124, 52 }, road = { 190, 134, 56 }, rail = { 70, 66, 60 }, house = { 112, 88, 72 }, service = { 118, 96, 58 }, shop = { 148, 44, 36 } }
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
    o.hits, o.unit = {}, 1
    return o
end

function View:goTo(x, y, isClose)
    if not self.hasLooked then self.mapAPI:setZoom(FIRST_ZOOM) end
    self.hasLooked = true
    self.mapAPI:setZoom(isClose and math.max(CLOSE_ZOOM, self.mapAPI:getZoomF()) or self.mapAPI:getZoomF())
    self.mapAPI:centerOn(x, y)
end

function View:goToMe()
    local player = H.player()
    if player then self:goTo(player:getX(), player:getY()) end
end

function View:firstLook()
    if self.hasLooked then return end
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
    for _, road in ipairs(Way.mainRoads()) do self:lineOn(road.x1, road.y1, road.x2, road.y2, (road.wide and 3 or 1.5) * self.unit, C.high, 0.9) end
end

function View:drawWay()
    local path = Way.path()
    for _, layer in ipairs({ { 10, C.back }, { 6, ROUTE } }) do
        for i = 2, path and #path or 0 do self:lineOn(path[i - 1].x, path[i - 1].y, path[i].x, path[i].y, layer[1] * self.unit, layer[2], 1) end
    end
end

function View:label(text, x, y, color)
    local size = LABEL * self.unit
    local width, height = Letters.width("body", size, text), Letters.height("body", size)
    x = H.clamp(x, width / 2 + 5, math.max(width / 2 + 5, self.width - width / 2 - 5))
    Draw.rect(self, x - width / 2 - 5, y, width + 10, height, C.back, 0.82)
    Letters.draw(self, "body", size, text, x - width / 2, y, color)
end

function View:drawTowns(pins)
    if self.mapAPI:getZoomF() >= ROADS_UNTIL then return end
    local size, spots = LABEL * self.unit, {}
    local height, wide = Letters.height("body", size), PIN * 1.3 * self.unit
    for i, pin in ipairs(pins) do
        local x, y = self:spot(pin.x, pin.y)
        spots[i] = { x = x, y = y }
    end
    table.sort(spots, function(a, b) return a.y > b.y end)
    for _, town in ipairs(H.TOWNS) do
        local x, y = self:spot(town.x, town.y)
        local reach, top = Letters.width("body", size, town.name) / 2 + wide, y - height / 2
        for _, spot in ipairs(spots) do
            if math.abs(spot.x - x) < reach and spot.y + wide > top and spot.y - wide < top + height then top = spot.y - wide - height - 2 end
        end
        if x > 0 and x < self.width and top > 0 and top + height < self.height then self:label(town.name, x, top, C.ink) end
    end
end

function View:drawPin(pin)
    local x, y = self:spot(pin.x, pin.y)
    if not self:isNear(x, y) then return end
    local size = (pin.isOn and PIN * 1.3 or PIN) * self.unit
    local over = Draw.isOver(self, x - size, y - size, size * 2, size * 2)
    Draw.disc(self, x, y, size + 3 * self.unit, C.back)
    Draw.disc(self, x, y, size, pin.isOn and C.high or pin.color)
    Draw.icon(self, pin.icon, x, y, size * 1.4, C.back)
    if over or pin.isOn then self:label(pin.name, x, y + size + 5, pin.isOn and C.high or C.ink) end
    Draw.Hits.add(self, x - size, y - size, size * 2, size * 2, function() self.onPick(pin) end)
end

function View:drawMe()
    local player = H.player()
    if not player then return end
    local x, y = self:spot(player:getX(), player:getY())
    Draw.disc(self, x, y, 14 * self.unit, C.back)
    Draw.disc(self, x, y, 11 * self.unit, C.ink)
    Draw.disc(self, x, y, 5 * self.unit, C.bad)
end

function View:prerender()
    Draw.Hits.clear(self)
end

function View:render()
    Way.wantRoads()
    self:setStencilRect(0, 0, self.width, self.height)
    self:drawAtlas()
    self:drawWay()
    local pins = self.pins()
    self:drawTowns(pins)
    for _, pin in ipairs(pins) do self:drawPin(pin) end
    self:drawMe()
    if Way.isReading() then self:label(H.text("ReadingRoads"), self.width / 2, self.height - LABEL * 1.8 * self.unit, C.sub) end
    self:clearStencilRect()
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

function View:letGo()
    self.drag = nil
end

function View:onMouseUpOutside()
    self:letGo()
    return true
end

function View:onMouseWheel(del)
    self.mapAPI:zoomAt(self:getMouseX(), self:getMouseY(), del)
    return true
end
