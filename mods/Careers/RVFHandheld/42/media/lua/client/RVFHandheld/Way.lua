require "RVFHandheld/Roads"

local H = RVFHandheld
if H.Way then return end

-- The way to a place: RVF UI's own route guide where that mod is on, a plain line along the roads everywhere else
local Way = {}
H.Way = Way

local SLICE_MS, CHECK_MS = 2, 3000
local OFF_THE_LINE, ARRIVED = 60, 15
local goal, path, search, isAsked, checkedAt, isDriving

local guide = nil
if H.modIsOn("RVFUI") then
    require "RVFUI/Route"
    guide = RVFUI and RVFUI.Route
    if guide then H.Roads = RVFUI.Roads end
end
local Roads = H.Roads

function Way.to(x, y, label)
    if guide then
        guide.to(x, y, label)
        return
    end
    goal, path, search = { x = x, y = y, label = label }, nil, nil
    Way.wantRoads()
end

function Way.clear()
    if guide then guide.clear() end
    goal, path, search = nil, nil, nil
end

function Way.goal()
    if guide then return guide.goal end
    return goal
end

function Way.path()
    if guide then return guide.path end
    return path
end

function Way.wantRoads()
    isAsked = true
end

local function slice(step)
    local started = getTimestampMs()
    repeat
        if step() then return true end
    until getTimestampMs() - started >= SLICE_MS
    return false
end

local function awayFromLine(x, y)
    local nearest = math.huge
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        nearest = math.min(nearest, (Roads.closestOnSegment(x, y, a.x, a.y, b.x, b.y)))
    end
    return math.sqrt(nearest)
end

local function follow(player, now)
    local x, y, drives = player:getX(), player:getY(), player:getVehicle() ~= nil
    if search then
        if not slice(function() return search:run(50) ~= "more" end) then return end
        path = search.path or { { x = x, y = y }, { x = goal.x, y = goal.y } }
        search, checkedAt = nil, now
    elseif not path or now - checkedAt >= CHECK_MS then
        checkedAt = now
        if math.max(math.abs(goal.x - x), math.abs(goal.y - y)) <= ARRIVED then
            Way.clear()
        elseif not path or drives ~= isDriving or awayFromLine(x, y) > OFF_THE_LINE then
            isDriving = drives
            search = Roads.newSearch(x, y, goal.x, goal.y, { driving = drives })
        end
    end
end

local function advance()
    if Roads.state == "empty" then
        if isAsked then Roads.begin(Roads.readGame()) end
    elseif Roads.state == "building" then
        slice(function() return Roads.advance(20) end)
    elseif goal then
        local player = H.player()
        if player and not player:isDead() then follow(player, getTimestampMs()) end
    end
end

local LONG, WIDE = 1500, 12
local mainRoads

-- What a road atlas prints: every wide road, and every named one that runs far
function Way.mainRoads()
    local graph = Roads.graph
    if not graph then return {} end
    if mainRoads then return mainRoads end
    local length = {}
    for e, name in ipairs(graph.ename) do length[name] = (length[name] or 0) + graph.elen[e] end
    mainRoads = {}
    for e, name in ipairs(graph.ename) do
        if not graph.erail[e] and (graph.ewidth[e] >= WIDE or name ~= "" and length[name] >= LONG) then
            local a, b = graph.ea[e], graph.eb[e]
            mainRoads[#mainRoads + 1] = { x1 = graph.nx[a], y1 = graph.ny[a], x2 = graph.nx[b], y2 = graph.ny[b], wide = graph.ewidth[e] >= WIDE }
        end
    end
    return mainRoads
end

if not guide then
    Events.OnTick.Add(function() H.guard("find the way on the roads", advance) end)
end
