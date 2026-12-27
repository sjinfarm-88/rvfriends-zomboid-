require "RVFHandheld/PageKit"

local H = RVFHandheld
local Glass, Pages, State, Work, Freight = H.Glass, H.Pages, H.State, H.Work, H.Freight
local C = Glass.color
if H.JobPage then return end

local Page = {}
H.JobPage = Page

local TABS = { haul = "hauls", wanted = "errands", clear = "clearing", tow = "recovery" }
local NEAR_MS, SURE_MS = 500, 5000

function Page.lockOf(job)
    return Freight.lock(job, State.ranks, #Work.mine, Work.trust[job.sender])
end

function Page.open(panel, job)
    Page.selected = job.id
    panel:showPage("jobs", Work.isMine(job) and "mine" or TABS[job.kind])
end

local function stateOf(job)
    if Work.isMine(job) then return H.timeLeft(job.due - getGameTime():getWorldAgeHours()):upper() end
    if job.state == "taken" then return H.text("TakenBy", job.byName):upper(), C.sub end
    local lock, detail = Page.lockOf(job)
    if lock == "perk" then return H.text("NeedsPerk", H.perkName(H.perkById[detail])):upper(), C.bad end
    if lock == "trust" then return H.text("NeedsTrust", tostring(detail)):upper(), C.bad end
    return H.money(job.pay)
end

local function rowsFor(panel, keep)
    local rows, first = {}, nil
    for _, job in ipairs(Work.jobs) do
        if keep(job) then
            first = first or job
            local state, ink = stateOf(job)
            local stop = Work.nextStop(job)
            rows[#rows + 1] = { icon = Work.icon(job), name = Work.title(job):upper(), note = (H.text("site_" .. stop.kind) .. ", " .. Work.whereToShort(stop)):upper(), state = state, stateInk = ink,
                isOn = Page.selected == job.id, action = function() Page.selected = job.id end, job = job }
        end
    end
    local chosen = Work.find(Page.selected)
    if not chosen or not keep(chosen) then
        chosen = first
        if rows[1] then rows[1].isOn = true end
    end
    return rows, chosen
end

local function steps(job)
    local from, to, out = job.from and H.siteById[job.from], H.siteById[job.to], {}
    if from then
        local isLoaded = job.kind == "haul" and (job.loaded or 0) + job.done >= job.units
        out[1] = { icon = isLoaded and "done" or "pickup", ink = isLoaded and C.good or nil, name = H.text("PickUp"), note = isLoaded and H.text("StepDone") or Work.whereTo(from):upper() }
        out[2] = { icon = "road", name = H.text("Drive"), note = job.miles and H.text("Miles", string.format("%.1f", job.miles)):upper() or Work.whereTo(to):upper() }
    end
    out[#out + 1] = { icon = job.kind == "clear" and "danger" or "deliver", name = H.text(job.kind == "clear" and "ClearIt" or "Deliver"), note = Work.whereTo(to):upper() }
    return out
end

local function vehiclesNear()
    local now = getTimestampMs()
    if not Page.near or now - Page.nearAt > NEAR_MS then Page.near, Page.nearAt = Work.vehiclesNear(), now end
    return Page.near
end

local function loadActions(job, actions)
    for _, vehicle in ipairs(vehiclesNear()) do
        local fits = math.floor(vehicle.room / Freight.UNIT_WEIGHT[job.unit])
        if #actions < 2 and fits > 0 then actions[#actions + 1] = { text = H.text("LoadIntoShort", vehicle.name:upper()), run = function() Work.load(job, vehicle) end } end
    end
    actions[#actions + 1] = { text = H.text("CarryIt"), run = function() Work.load(job) end }
end

local function dropAction(job)
    local isSure = Page.sure == job.id and getTimestampMs() - Page.sureAt < SURE_MS
    return { text = H.text(isSure and "DropSure" or "DropIt"), run = function()
        if isSure then Work.giveBack(job) end
        Page.sure, Page.sureAt = not isSure and job.id or nil, getTimestampMs()
    end }
end

local function actionsFor(panel, job)
    local actions = {}
    local mapAction = { text = H.text("ShowMap"), run = function() panel:showPlaceOnMap("job", job.id, Work.nextStop(job), job) end }
    if Work.isMine(job) then
        if Work.canLoad(job) then loadActions(job, actions) end
        if Work.canHandOver(job) then actions[#actions + 1] = { text = H.text("HandOver"):upper(), run = function() Work.handOver(job) end } end
        if #actions < 3 then actions[#actions + 1] = mapAction end
        actions[#actions + 1] = dropAction(job)
        return actions
    end
    local lock, detail = Page.lockOf(job)
    if lock == "perk" then
        actions[1] = { text = H.text("ShowSkill"), run = function() panel:showPerk(H.perkById[detail]) end }
    elseif job.state == "open" then
        actions[1] = { text = H.text("TakeIt"), run = not lock and function()
            Work.take(job)
            Page.selected = job.id
        end or nil }
    end
    actions[#actions + 1] = mapAction
    return actions
end

local PICTURE_SHARE = 0.36

local function drawRoute(panel, job, x, y, w, h)
    local from, to, stop = job.from and H.siteById[job.from], H.siteById[job.to], Work.nextStop(job)
    Glass.rect(panel, x, y, w, h, C.panel)
    local middle, isMoving = y + h * 0.40, Work.isMine(job) and stop == to
    local station = function(site, cx, isOn)
        Glass.disc(panel, cx, middle, 40, isOn and C.high or C.line)
        Glass.disc(panel, cx, middle, 36, C.back)
        Glass.icon(panel, "site-" .. site.kind, cx, middle, 46, isOn and C.high or C.ink)
        Glass.text(panel, "head", 21, site.town.name:upper(), cx, middle + 46, C.ink, "middle", w / 2 - 20)
        Glass.text(panel, "body", 20, H.text("site_" .. site.kind):upper(), cx, middle + 74, C.sub, "middle", w / 2 - 20)
    end
    if not from then
        station(to, x + w / 2, true)
        return
    end
    local x1, x2 = x + 92, x + w - 92
    for at = x1 + 48, x2 - 62, 26 do Glass.rect(panel, at, middle - 2, 14, 4, isMoving and C.high or C.sub) end
    station(from, x1, stop == from)
    station(to, x2, stop == to)
    local truck = isMoving and (x1 + x2) / 2 or x1 + 84
    Glass.rect(panel, truck - 36, middle - 26, 72, 52, C.panel)
    Glass.icon(panel, job.kind == "tow" and "job-tow" or "job-haul", truck, middle, 58, isMoving and C.high or C.ink)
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

local function loadText(job)
    if job.kind == "haul" then
        local weight = Freight.UNIT_WEIGHT[job.unit]
        return H.text("LoadIs", tostring(job.units), H.text("unit_" .. job.unit), tostring(weight), tostring(weight * job.units))
    end
    if job.kind == "wanted" then return H.text("AnyOf", tostring(job.units), namesOf(job.want)) end
    if job.kind == "clear" then return H.text("ZombiesThere", tostring(job.units)) end
    return job.vehicle and Work.vehicleName(job.vehicle) or H.text("job_tow")
end

local function facts(job)
    local from, out = job.from and H.siteById[job.from], {}
    if from then out[1] = { H.text("From"), H.siteName(from) } end
    out[#out + 1] = { H.text("To"), H.siteName(H.siteById[job.to]) }
    out[#out + 1] = { H.text(job.kind == "clear" and "Goal" or job.kind == "tow" and "Vehicle" or "Load"), loadText(job) }
    if Work.isMine(job) then
        out[#out + 1] = { H.text("Due"), H.timeLeft(job.due - getGameTime():getWorldAgeHours()) }
        if job.kind == "haul" then out[#out + 1] = { H.text("Condition"), math.floor(job.condition) .. "%" } end
    elseif job.state == "open" then
        out[#out + 1] = { H.text("Time"), H.text("HoursToDo", tostring(job.hours)) }
    end
    out[#out + 1] = { H.text("Sender"), H.text("sender_" .. job.sender) .. ", " .. H.text("TrustOf", tostring(math.floor(Work.trust[job.sender] or 50))) }
    return out
end

local function drawCells(panel, job, x, y, w)
    local size = math.min(26, w / job.units - 4)
    for i = 1, job.units do
        local isDone, isLoaded = i <= job.done, i <= (job.loaded or 0)
        local left = x + (i - 1) * (size + 4)
        Glass.rect(panel, left, y, size, 26, C.print, isDone and 1 or isLoaded and 0.5 or 0.12)
    end
end

local function drawWaybill(panel, job, x, y, w, h)
    Glass.paper(panel, x, y, w, h, true)
    local left, inner = x + 42, w - 84
    local title = job.rush and H.text("Rush", Work.title(job)) or job.lent and H.text("Lent", Work.title(job)) or Work.title(job)
    local money = Glass.width(panel, "head", 36, H.money(job.pay))
    Glass.text(panel, "head", 36, H.money(job.pay), x + w - 42, y + 4, C.print, "right")
    Glass.text(panel, "head", 30, title:upper(), left, y + 8, C.print, nil, inner - money - 20)
    Glass.rect(panel, left, y + 58, inner, 3, C.print)
    local top = y + 68
    for _, fact in ipairs(facts(job)) do
        Glass.text(panel, "body", 25, fact[1]:upper(), left, top, C.print, nil, 110)
        local below = Glass.paragraph(panel, "body", 25, fact[2], left + 118, top, inner - 118, C.print, 2)
        top = math.max(top + 32, below + 2)
    end
    if job.state == "open" and top + 90 < y + h then
        Glass.rect(panel, left, top + 8, inner, 1.5, C.print, 0.5)
        Glass.paragraph(panel, "typed", 21, H.text("how_" .. job.kind), left, top + 18, inner, C.pen, 4)
    end
    if Work.isMine(job) and job.kind ~= "tow" and top + 34 < y + h then
        Glass.text(panel, "body", 21, H.text("LoadedOf", tostring((job.loaded or 0) + job.done), tostring(job.units)), left, y + h - 70, C.print)
        drawCells(panel, job, left, y + h - 42, inner * 0.7)
    end
    if job.state == "taken" then Glass.text(panel, "hand", 36, Work.isMine(job) and H.text("Yours") or job.byName:upper(), x + w - 46, y + h - 66, C.bad, "right", inner * 0.3) end
end

local function drawJob(job)
    return function(panel, x, y, w, h)
        local picture = h * PICTURE_SHARE
        drawRoute(panel, job, x, y, w, picture)
        drawWaybill(panel, job, x, y + picture, w, h - picture)
    end
end

local function drawNothing(text)
    return function(panel, x, y, w, h)
        Glass.icon(panel, "job-haul", x + w / 2, y + h * 0.36, 110, C.line)
        Glass.text(panel, "head", 30, text, x + w / 2, y + h * 0.52, C.sub, "middle", w)
    end
end

local function view(keep)
    return function(panel)
        local rows, job = rowsFor(panel, keep)
        local open = 0
        for _, each in ipairs(Work.jobs) do
            if each.state == "open" then open = open + 1 end
        end
        local model = { note = Work.noticeNow() or H.text("OpenJobs", tostring(open)), rows = rows }
        if job then
            local isTheirs = job.state == "taken" and not Work.isMine(job)
            model.sideTitle, model.side = not isTheirs and H.text("ToDo") or nil, isTheirs and {} or steps(job)
            model.actions, model.draw = actionsFor(panel, job), drawJob(job)
        else
            model.draw = drawNothing(H.text(Work.ready and "NoJobsHere" or "Asking"))
        end
        return model
    end
end

local function kind(name)
    return function(job) return job.kind == name and (Work.isMine(job) or job.state == "open") end
end

Pages.add("jobs", { icon = "page-jobs", asks = true, keys = { { id = "hauls", view = view(kind("haul")) }, { id = "errands", view = view(kind("wanted")) }, { id = "clearing", view = view(kind("clear")) },
    { id = "recovery", view = view(kind("tow")) }, { id = "mine", view = view(Work.isMine) }, { id = "taken", view = view(function(job) return job.state == "taken" and not Work.isMine(job) end) },
    { id = "crewjobs", later = "crewjobs", icon = "crew" }, { id = "slips", later = "slips", icon = "print" } } })
