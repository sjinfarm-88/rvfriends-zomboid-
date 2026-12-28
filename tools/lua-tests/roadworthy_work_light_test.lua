local G = dofile("tools/lua-tests/game.lua")

local ms, power, burning, lamps, squares, player = 0, true, {}, {}, {}, { x = 100, y = 100 }
function require() end
function getTimestampMs() return ms end
function player:getX() return self.x end
function player:getY() return self.y end
function player:getZ() return 0 end
function getPlayer() return player end
IsoLightSource = { new = function(x, y, _, red, green, blue, radius) return { at = x .. "," .. y, radius = radius, warm = red <= 0.5 and red > green and green > blue,
    isInBounds = function() return math.abs(x - player.x) < 60 end } end }

local function pile(type) return { getItem = function() return { getFullType = function() return type end } end,
    getWorldPosX = function() return 104.3 end, getWorldPosY = function() return 100.6 end } end
function G.cell:getGridSquare(x, y)
    if math.abs(x - player.x) > 60 then return nil end
    return { getWorldObjects = function()
        local here = squares[x .. "," .. y] or {}
        return { size = function() return #here end, get = function(_, i) return here[i + 1] end }
    end }
end
local function count()
    for at in pairs(lamps) do lamps[at] = nil end
    for lamp in pairs(burning) do lamps[lamp.at] = (lamps[lamp.at] or 0) + 1 end
end
function G.cell:addLamppost(lamp) burning[lamp] = true count() end
function G.cell:removeLamppost(lamp) burning[lamp] = nil count() end

function G.cell:getLamppostPositions() return { contains = function(_, lamp) return burning[lamp] == true end } end
local placed = {}
function RVFRW_placeLamp(_, x, y, rise) placed[#placed + 1] = string.format("%.2f %.2f %.2f", x, y, rise) end

local ahead = { 0, -1 }
RVFRW = { Hoist = { facing = function() return ahead[1], ahead[2] end }, Cold = { outletAt = function() return power and {} or nil end } }
dofile("mods/Vehicles/RVFRoadworthy/42/media/lua/client/RVFRoadworthy_WorkLight.lua")

local function later()
    for _ = 1, 61 do G.fire("OnTick") end
    ms = ms + 1100
    G.fire("OnTick")
end

squares["104,100"] = { pile("Base.Wrench"), pile("RVFRoadworthy.WorkLight") }
later()
G.same(lamps["104,100"], 2, "both heads of a work light on the ground shine")
G.same(table.concat(placed, ", "), "0.17 0.65 1.20, 0.43 0.65 1.20", "each from its own glass, not from the ceiling")
local first = next(burning)
G.check(first.warm and first.radius == 14, "and warm, though the game doubles the colour")
later()
G.check(#placed == 2 and burning[first], "and are lit only once")
power = false
later()
G.same(lamps["104,100"], nil, "without power it goes out")
power = true
later()
G.same(lamps["104,100"] ~= nil, true, "power back, light back")
squares["104,100"] = {}
later()
G.same(lamps["104,100"], nil, "picked up, it goes dark")
squares["101,100"] = { pile("RVFRoadworthy.WorkLight") }
later()
player.x = 130
later()
G.check(lamps["101,100"] ~= nil, "from further off it still shines")
burning[next(burning)] = nil
count()
later()
G.check(lamps["101,100"] == 2, "a lamp the game dropped comes back")
player.x = 190
later()
G.same(lamps["101,100"], nil, "far away nothing stays lit")
player.x = 140
later()
G.check(lamps["101,100"] ~= nil, "on the way back it is seen from afar")
G.finish()
