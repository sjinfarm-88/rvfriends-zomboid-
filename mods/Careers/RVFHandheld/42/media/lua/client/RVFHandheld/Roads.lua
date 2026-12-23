require "RVFHandheld/State"

local UI = RVFHandheld
if UI.Roads then return end

local Roads = {}
UI.Roads = Roads

local MERGE = 1.5
local SNAP_MIN = 12
local CELL = 96
local WIDE_BONUS = 3
local DANGER_RADIUS = 60
local DANGER_COST = 3
local REACH = 160
local RAIL_NAMES = { "railroad", "branch line" }

Roads.state = "empty"
Roads.graph = nil

local function cellOf(v) return math.floor(v / CELL) end

local function gridAdd(grid, cx, cy, value)
    local col = grid[cx]
    if not col then col = {}; grid[cx] = col end
    local cell = col[cy]
    if not cell then cell = {}; col[cy] = cell end
    cell[#cell + 1] = value
end

local function gridBox(grid, x1, y1, x2, y2, pad, value)
    for cx = cellOf(math.min(x1, x2) - pad), cellOf(math.max(x1, x2) + pad) do
        for cy = cellOf(math.min(y1, y2) - pad), cellOf(math.max(y1, y2) + pad) do
            gridAdd(grid, cx, cy, value)
        end
    end
end

local function closestOnSegment(px, py, x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and ((px - x1) * dx + (py - y1) * dy) / len2 or 0
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local qx, qy = x1 + dx * t, y1 + dy * t
    local ex, ey = px - qx, py - qy
    return ex * ex + ey * ey, t, qx, qy
end
Roads.closestOnSegment = closestOnSegment

local function crossing(ax, ay, bx, by, cx, cy, dx, dy)
    local rx, ry, sx, sy = bx - ax, by - ay, dx - cx, dy - cy
    local denom = rx * sy - ry * sx
    if denom == 0 then return nil end
    local t = ((cx - ax) * sy - (cy - ay) * sx) / denom
    local u = ((cx - ax) * ry - (cy - ay) * rx) / denom
    if t < 0 or t > 1 or u < 0 or u > 1 then return nil end
    return t, u
end

local function newJob(streets)
    local job = { streets = streets, phase = "segments", at = 1, seg = { x1 = {}, y1 = {}, x2 = {}, y2 = {}, street = {}, cuts = {} },
        grid = {}, connectors = {}, stamp = {}, pass = 0, ends = {} }
    local seg = job.seg
    for s, street in ipairs(streets) do
        local pts = street.points
        street.rail = Roads.isRail(street.name)
        for i = 1, #pts - 3, 2 do
            local n = #seg.x1 + 1
            seg.x1[n], seg.y1[n], seg.x2[n], seg.y2[n], seg.street[n] = pts[i], pts[i + 1], pts[i + 2], pts[i + 3], s
            seg.cuts[n] = { 0, 1 }
            gridBox(job.grid, pts[i], pts[i + 1], pts[i + 2], pts[i + 3], 0, n)
        end
        if #pts >= 4 then
            job.ends[#job.ends + 1] = { street = s, x = pts[1], y = pts[2] }
            job.ends[#job.ends + 1] = { street = s, x = pts[#pts - 1], y = pts[#pts] }
        end
    end
    return job
end

local function eachNear(job, x1, y1, x2, y2, pad, fn)
    job.pass = job.pass + 1
    local stamp, pass = job.stamp, job.pass
    for cx = cellOf(math.min(x1, x2) - pad), cellOf(math.max(x1, x2) + pad) do
        local col = job.grid[cx]
        if col then
            for cy = cellOf(math.min(y1, y2) - pad), cellOf(math.max(y1, y2) + pad) do
                local cell = col[cy]
                if cell then
                    for i = 1, #cell do
                        local other = cell[i]
                        if stamp[other] ~= pass then
                            stamp[other] = pass
                            fn(other)
                        end
                    end
                end
            end
        end
    end
end

local function crossSegment(job, i)
    local seg = job.seg
    local ax, ay, bx, by = seg.x1[i], seg.y1[i], seg.x2[i], seg.y2[i]
    eachNear(job, ax, ay, bx, by, 0, function(j)
        if j <= i or seg.street[j] == seg.street[i] then return end
        local t, u = crossing(ax, ay, bx, by, seg.x1[j], seg.y1[j], seg.x2[j], seg.y2[j])
        if t then
            local ci, cj = seg.cuts[i], seg.cuts[j]
            ci[#ci + 1], cj[#cj + 1] = t, u
        end
    end)
end

local function snapEnd(job, n)
    local seg, streets = job.seg, job.streets
    local e = job.ends[n]
    local own = streets[e.street].width or 6
    local best
    local reach = math.max(SNAP_MIN, own / 2 + 9)
    eachNear(job, e.x, e.y, e.x, e.y, reach, function(j)
        if seg.street[j] == e.street then return end
        local limit = math.max(SNAP_MIN, (own + (streets[seg.street[j]].width or 6)) / 2)
        local d2, t, qx, qy = closestOnSegment(e.x, e.y, seg.x1[j], seg.y1[j], seg.x2[j], seg.y2[j])
        if d2 <= limit * limit and (not best or d2 < best.d2) then best = { d2 = d2, t = t, x = qx, y = qy, seg = j } end
    end)
    if not best then return end
    local cuts = seg.cuts[best.seg]
    cuts[#cuts + 1] = best.t
    if best.d2 > MERGE * MERGE then
        job.connectors[#job.connectors + 1] = { x1 = e.x, y1 = e.y, x2 = best.x, y2 = best.y, street = e.street }
    end
end

function Roads.isRail(name)
    local lower = (name or ""):lower()
    for _, word in ipairs(RAIL_NAMES) do
        if lower:find(word, 1, true) then return true end
    end
    return false
end

local function newGraph()
    return { nx = {}, ny = {}, links = {}, ea = {}, eb = {}, elen = {}, ewidth = {}, ename = {}, erail = {}, component = {},
        grid = {}, nodeGrid = {}, main = 0, maxWidth = 1, length = 0, mainLength = 0 }
end

local function nodeAt(g, x, y)
    local hx, hy = math.floor(x / MERGE), math.floor(y / MERGE)
    for cx = hx - 1, hx + 1 do
        local col = g.nodeGrid[cx]
        if col then
            for cy = hy - 1, hy + 1 do
                local cell = col[cy]
                if cell then
                    for i = 1, #cell do
                        local n = cell[i]
                        local dx, dy = g.nx[n] - x, g.ny[n] - y
                        if dx * dx + dy * dy <= MERGE * MERGE then return n end
                    end
                end
            end
        end
    end
    local n = #g.nx + 1
    g.nx[n], g.ny[n], g.links[n] = x, y, {}
    gridAdd(g.nodeGrid, hx, hy, n)
    return n
end

local function addEdge(g, a, b, street)
    if a == b then return end
    local dx, dy = g.nx[b] - g.nx[a], g.ny[b] - g.ny[a]
    local e = #g.ea + 1
    g.ea[e], g.eb[e] = a, b
    g.elen[e] = math.sqrt(dx * dx + dy * dy)
    g.ewidth[e] = math.max(1, street.width or 6)
    g.ename[e] = street.name or ""
    g.erail[e] = street.rail or nil
    g.length = g.length + g.elen[e]
    if g.ewidth[e] > g.maxWidth and not street.rail then g.maxWidth = g.ewidth[e] end
    local la, lb = g.links[a], g.links[b]
    la[#la + 1], lb[#lb + 1] = e, e
    gridBox(g.grid, g.nx[a], g.ny[a], g.nx[b], g.ny[b], 0, e)
end

local function edgesOfSegment(job, g, i)
    local seg = job.seg
    local cuts = seg.cuts[i]
    table.sort(cuts)
    local x1, y1, dx, dy = seg.x1[i], seg.y1[i], seg.x2[i] - seg.x1[i], seg.y2[i] - seg.y1[i]
    local street = job.streets[seg.street[i]]
    local last
    for c = 1, #cuts do
        local node = nodeAt(g, x1 + dx * cuts[c], y1 + dy * cuts[c])
        if last then addEdge(g, last, node, street) end
        last = node
    end
end

local function labelFrom(g, start, id)
    local queue, head, length = { start }, 1, 0
    g.component[start] = id
    while head <= #queue do
        local n = queue[head]
        head = head + 1
        for _, e in ipairs(g.links[n]) do
            local other = g.ea[e] == n and g.eb[e] or g.ea[e]
            length = length + g.elen[e] / 2
            if not g.component[other] then
                g.component[other] = id
                queue[#queue + 1] = other
            end
        end
    end
    return length
end

local PHASES = {
    segments = function(job) return "crossings", 1 end,
    crossings = function(job, i)
        if i > #job.seg.x1 then return "snaps", 1 end
        crossSegment(job, i)
    end,
    snaps = function(job, i)
        if i > #job.ends then
            job.graph = newGraph()
            return "edges", 1
        end
        snapEnd(job, i)
    end,
    edges = function(job, i)
        if i > #job.seg.x1 then return "connectors", 1 end
        edgesOfSegment(job, job.graph, i)
    end,
    connectors = function(job, i)
        local c = job.connectors[i]
        if not c then return "components", 1 end
        addEdge(job.graph, nodeAt(job.graph, c.x1, c.y1), nodeAt(job.graph, c.x2, c.y2), job.streets[c.street])
    end,
    components = function(job, i)
        local g = job.graph
        if i > #g.nx then return "done", 1 end
        if not g.component[i] then
            local length = labelFrom(g, i, i)
            if length > g.mainLength then g.main, g.mainLength = i, length end
        end
    end,
}

function Roads.begin(streets)
    Roads.graph = nil
    if not streets or #streets == 0 then
        Roads.state, Roads.job = "none", nil
        return
    end
    Roads.state, Roads.job = "building", newJob(streets)
end

function Roads.advance(budget)
    local job = Roads.job
    if not job then return true end
    for _ = 1, budget do
        local nextPhase, at = PHASES[job.phase](job, job.at)
        if nextPhase == "done" then
            Roads.graph, Roads.job, Roads.state = job.graph, nil, "ready"
            job.graph.nodeGrid = nil
            return true
        elseif nextPhase then
            job.phase, job.at = nextPhase, at
        else
            job.at = job.at + 1
        end
    end
    return false
end

function Roads.build(streets)
    Roads.begin(streets)
    while not Roads.advance(1000) do end
    return Roads.graph
end

function Roads.readGame()
    if not (UIWorldMap and getLotDirectories and fileExists) then return {} end
    local api = UIWorldMap.new({}):getAPIv3()
    local streetsAPI = api:getStreetsAPI()
    local editor = streetsAPI:getEditorAPI()
    local streets = {}
    local dirs = getLotDirectories()
    for d = 0, dirs:size() - 1 do
        local file = "media/maps/" .. dirs:get(d) .. "/streets.xml"
        if fileExists(file) then
            streetsAPI:addStreetData(file)
            editor:setStreetData(file)
            for s = 0, editor:getStreetCount() - 1 do
                local street = editor:getStreetByIndex(s)
                local points = {}
                for p = 0, street:getNumPoints() - 1 do
                    points[#points + 1] = street:getPointX(p)
                    points[#points + 1] = street:getPointY(p)
                end
                streets[#streets + 1] = { name = street:getTranslatedText() or "", width = street:getWidth(), points = points }
            end
        end
    end
    editor:setStreetData("")
    streetsAPI:clearStreetData()
    return streets
end

function Roads.nearest(x, y, reach, component, noRail)
    local g = Roads.graph
    if not g then return nil end
    reach = reach or REACH
    local best
    for cx = cellOf(x - reach), cellOf(x + reach) do
        local col = g.grid[cx]
        if col then
            for cy = cellOf(y - reach), cellOf(y + reach) do
                local cell = col[cy]
                if cell then
                    for i = 1, #cell do
                        local e = cell[i]
                        local a, b = g.ea[e], g.eb[e]
                        if (not component or g.component[a] == component) and not (noRail and g.erail[e]) then
                            local d2, t, qx, qy = closestOnSegment(x, y, g.nx[a], g.ny[a], g.nx[b], g.ny[b])
                            if d2 <= reach * reach and (not best or d2 < best.d2) then
                                best = { d2 = d2, t = t, x = qx, y = qy, edge = e, component = g.component[a] }
                            end
                        end
                    end
                end
            end
        end
    end
    if best then best.dist = math.sqrt(best.d2) end
    return best
end

function Roads.streetAt(x, y, reach, noRail)
    local hit = Roads.nearest(x, y, reach or 12, nil, noRail)
    return hit and Roads.graph.ename[hit.edge] or nil
end

local function heapPush(heap, key, value)
    local n = #heap.key + 1
    local keys, values = heap.key, heap.value
    while n > 1 do
        local parent = math.floor(n / 2)
        if keys[parent] <= key then break end
        keys[n], values[n] = keys[parent], values[parent]
        n = parent
    end
    keys[n], values[n] = key, value
end

local function heapPop(heap)
    local keys, values = heap.key, heap.value
    local size = #keys
    local topKey, topValue = keys[1], values[1]
    local key, value = keys[size], values[size]
    keys[size], values[size] = nil, nil
    size = size - 1
    if size > 0 then
        local n = 1
        while true do
            local child = n * 2
            if child > size then break end
            if child < size and keys[child + 1] < keys[child] then child = child + 1 end
            if keys[child] >= key then break end
            keys[n], values[n] = keys[child], values[child]
            n = child
        end
        keys[n], values[n] = key, value
    end
    return topKey, topValue
end

local function dangerCosts(g, danger)
    local costs = {}
    for _, d in ipairs(danger or {}) do
        for cx = cellOf(d.x - DANGER_RADIUS), cellOf(d.x + DANGER_RADIUS) do
            local col = g.grid[cx]
            for cy = cellOf(d.y - DANGER_RADIUS), cellOf(d.y + DANGER_RADIUS) do
                local cell = col and col[cy]
                for i = 1, cell and #cell or 0 do
                    local e = cell[i]
                    local a, b = g.ea[e], g.eb[e]
                    local d2 = closestOnSegment(d.x, d.y, g.nx[a], g.ny[a], g.nx[b], g.ny[b])
                    if d2 < DANGER_RADIUS * DANGER_RADIUS then
                        local factor = 1 + DANGER_COST * (1 - math.sqrt(d2) / DANGER_RADIUS)
                        if factor > (costs[e] or 1) then costs[e] = factor end
                    end
                end
            end
        end
    end
    return costs
end

local Search = {}
Search.__index = Search

function Search:cost(e)
    local g = self.g
    if not self.driving then return g.elen[e] * (self.danger[e] or 1) end
    if g.erail[e] then return math.huge end
    return g.elen[e] * (1 + WIDE_BONUS / g.ewidth[e]) * (self.danger[e] or 1)
end

function Search:estimate(n)
    local dx, dy = self.g.nx[n] - self.goal.x, self.g.ny[n] - self.goal.y
    return math.sqrt(dx * dx + dy * dy) * self.minFactor
end

function Search:seed(n, cost)
    if cost < (self.best[n] or math.huge) then
        self.best[n] = cost
        self.from[n] = nil
        heapPush(self.heap, cost + self:estimate(n), n)
    end
end

function Roads.newSearch(sx, sy, gx, gy, opts)
    opts = opts or {}
    local g = Roads.graph
    local self = setmetatable({ g = g, state = "done", sx = sx, sy = sy, gx = gx, gy = gy, driving = opts.driving == true }, Search)
    if not g then return self end
    local start = Roads.nearest(sx, sy, opts.reach, nil, self.driving)
    local goal = start and Roads.nearest(gx, gy, opts.reach, start.component, self.driving)
    if not goal then
        start = Roads.nearest(sx, sy, opts.reach, g.main, self.driving)
        goal = start and Roads.nearest(gx, gy, opts.reach, g.main, self.driving)
    end
    if not goal then return self end
    local dx, dy = gx - sx, gy - sy
    if start.dist + goal.dist >= math.sqrt(dx * dx + dy * dy) then return self end
    self.start, self.goal = start, goal
    self.danger = dangerCosts(g, opts.avoid)
    self.minFactor = self.driving and (1 + WIDE_BONUS / g.maxWidth) or 1
    self.heap, self.best, self.from, self.closed = { key = {}, value = {} }, {}, {}, {}
    self.total, self.last = math.huge, nil
    local se, ge = start.edge, goal.edge
    local sCost, gCost = self:cost(se), self:cost(ge)
    self.goalCost = { [g.ea[ge]] = gCost * goal.t, [g.eb[ge]] = gCost * (1 - goal.t) }
    if se == ge then self.total, self.last = sCost * math.abs(start.t - goal.t), "direct" end
    self:seed(g.ea[se], sCost * start.t)
    self:seed(g.eb[se], sCost * (1 - start.t))
    self.state = "more"
    return self
end

function Search:run(budget)
    if self.state ~= "more" then return self.state end
    local g, heap, best, from, closed = self.g, self.heap, self.best, self.from, self.closed
    for _ = 1, budget do
        if #heap.key == 0 then break end
        local f, n = heapPop(heap)
        if f >= self.total then
            heap.key, heap.value = {}, {}
            break
        end
        if not closed[n] then
            closed[n] = true
            local cost = best[n]
            local toGoal = self.goalCost[n]
            if toGoal and cost + toGoal < self.total then self.total, self.last = cost + toGoal, n end
            local links = g.links[n]
            for i = 1, #links do
                local e = links[i]
                local other = g.ea[e] == n and g.eb[e] or g.ea[e]
                if not closed[other] then
                    local reached = cost + self:cost(e)
                    if reached < (best[other] or math.huge) and reached < math.huge then
                        best[other], from[other] = reached, e
                        heapPush(heap, reached + self:estimate(other), other)
                    end
                end
            end
        end
    end
    if #heap.key == 0 then
        self.state = "done"
        self.path = self.last and self:trace() or nil
    end
    return self.state
end

function Search:trace()
    local g, start, goal = self.g, self.start, self.goal
    local walk = { name = "", width = 0, offRoad = true }
    local back = { { x = self.gx, y = self.gy } }
    back[#back + 1] = { x = goal.x, y = goal.y, leg = walk }
    local goalLeg = { name = g.ename[goal.edge], width = g.ewidth[goal.edge] }
    if self.last ~= "direct" then
        local n = self.last
        back[#back + 1] = { x = g.nx[n], y = g.ny[n], leg = goalLeg, node = n }
        while self.from[n] do
            local e = self.from[n]
            n = g.ea[e] == n and g.eb[e] or g.ea[e]
            back[#back + 1] = { x = g.nx[n], y = g.ny[n], leg = { name = g.ename[e], width = g.ewidth[e] }, node = n }
        end
        back[#back + 1] = { x = start.x, y = start.y, leg = { name = g.ename[start.edge], width = g.ewidth[start.edge] } }
    else
        back[#back + 1] = { x = start.x, y = start.y, leg = goalLeg }
    end
    back[#back + 1] = { x = self.sx, y = self.sy, leg = walk }
    local path = {}
    for i = #back, 1, -1 do
        local p = back[i]
        local last = path[#path]
        if not last or math.abs(last.x - p.x) + math.abs(last.y - p.y) > 0.01 then
            path[#path + 1] = p
        else
            last.leg = p.leg or last.leg
            last.node = last.node or p.node
        end
    end
    for _, p in ipairs(path) do p.exits = p.node and #g.links[p.node] or 2 end
    return path
end

function Roads.find(sx, sy, gx, gy, opts)
    local search = Roads.newSearch(sx, sy, gx, gy, opts)
    while search:run(5000) == "more" do end
    return search.path, search
end

return Roads
