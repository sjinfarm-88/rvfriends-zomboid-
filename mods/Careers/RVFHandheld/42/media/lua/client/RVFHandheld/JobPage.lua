require "RVFHandheld/List"
require "RVFHandheld/Work"

local H = RVFHandheld
local State, Draw, Look, Work, Freight = H.State, H.Draw, H.Look, H.Work, H.Freight
local C = Draw.color
if H.JobPage then return end

local Page = { list = H.List.new(), filter = "all" }
H.JobPage = Page

local PAD = 16
local FILTERS = { "all", "haul", "wanted", "clear", "tow" }
local NEAR_CHECK_MS = 500

function Page.lockOf(job)
    return Freight.lock(job, State.ranks, #Work.mine, Work.trust[job.sender])
end

local function belowOf(job)
    if Work.isMine(job) then return H.timeLeft(job.due - getGameTime():getWorldAgeHours()), C.key end
    if job.state == "taken" then return H.text("TakenBy", job.byName) end
    local lock, detail = Page.lockOf(job)
    if lock == "perk" then return H.text("NeedsPerk", H.perkName(H.perkById[detail])), C.warn end
    if lock == "trust" then return H.text("NeedsTrust", tostring(detail)), C.warn end
    if job.miles then return H.text("Miles", string.format("%.1f", job.miles)) end
    return Work.whereTo(H.siteById[job.to])
end

local function noteOf(job)
    local to = H.siteName(H.siteById[job.to])
    if job.from then return H.text("FromTo", H.siteName(H.siteById[job.from]), to) end
    return to
end

local function titleOf(job)
    local title = Work.title(job)
    if job.kind == "haul" then title = H.text("Pieces", title, tostring(job.units)) end
    if job.rush then return H.text("Rush", title) end
    if job.lent then return H.text("Lent", title) end
    return title
end

function Page.rows()
    local rows = {}
    for _, job in ipairs(Work.jobs) do
        if Page.filter == "all" or Page.filter == job.kind then
            local below, color = belowOf(job)
            local isShut = not Work.isMine(job) and Page.lockOf(job) ~= nil
            rows[#rows + 1] = { icon = Work.icon(job), title = titleOf(job), note = noteOf(job), right = H.money(job.pay), below = below, belowColor = color,
                isOn = Page.selected == job.id, isDim = isShut, color = Work.isMine(job) and C.key or nil, action = function() Page.selected = job.id end }
        end
    end
    return rows
end

function Page.job()
    return Work.find(Page.selected) or Work.jobs[1]
end

local function drawTop(panel, x, y, w)
    local left, h = x, 0
    for _, filter in ipairs(FILTERS) do
        local width, height = Draw.button(panel, H.text("Filter_" .. filter), left, y, function() Page.filter, Page.list.scroll = filter, 0 end,
            Page.filter == filter and "on" or nil)
        left, h = left + width + 6, height
    end
    Draw.right(panel, H.text("Cash", H.money(Work.cash)), x + w, y + 6, C.bright)
    return y + h + PAD
end

local function line(panel, label, value, x, y, w, color)
    Draw.text(panel, label, x, y, C.dim)
    local left = x + math.floor(w * 0.3)
    return Draw.paragraph(panel, value, left, y, x + w - left, color or C.text) + 5
end

local function trustColor(trust)
    return trust < 35 and C.warn or C.bright
end

local function drawSender(panel, job, x, y, w)
    local trust = Work.trust[job.sender] or 50
    y = line(panel, H.text("Sender"), H.text("sender_" .. job.sender), x, y, w)
    Draw.text(panel, H.text("Trust"), x, y, C.dim)
    local left, font = x + math.floor(w * 0.3), Look.fontHeight()
    Draw.bar(panel, left, y + font / 2 - 5, w * 0.4, 10, trust / 100, trustColor(trust))
    Draw.text(panel, H.text("OutOf", tostring(math.floor(trust)), "100"), left + w * 0.4 + 10, y, C.text)
    return y + font + 5
end

local STATION, ROAD_DASH = 30, 14

local function drawStation(panel, site, x, y, isOn)
    Draw.disc(panel, x, y, STATION, isOn and C.key or C.bright)
    Draw.disc(panel, x, y, STATION - 3, C.panel)
    Draw.icon(panel, "site-" .. site.kind, x, y, STATION * 1.15, isOn and C.key or C.bright)
end

-- From here to there, with the load where it is now
local function drawRoute(panel, job, x, y, w)
    local from, to = job.from and H.siteById[job.from], H.siteById[job.to]
    local stop, line, middle = Work.nextStop(job), Look.fontHeight(), y + STATION
    local x1, x2, third = x + STATION, x + w - STATION, w / 2 - PAD
    if not from then
        drawStation(panel, to, x1, middle, stop == to)
        local left = x1 + STATION + 12
        Draw.text(panel, Look.fit(H.siteName(to), x + w - left), left, middle - line, C.text)
        Draw.text(panel, Look.fit(Work.whereTo(to), x + w - left), left, middle, C.dim)
        return middle + STATION + PAD
    end
    local isOnWay = Work.isMine(job) and stop == to
    for at = x1 + STATION + 8, x2 - STATION - ROAD_DASH, ROAD_DASH * 2 do Draw.rect(panel, at, middle - 2, ROAD_DASH, 4, isOnWay and C.key or C.half) end
    local truck = isOnWay and (x1 + x2) / 2 or x1 + STATION * 2
    Draw.rect(panel, truck - 28, middle - 20, 56, 40, C.panel)
    Draw.icon(panel, job.kind == "tow" and "job-tow" or "job-haul", truck, middle, 40, isOnWay and C.key or C.soft)
    drawStation(panel, from, x1, middle, stop == from)
    Draw.text(panel, Look.fit(H.siteName(from), third), x, middle + STATION + 6, C.text)
    Draw.text(panel, Look.fit(Work.whereTo(from), third), x, middle + STATION + 6 + line, C.dim)
    drawStation(panel, to, x2, middle, stop == to)
    Draw.right(panel, Look.fit(H.siteName(to), third), x + w, middle + STATION + 6, C.text)
    Draw.right(panel, Look.fit(Work.whereTo(to), third), x + w, middle + STATION + 6 + line, C.dim)
    if job.miles then Draw.centered(panel, H.text("Miles", string.format("%.1f", job.miles)), x + w / 2, y - 4, C.text) end
    return middle + STATION + 6 + line * 2 + PAD
end

local MOST_CELL, CELL_GAP, CELL_ROW = 30, 4, 22

local function drawCells(panel, job, x, y, w)
    local perRow = math.min(job.units, CELL_ROW)
    local size = math.min(MOST_CELL, math.floor((w + CELL_GAP) / perRow) - CELL_GAP)
    for i = 1, job.units do
        local row = math.floor((i - 1) / perRow)
        local left, top = x + (i - 1 - row * perRow) * (size + CELL_GAP), y + row * (size + CELL_GAP)
        local isDone, isLoaded = i <= job.done, i <= (job.loaded or 0)
        Draw.rect(panel, left, top, size, size, isDone and C.bright or isLoaded and C.key or C.ink)
        Draw.frame(panel, left, top, size, size, (isDone or isLoaded) and C.ink or C.half)
    end
    return y + math.ceil(job.units / perRow) * (size + CELL_GAP) + 8
end

local function namesOf(want)
    local names, known = {}, {}
    for _, fullType in ipairs(Freight.wantedById[want].items) do
        local name = getItemNameFromFullType(fullType)
        if not known[name] then names[#names + 1] = name end
        known[name] = true
    end
    return table.concat(names, ", ")
end

local function drawFacts(panel, job, x, y, w)
    if job.kind == "haul" then
        local weight = Freight.UNIT_WEIGHT[job.unit]
        y = line(panel, H.text("Load"), H.text("LoadIs", tostring(job.units), H.text("unit_" .. job.unit), tostring(weight), tostring(weight * job.units)), x, y, w)
    end
    if job.kind == "wanted" then y = line(panel, H.text("Wanted"), H.text("AnyOf", tostring(job.units), namesOf(job.want)), x, y, w) end
    if job.kind == "clear" then y = line(panel, H.text("Wanted"), H.text("ZombiesThere", tostring(job.units)), x, y, w) end
    if Work.isMine(job) then
        y = line(panel, H.text("Due"), H.timeLeft(job.due - getGameTime():getWorldAgeHours()), x, y, w, C.key)
        if job.kind == "haul" then
            y = line(panel, H.text("Progress"), H.text("LoadedDone", tostring(job.loaded or 0), tostring(job.done), tostring(job.units)), x, y, w)
            y = line(panel, H.text("Condition"), math.floor(job.condition) .. "%", x, y, w, job.condition < 70 and C.warn or nil)
        else
            y = line(panel, H.text("Progress"), H.text("OutOf", tostring(job.done), tostring(job.units)), x, y, w)
        end
    else
        y = line(panel, H.text("Time"), H.text("HoursToDo", tostring(job.hours)), x, y, w)
    end
    return drawSender(panel, job, x, y, w)
end

local function vehiclesNear()
    local now = getTimestampMs()
    if not Page.near or now - Page.nearAt > NEAR_CHECK_MS then Page.near, Page.nearAt = Work.vehiclesNear(), now end
    return Page.near
end

local function drawLoading(panel, job, x, y, w)
    Draw.text(panel, H.text("LoadWhere"), x, y, C.dim)
    y = y + Look.fontHeight() + 6
    for _, vehicle in ipairs(vehiclesNear()) do
        local fits = math.floor(vehicle.room / Freight.UNIT_WEIGHT[job.unit])
        local text = H.text("LoadButton", vehicle.name, tostring(math.min(fits, job.units - (job.loaded or 0))))
        local _, h = Draw.button(panel, Look.fit(text, w - 24), x, y, fits > 0 and function() Work.load(job, vehicle) end or nil, "key", w)
        y = y + h + 6
    end
    local _, h = Draw.button(panel, H.text("LoadByHand"), x, y, function() Work.load(job) end, nil, w)
    return y + h + 6
end

local function drawMine(panel, job, x, y, w)
    if Work.canLoad(job) then y = drawLoading(panel, job, x, y, w) end
    if Work.canHandOver(job) then
        local _, h = Draw.button(panel, H.text("HandOver"), x, y, function() Work.handOver(job) end, "key", w)
        y = y + h + 6
    end
    local sure = Page.sure == job.id
    local _, h = Draw.button(panel, H.text(sure and "GiveBackSure" or "GiveBack"), x, y, function()
        if sure then Work.giveBack(job) end
        Page.sure = not sure and job.id or nil
    end, nil, w)
    return y + h + 6
end

local function drawTake(panel, job, x, y, w)
    local lock, detail = Page.lockOf(job)
    if lock == "perk" then
        y = Draw.paragraph(panel, H.text("PerkFirst", H.perkName(H.perkById[detail])), x, y, w, C.warn) + 6
        local _, h = Draw.button(panel, H.text("ShowPerk"), x, y, function() panel:showPerk(H.perkById[detail]) end, "key", w)
        return y + h + 6
    end
    if lock then
        return Draw.paragraph(panel, H.text("JobLock_" .. lock, tostring(detail or Freight.MOST_HELD)), x, y, w, C.warn) + 6
    end
    local _, h = Draw.button(panel, H.text("TakeJob"), x, y, function() Work.take(job) end, "key", w)
    return y + h + 6
end

local function drawJob(panel, x, y, w, h)
    Draw.box(panel, x, y, w, h)
    local job = Page.job()
    local inner, left, at = w - PAD * 2, x + PAD, y + PAD
    if not job then
        Draw.paragraph(panel, H.text(Work.ready and "NoJobs" or "Connecting"), left, at, inner, C.dim)
        return
    end
    local big = UIFont.Large
    local icon = Look.fontHeight(big) * 1.6
    Draw.icon(panel, Work.icon(job), left + icon / 2, at + icon / 2, icon, C.bright)
    Draw.text(panel, Look.fit(Work.title(job), inner - icon - 12, big), left + icon + 12, at + icon / 2 - Look.fontHeight(big) / 2, C.bright, big)
    at = Draw.paragraph(panel, H.text("why_" .. job.kind), left, at + icon + 10, inner, C.text) + 10
    if job.rush or job.lent then at = Draw.paragraph(panel, H.text(job.rush and "RushWhy" or "LentWhy"), left, at, inner, C.key) + 10 end
    Draw.text(panel, H.money(job.pay), left, at, C.key, big)
    Draw.right(panel, H.text("AndXp", H.groupDigits(job.xp)), x + w - PAD, at + (Look.fontHeight(big) - Look.fontHeight()) / 2, C.dim)
    at = drawRoute(panel, job, left, at + Look.fontHeight(big) + 24, inner)
    if Work.isMine(job) and job.kind ~= "tow" then at = drawCells(panel, job, left, at, inner) end
    at = drawFacts(panel, job, left, at, inner) + 12
    if Work.isMine(job) then at = drawMine(panel, job, left, at, inner) elseif job.state == "open" then at = drawTake(panel, job, left, at, inner) end
    local stop = Work.nextStop(job)
    Draw.button(panel, H.text("ShowOnMap"), left, at, function() panel:showJobOnMap(job, stop) end, nil, inner)
end

local function drawFoot(panel, x, y, w)
    local notice = Work.noticeNow()
    if notice then Draw.text(panel, Look.fit(notice, w * 0.6), x, y + 6, C.key) end
    local label = H.text("TakeCash")
    local width = Draw.buttonSize(label)
    Draw.button(panel, label, x + w - width, y, Work.cash >= 100 and function() State.send("takeCash") end or nil)
end

function Page.render(panel, x, y, w, h)
    local left = math.floor(w * 0.6)
    local _, foot = Draw.buttonSize("A")
    local top = drawTop(panel, x, y, left)
    local rows = Page.rows()
    if #rows == 0 then Draw.paragraph(panel, H.text(Work.ready and "NoJobs" or "Connecting"), x, top, left, C.dim) end
    Page.list:draw(panel, rows, x, top, left, y + h - foot - PAD - top)
    drawFoot(panel, x, y + h - foot, left)
    drawJob(panel, x + left + PAD, y, w - left - PAD, h)
end

function Page.wheel(del)
    Page.list:wheel(del)
end
