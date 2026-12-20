require "RVFUI/Core"
require "RVFUI/Float"
require "RVFUI/MapNotes"
require "RVFUI/Roads"

local UI = RVFUI
local Float = UI.Float
local Roads = UI.Roads
local Notes = UI.MapNotes
if UI.Route then return end

local Route = {}
UI.Route = Route

local FILE = "RVFUI_route.txt"
local BUILD_DELAY_MS = 2000
local SLICE_MS = 2
local BUILD_CHUNK, BUILD_CHUNKS = 20, 20
local SEARCH_CHUNK, SEARCH_CHUNKS = 50, 20
local TRACK_MS = 250
local OFF_ROUTE = { foot = 12, drive = 22 }
local OFF_ROUTE_MS = 3000
local ARRIVE = { foot = 6, drive = 12 }
local ARRIVED_MS = 5000
local RETRY_TILES = 80
local WINDOW_BACK, WINDOW_AHEAD, WINDOW_OK = 2, 10, 30
local TRAIL_STEP = { foot = 5, drive = 15 }
local TRAIL_MAX = 1500
local TRAIL_JUMP = 200
local TRAIL_CELL = 16
local LOOP = 1
local SMOOTH = 12
local STEP_MERGE = 14
local SHORT_WALK = 15
local NEAR_STREET = 60
local AHEAD = { foot = 25, drive = 60 }
local PACE_MS = 1000
local NOTES_MS = 1500
local MOVING = 0.4
local WALK = { name = "", width = 0, offRoad = true }
local DANGER_SYMBOLS = { Skull = true, FaceDead = true, Z = true, Radiation = true, Bomb = true, Fire = true }
local DANGER_WORDS = { "danger", "horde", "avoid" }
local TURN_TEXT = {
    straight = "Continue", slight_left = "Keep left", slight_right = "Keep right", left = "Turn left", right = "Turn right",
    sharp_left = "Sharp left", sharp_right = "Sharp right", uturn = "Turn around",
}

Route.TRAIL_MIN = 40
Route.settings = { avoid = true, trail = true }
Route.trail = {}
Route.pace = {}
Route.mode = nil

