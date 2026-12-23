require "RVFUI/Core"
require "RVFUI/Roads"

local UI = RVFUI
local Roads = UI.Roads
if UI.Place then return end

local Place = {}
UI.Place = Place

local TOWN_LAYER = "text-town"
local LABEL_PREFIX = "MapLabel_"
local USUAL_SCALE = 4.5
local TOWN_REACH = 1200
local NEAR_LABEL = 150
local KEEP_MS = 15000
local KEEP_TILES = 100
local STREET_REACH = { foot = 10, drive = 18 }

local function quiet() end

local Symbol = {}
Symbol.__index = function(_, name)
    if name == "setScale" then return function(self, scale) self.town.scale = tonumber(scale) end end
    return quiet
end

local function anything(result)
    return setmetatable({}, { __index = function() return function() return result end end })
end

function Place.recorder(found)
    local symbols = anything(setmetatable({ town = {} }, Symbol))
    local function add(_, text, layer, x, y)
        local town = { key = tostring(text), x = tonumber(x), y = tonumber(y) }
        if layer == TOWN_LAYER and town.x and town.y then found[#found + 1] = town end
        return setmetatable({ town = town }, Symbol)
    end
    rawset(symbols, "addUntranslatedText", add)
    rawset(symbols, "addTranslatedText", add)
    local api = anything(symbols)
    return { javaObject = { getAPIv3 = function() return api end } }
end

function Place.townName(key)
    local text = getText and getText(key) or key
    if text == key and key:sub(1, #LABEL_PREFIX) == LABEL_PREFIX then
        text = key:sub(#LABEL_PREFIX + 1):gsub("(%l)(%u)", "%1 %2")
    end
    text = text:gsub("<[bB][rR]>", " "):lower()
    return (text:gsub("(%a)([%w']*)", function(first, rest) return first:upper() .. rest end))
end

function Place.readTowns()
    local found = {}
    if not (getLotDirectories and fileExists and reloadLuaFile) then return found end
    local dirs = getLotDirectories()
    for i = 0, dirs:size() - 1 do
        local dir = dirs:get(i)
        local file = "media/maps/" .. dir .. "/worldmap-annotations.lua"
        if fileExists(file) then
            UI.guard("town names from " .. dir, function()
                local fill = reloadLuaFile(file)
                if type(fill) == "function" then fill(Place.recorder(found)) end
            end)
        end
    end
    for _, town in ipairs(found) do
        local size = (town.scale or USUAL_SCALE) / USUAL_SCALE
        town.name = Place.townName(town.key)
        town.reach, town.near = TOWN_REACH * size, NEAR_LABEL * size
    end
    return found
end

function Place.inTownZone(x, y)
    local world = getWorld and getWorld()
    local grid = world and world:getMetaGrid()
    local zones = grid and grid:getZonesAt(math.floor(x), math.floor(y), 0)
    if not zones then return false end
    for i = 0, zones:size() - 1 do
        local zone = zones:get(i)
        if zone and zone:getType() == "TownZone" then return true end
    end
    return false
end

function Place.nearestTown(x, y, inTown)
    local best, bestD2
    for _, town in ipairs(Place.towns or {}) do
        local dx, dy = town.x - x, town.y - y
        local d2 = dx * dx + dy * dy
        local reach = inTown and town.reach or town.near
        if d2 <= reach * reach and (not bestD2 or d2 < bestD2) then best, bestD2 = town, d2 end
    end
    return best
end

function Place.town(x, y, now)
    if not Place.towns then Place.towns = Place.readTowns() end
    local town = Place.nearestTown(x, y, Place.inTownZone(x, y))
    if town then
        Place.kept = { town = town, x = x, y = y, at = now }
        return town.name
    end
    local kept = Place.kept
    if kept and now - kept.at <= KEEP_MS and math.abs(x - kept.x) + math.abs(y - kept.y) <= KEEP_TILES then return kept.town.name end
    return nil
end

function Place.street(x, y, driving)
    if Roads.state ~= "ready" then return nil end
    local name = Roads.streetAt(x, y, driving and STREET_REACH.drive or STREET_REACH.foot, driving)
    if name and name ~= "" then return name end
    return nil
end

function Place.line(x, y, driving, now)
    local street = Place.street(x, y, driving)
    local town = UI.guard("town names", Place.town, x, y, now)
    if street and town then return street .. ", " .. town end
    return street or town
end

return Place