local function distance(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    return math.sqrt(dx * dx + dy * dy)
end

function Route.measure(path)
    local s = 0
    path[1].s = 0
    for i = 2, #path do
        s = s + distance(path[i - 1].x, path[i - 1].y, path[i].x, path[i].y)
        path[i].s = s
    end
    return s
end

function Route.pointAt(path, s)
    if s <= 0 then return path[1].x, path[1].y end
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        if b.s >= s then
            local span = b.s - a.s
            local t = span > 0 and (s - a.s) / span or 0
            return a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t
        end
    end
    return path[#path].x, path[#path].y
end

function Route.turnAt(path, i)
    local p = path[i]
    local ax, ay = Route.pointAt(path, p.s - SMOOTH)
    local bx, by = Route.pointAt(path, p.s + SMOOTH)
    local ux, uy, vx, vy = p.x - ax, p.y - ay, bx - p.x, by - p.y
    return math.deg(math.atan2(ux * vy - uy * vx, ux * vx + uy * vy))
end

function Route.classify(angle)
    local a = math.abs(angle)
    local side = angle >= 0 and "right" or "left"
    if a < 20 then return "straight" end
    if a < 50 then return "slight_" .. side end
    if a < 120 then return side end
    if a < 160 then return "sharp_" .. side end
    return "uturn"
end

local function sideOf(path, i)
    local a, p, b = path[i - 1], path[i], path[i + 1]
    if not (a and b) then return nil end
    local cross = (p.x - a.x) * (b.y - p.y) - (p.y - a.y) * (b.x - p.x)
    return cross >= 0 and "right" or "left"
end

local function turnStep(path, i, steps)
    local p = path[i]
    local inLeg, outLeg = path[i - 1].leg, p.leg
    local angle = Route.turnAt(path, i)
    local a = math.abs(angle)
    local renamed = outLeg.name ~= "" and outLeg.name ~= inLeg.name
    local junction = (p.exits or 2) >= 3
    if not ((a >= 35 and (junction or renamed)) or (junction and renamed)) then return end
    local step = { kind = "turn", i = i, s = p.s, x = p.x, y = p.y, angle = angle, turn = Route.classify(angle), name = outLeg.name }
    local last = steps[#steps]
    if last and last.kind == "turn" and p.s - last.s < STEP_MERGE then
        if math.abs(last.angle) > a then step.angle, step.turn, step.s, step.x, step.y, step.i = last.angle, last.turn, last.s, last.x, last.y, last.i end
        if step.name == "" then step.name = last.name end
        steps[#steps] = step
    else
        steps[#steps + 1] = step
    end
end

function Route.steps(path)
    local steps = {}
    local total = path[#path].s
    local arrive = { kind = "arrive", i = #path, s = total, x = path[#path].x, y = path[#path].y }
    for i = 2, #path - 1 do
        local p = path[i]
        local inLeg, outLeg = path[i - 1].leg or WALK, p.leg or WALK
        if inLeg.offRoad and not outLeg.offRoad then
            if p.s >= SHORT_WALK then
                steps[#steps + 1] = { kind = "join", i = i, s = p.s, x = p.x, y = p.y, name = outLeg.name }
            end
        elseif outLeg.offRoad and not inLeg.offRoad then
            local side = sideOf(path, i)
            if total - p.s >= SHORT_WALK then
                steps[#steps + 1] = { kind = "leave", i = i, s = p.s, x = p.x, y = p.y, side = side }
            else
                arrive.side = side
            end
        elseif not inLeg.offRoad then
            turnStep(path, i, steps)
        end
    end
    steps[#steps + 1] = arrive
    return steps
end

function Route.phrase(step)
    if step.kind == "arrive" then return step.side and ("Arrive, on your " .. step.side) or "Arrive" end
    if step.kind == "join" then return step.name ~= "" and ("Head to " .. step.name) or "Head to the road" end
    if step.kind == "leave" then return "Leave the road" .. (step.side and (", goal on your " .. step.side) or "") end
    local text = TURN_TEXT[step.turn] or TURN_TEXT.straight
    if step.name ~= "" then text = text .. " onto " .. step.name end
    return text
end

function Route.locate(path, x, y, hint)
    local best, bestS, bestSeg
    local from, to = 1, #path - 1
    if hint then from, to = math.max(1, hint - WINDOW_BACK), math.min(#path - 1, hint + WINDOW_AHEAD) end
    for pass = 1, 2 do
        for i = from, to do
            local a, b = path[i], path[i + 1]
            local d2, t = Roads.closestOnSegment(x, y, a.x, a.y, b.x, b.y)
            if not best or d2 < best then best, bestS, bestSeg = d2, a.s + (b.s - a.s) * t, i end
        end
        if not hint or (best and best <= WINDOW_OK * WINDOW_OK) or pass == 2 then break end
        best, from, to = nil, 1, #path - 1
    end
    return { seg = bestSeg or 1, s = bestS or 0, off = math.sqrt(best or 0) }
end

function Route.straight(x, y, gx, gy)
    return { { x = x, y = y, leg = WALK }, { x = gx, y = gy, leg = WALK } }
end

function Route.noteTrail(x, y, driving)
    local trail = Route.trail
    local last = trail[#trail]
    if last then
        local d = distance(last.x, last.y, x, y)
        if d > TRAIL_JUMP then
            Route.trail = { { x = x, y = y } }
            return
        end
        if d < TRAIL_STEP[driving and "drive" or "foot"] then return end
    end
    trail[#trail + 1] = { x = x, y = y }
    if #trail > TRAIL_MAX then table.remove(trail, 1) end
end

function Route.trailLength(trail)
    local length = 0
    for i = 2, #trail do length = length + distance(trail[i - 1].x, trail[i - 1].y, trail[i].x, trail[i].y) end
    return length
end

local function trailGrid(trail)
    local grid = {}
    for j = 1, #trail - 1 do
        local a, b = trail[j], trail[j + 1]
        for cx = math.floor((math.min(a.x, b.x) - LOOP) / TRAIL_CELL), math.floor((math.max(a.x, b.x) + LOOP) / TRAIL_CELL) do
            for cy = math.floor((math.min(a.y, b.y) - LOOP) / TRAIL_CELL), math.floor((math.max(a.y, b.y) + LOOP) / TRAIL_CELL) do
                local key = cx * 100003 + cy
                local cell = grid[key]
                if not cell then cell = {}; grid[key] = cell end
                cell[#cell + 1] = j
            end
        end
    end
    return grid
end

function Route.trailBack(trail, x, y)
    if #trail < 2 then return nil end
    local grid = trailGrid(trail)
    local path = { { x = x, y = y, leg = WALK } }
    local i = #trail
    while i >= 1 do
        local p = trail[i]
        path[#path + 1] = { x = p.x, y = p.y, leg = WALK }
        local cell = grid[math.floor(p.x / TRAIL_CELL) * 100003 + math.floor(p.y / TRAIL_CELL)]
        local jump, jx, jy
        for k = 1, cell and #cell or 0 do
            local j = cell[k]
            if j < i - 2 and (not jump or j < jump) then
                local a, b = trail[j], trail[j + 1]
                local d2, _, qx, qy = Roads.closestOnSegment(p.x, p.y, a.x, a.y, b.x, b.y)
                if d2 <= LOOP * LOOP then jump, jx, jy = j, qx, qy end
            end
        end
        if jump then
            path[#path + 1] = { x = jx, y = jy, leg = WALK }
            i = jump
        else
            i = i - 1
        end
    end
    return path
end

function Route.isDanger(note)
    if note.symbolId and DANGER_SYMBOLS[note.symbolId] then return true end
    if not note.text then return false end
    for _, word in ipairs(DANGER_WORDS) do
        if note.lower:find(word, 1, true) then return true end
    end
    return false
end

function Route.notes(player)
    local now = getTimestampMs()
    local cache = Route.noteCache
    if not cache or now - cache.at >= NOTES_MS or now < cache.at then
        cache = { at = now, list = UI.guard("map notes on routes and the compass", Notes.collect, player) or {} }
        Route.noteCache = cache
    end
    local px, py = player:getX(), player:getY()
    for _, n in ipairs(cache.list) do
        local dx, dy = n.x - px, n.y - py
        n.distance = math.sqrt(dx * dx + dy * dy)
        n.heading = Notes.direction(dx, dy)
    end
    return cache.list
end

function Route.dangerNotes(player)
    local out = {}
    for _, note in ipairs(Route.notes(player)) do
        if Route.isDanger(note) then out[#out + 1] = { x = note.x, y = note.y } end
    end
    return out
end

function Route.nearestNote(player)
    local best
    for _, note in ipairs(Route.notes(player)) do
        if not best or note.distance < best.distance then best = note end
    end
    return best
end

function Route.vehicleName(vehicle)
    if ISVehicleMenu and ISVehicleMenu.getVehicleDisplayName then
        local ok, name = pcall(ISVehicleMenu.getVehicleDisplayName, vehicle)
        if ok and name and name ~= "" then return name end
    end
    return "Vehicle"
end

function Route.noteVehicle(player)
    local vehicle = player:getVehicle()
    if vehicle then
        Route.lastVehicle = vehicle
        if Route.pin then
            Route.pin = nil
            Route.save()
        end
    elseif Route.lastVehicle then
        local left = Route.lastVehicle
        Route.lastVehicle = nil
        Route.pin = { x = left:getX(), y = left:getY(), name = Route.vehicleName(left) }
        Route.trail = {}
        Route.save()
    end
end

function Route.notePace(x, y, hours, driving, now)
    local last = Route.paceAt
    Route.paceAt = { x = x, y = y, hours = hours, now = now }
    if not last or hours <= last.hours or now <= last.now then return end
    local moved = distance(last.x, last.y, x, y)
    if moved / (now - last.now) * 1000 < MOVING or moved > TRAIL_JUMP then return end
    local pace = moved / (hours - last.hours)
    local key = driving and "drive" or "foot"
    Route.pace[key] = Route.pace[key] and (Route.pace[key] * 0.8 + pace * 0.2) or pace
end

function Route.minutes(tiles, driving)
    local pace = Route.pace[driving and "drive" or "foot"]
    if not pace or pace <= 0 then return nil end
    return tiles / pace * getGameTime():getMinutesPerDay() / 24
end

function Route.minutesText(minutes)
    if not minutes then return nil end
    if minutes < 1 then return "under a minute of play" end
    if minutes < 90 then return "about " .. math.floor(minutes + 0.5) .. " min of play" end
    return string.format("about %.1f h of play", minutes / 60)
end

function Route.worldId()
    local world = getWorld and getWorld()
    return world and tostring(world:getWorld()) or ""
end

local function clean(text)
    return (tostring(text or ""):gsub("[\r\n]", " "))
end

function Route.encode()
    local s, goal, pin = Route.settings, Route.goal, Route.pin
    local lines = { "world=" .. Route.worldId(), "avoid=" .. (s.avoid and "1" or "0"), "trail=" .. (s.trail and "1" or "0") }
    if goal and goal.kind ~= "trail" then
        lines[#lines + 1] = "goal=" .. math.floor(goal.x) .. "," .. math.floor(goal.y) .. "," .. goal.kind .. "," .. clean(goal.label)
    end
    if pin then lines[#lines + 1] = "pin=" .. math.floor(pin.x) .. "," .. math.floor(pin.y) .. "," .. clean(pin.name) end
    return lines
end

function Route.decode(lines, world)
    local kv = Float.pairsOf(lines)
    local out = { settings = { avoid = kv.avoid ~= "0", trail = kv.trail ~= "0" } }
    if kv.world ~= world then return out end
    local gx, gy, kind, label = (kv.goal or ""):match("^(%-?%d+),(%-?%d+),(%a+),(.*)$")
    if gx then out.goal = { x = tonumber(gx), y = tonumber(gy), kind = kind, label = label } end
    local px, py, name = (kv.pin or ""):match("^(%-?%d+),(%-?%d+),(.*)$")
    if px then out.pin = { x = tonumber(px), y = tonumber(py), name = name } end
    return out
end

function Route.save() Float.writeLines(FILE, Route.encode()) end

function Route.load()
    local lines = Float.readLines(FILE)
    if not lines then return end
    local saved = Route.decode(lines, Route.worldId())
    Route.settings, Route.pin = saved.settings, saved.pin
    if saved.goal then
        Route.goal = saved.goal
        Route.plan()
    end
end

function Route.adopt(path, mode)
    Route.path, Route.mode = path, mode
    Route.total = Route.measure(path)
    if mode == "road" then
        Route.stepList = Route.steps(path)
    else
        Route.stepList = { { kind = "arrive", i = #path, s = Route.total, x = path[#path].x, y = path[#path].y } }
    end
    Route.progress = { seg = 1, s = 0, off = 0 }
end

function Route.plan(keepShown)
    local player, goal = UI.player(), Route.goal
    if not player or not goal then return end
    local x, y = player:getX(), player:getY()
    local driving = player:getVehicle() ~= nil
    Route.search, Route.offSince, Route.wantSearch = nil, nil, nil
    Route.plannedAt = { x = x, y = y, driving = driving }
    if not (keepShown and Route.path) then Route.adopt(Route.straight(x, y, goal.x, goal.y), "straight") end
    if Roads.state == "ready" then
        Route.search = Roads.newSearch(x, y, goal.x, goal.y, { driving = driving, avoid = Route.settings.avoid and Route.dangerNotes(player) or nil })
    elseif Roads.state ~= "none" then
        Route.wantSearch = true
    end
end

function Route.to(x, y, label, kind)
    Route.goal = { x = x, y = y, label = clean(label), kind = kind or "point" }
    Route.arrived = nil
    Route.plan()
    Route.save()
end

function Route.back()
    local player = UI.player()
    if not player then return false end
    local path = Route.trailBack(Route.trail, player:getX(), player:getY())
    if not path then return false end
    local last = path[#path]
    Route.goal = { x = last.x, y = last.y, label = Route.pin and "where you got out" or "where your trail starts", kind = "trail" }
    Route.search, Route.wantSearch, Route.offSince, Route.arrived = nil, nil, nil, nil
    Route.adopt(path, "trail")
    return true
end

function Route.clear()
    local goal = Route.goal
    if goal and goal.kind == "trail" and Route.path and Route.progress then
        local remaining = Route.total - Route.progress.s
        local kept, length = {}, 0
        for i, p in ipairs(Route.trail) do
            if i > 1 then length = length + distance(Route.trail[i - 1].x, Route.trail[i - 1].y, p.x, p.y) end
            if length > remaining then break end
            kept[#kept + 1] = p
        end
        Route.trail = kept
    end
    Route.goal, Route.path, Route.stepList, Route.search, Route.wantSearch, Route.mode = nil, nil, nil, nil, nil, nil
    Route.save()
end

function Route.arrive(now)
    local goal = Route.goal
    Route.arrived = { at = now, label = goal.label }
    if goal.kind == "trail" then Route.trail = {} end
    Route.goal, Route.path, Route.stepList, Route.search, Route.wantSearch, Route.mode = nil, nil, nil, nil, nil, nil
    Route.save()
end

function Route.justArrived(now)
    local a = Route.arrived
    if a and now - a.at <= ARRIVED_MS then return a end
    Route.arrived = nil
    return nil
end

function Route.track(player, now)
    local x, y = player:getX(), player:getY()
    local driving = player:getVehicle() ~= nil
    Route.driving = driving
    Route.noteVehicle(player)
    local goal = Route.goal
    if not (goal and goal.kind == "trail") then Route.noteTrail(x, y, driving) end
    if now - (Route.pacedAt or 0) >= PACE_MS then
        Route.pacedAt = now
        Route.notePace(x, y, getGameTime():getWorldAgeHours(), driving, now)
    end
    if not goal then return end
    if not Route.path then
        Route.plan()
        return
    end
    local key = driving and "drive" or "foot"
    if distance(x, y, goal.x, goal.y) <= ARRIVE[key] then
        Route.arrive(now)
        return
    end
    local planned = Route.plannedAt
    if Route.mode == "straight" then
        Route.adopt(Route.straight(x, y, goal.x, goal.y), "straight")
        local moved = planned and (driving ~= planned.driving or distance(x, y, planned.x, planned.y) > RETRY_TILES)
        if moved and Roads.state == "ready" and not Route.search then Route.plan(true) end
        return
    end
    Route.progress = Route.locate(Route.path, x, y, Route.progress.seg)
    if Route.mode ~= "road" or Route.search then return end
    if planned and driving ~= planned.driving then
        Route.plan(true)
    elseif Route.progress.off > OFF_ROUTE[key] then
        Route.offSince = Route.offSince or now
        if now - Route.offSince >= OFF_ROUTE_MS then Route.plan(true) end
    else
        Route.offSince = nil
    end
end

function Route.loadRoads()
    local started = getTimestampMs()
    local ok, streets = pcall(Roads.readGame)
    if not ok then
        UI.log("roads: the game's street lines could not be read (" .. tostring(streets) .. ")")
        streets = nil
    end
    Roads.begin(streets)
    Route.buildCost = { readMs = getTimestampMs() - started, ms = 0, frames = 0 }
    if Roads.state == "none" then UI.log("roads: this map has no street lines, so routes point straight at the goal") end
end

local function slices(chunks, step)
    local started = getTimestampMs()
    for _ = 1, chunks do
        if step() then return true end
        if getTimestampMs() - started >= SLICE_MS then break end
    end
    return false
end

function Route.buildRoads()
    local cost = Route.buildCost
    local started = getTimestampMs()
    local done = slices(BUILD_CHUNKS, function() return Roads.advance(BUILD_CHUNK) end)
    cost.ms, cost.frames = cost.ms + getTimestampMs() - started, cost.frames + 1
    if not done then return end
    local g = Roads.graph
    UI.log("roads: " .. #g.nx .. " junction points and " .. #g.ea .. " links ready for routes (streets read in " .. cost.readMs ..
        " ms, net built in " .. cost.ms .. " ms over " .. cost.frames .. " frames)")
end

function Route.runSearch()
    local search = Route.search
    if not slices(SEARCH_CHUNKS, function() return search:run(SEARCH_CHUNK) ~= "more" end) then return end
    Route.search = nil
    if search.path then
        Route.adopt(search.path, "road")
    elseif Route.goal and Route.mode ~= "straight" then
        Route.adopt(Route.straight(search.sx, search.sy, Route.goal.x, Route.goal.y), "straight")
    end
end

function Route.advance(now)
    if Roads.state == "empty" then
        if Route.startAt and now >= Route.startAt then Route.loadRoads() end
    elseif Roads.state == "building" then
        Route.buildRoads()
    end
    if Route.wantSearch and (Roads.state == "ready" or Roads.state == "none") then Route.plan(true) end
    if Route.search then Route.runSearch() end
    local player = UI.player()
    if player and not player:isDead() and now - (Route.trackedAt or 0) >= TRACK_MS then
        Route.trackedAt = now
        Route.track(player, now)
    end
end

function Route.pump(now)
    if now == Route.pumpedAt or UI.stopped.routes then return end
    Route.pumpedAt = now
    UI.guard("routes", Route.advance, now)
    if UI.stopped.routes then
        Route.goal, Route.path, Route.stepList, Route.search, Route.wantSearch, Route.mode = nil, nil, nil, nil, nil, nil
    end
end

function Route.guidance()
    local goal, path = Route.goal, Route.path
    if not goal or not path then return nil end
    local s = Route.progress.s
    local g = { label = goal.label, kind = goal.kind, mode = Route.mode, remaining = math.max(0, Route.total - s),
        searching = Route.search ~= nil or Route.wantSearch == true, building = Roads.state == "building" or Roads.state == "empty" }
    for _, step in ipairs(Route.stepList) do
        if step.kind == "arrive" or step.s > s + 1 then
            if not g.step then
                g.step, g.distance = step, math.max(0, step.s - s)
            else
                g.after = step
                break
            end
        end
    end
    g.minutes = Route.minutes(g.remaining, Route.driving)
    g.aheadX, g.aheadY = Route.pointAt(path, s + AHEAD[Route.driving and "drive" or "foot"])
    return g
end

function Route.lines(g, x, y)
    local far = Notes.distanceText(g.remaining)
    local eta = Route.minutesText(g.minutes)
    local tail = far .. " to go" .. (eta and (", " .. eta) or "")
    if g.mode == "trail" then return "Back the way you came", far .. " to " .. g.label .. (eta and (", " .. eta) or "") end
    if g.mode == "straight" then
        local goal = Route.goal
        local head = far .. " " .. Notes.direction(goal.x - x, goal.y - y) .. (g.label ~= "" and (" to " .. g.label) or "")
        if g.searching or g.building then return head, "Finding the road route" end
        return head, "No road route from here, so this points straight at it" .. (eta and (", " .. eta) or "")
    end
    local first = Notes.distanceText(g.distance) .. "  " .. Route.phrase(g.step)
    if g.step.kind == "arrive" then return first, (g.label ~= "" and (g.label .. ", ") or "") .. (eta or "nearly there") end
    local phrase = g.after and Route.phrase(g.after) or nil
    local second = phrase and ("then " .. phrase:sub(1, 1):lower() .. phrase:sub(2) .. "   ") or ""
    return first, second .. tail
end

function Route.hereLabel(x, y)
    local street = Roads.streetAt(x, y, 15)
    if street and street ~= "" then return street end
    if Notes.gridShown() then return "grid " .. Notes.gridRef(x, y) end
    street = Roads.streetAt(x, y, NEAR_STREET)
    if street and street ~= "" then return "near " .. street end
    return "the picked spot"
end

function Route.fillMenu(menu, player, wx, wy)
    local x, y = player:getX(), player:getY()
    if wx then
        local label = Route.hereLabel(wx, wy)
        menu:addOption("Route here (" .. label .. ")", nil, function() Route.to(wx, wy, label, "point") end)
    end
    local pin = Route.pin
    if pin then
        local text = "Route to my vehicle (" .. pin.name .. ", " .. Notes.distanceText(distance(x, y, pin.x, pin.y)) .. ")"
        menu:addOption(text, nil, function() Route.to(pin.x, pin.y, pin.name, "vehicle") end)
    end
    local note = Route.nearestNote(player)
    if note then
        local name = note.label ~= "" and note.label or "note"
        menu:addOption("Route to the nearest note (" .. name .. ", " .. Notes.distanceText(note.distance) .. ")", nil,
            function() Route.to(note.x, note.y, name, "note") end)
    end
    local walked = Route.trailLength(Route.trail)
    if walked >= Route.TRAIL_MIN and not (Route.goal and Route.goal.kind == "trail") then
        menu:addOption("Back the way I came (" .. Notes.distanceText(walked) .. ")", nil, function() Route.back() end)
    end
    if Route.goal then menu:addOption("Clear the route", nil, function() Route.clear() end) end
    local s = Route.settings
    menu:addOption(Float.toggleLabel(s.avoid, "Routes steer around danger notes"), nil, function()
        s.avoid = not s.avoid
        Route.save()
        if Route.goal and Route.mode == "road" then Route.plan(true) end
    end)
    menu:addOption(Float.toggleLabel(s.trail, "Show my trail on the maps"), nil, function()
        s.trail = not s.trail
        Route.save()
    end)
end

Events.OnGameStart.Add(function()
    Route.startAt = getTimestampMs() + BUILD_DELAY_MS
    Route.load()
end)
Events.OnTick.Add(function() Route.pump(getTimestampMs()) end)

return Route
