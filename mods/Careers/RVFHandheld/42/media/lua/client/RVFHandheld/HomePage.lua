require "RVFHandheld/PageKit"
require "RVFHandheld/Tree"

local H = RVFHandheld
local Glass, Pages, Me, State, Work = H.Glass, H.Pages, H.Me, H.State, H.Work
local C = Glass.color

local BLOCKS, BEAT_POINTS = 12, 64
local MOST_CREW = 5

local function jobRow(panel)
    local job = Work.mine[1]
    if not job then
        return { icon = "job-haul", name = H.text("NoJobRow"), note = H.text("CashNow", H.money(Work.cash)), state = H.text("SeeBoard"), action = function() panel:showPage("jobs") end }
    end
    return { icon = Work.icon(job), name = Work.title(job):upper(), note = H.timeLeft(job.due - getGameTime():getWorldAgeHours()):upper(), state = H.money(job.pay), isOn = true,
        action = function() H.JobPage.open(panel, job) end }
end

local METERS = { "fuel", "engine", "tires", "brakes", "battery" }

local function rigRow(panel)
    local worst, low, name
    for _, vehicle in ipairs(Work.vehicles) do
        for _, meter in ipairs(METERS) do
            if vehicle[meter] and not vehicle.missing and (not low or vehicle[meter] < low) then worst, low, name = vehicle, vehicle[meter], meter end
        end
    end
    if not worst then return { icon = "map-car", name = H.text("NoRigRow"), note = H.text("NoRigNote"), action = function() panel:showPage("rig") end } end
    local ink = Pages.shareInk(low / 100)
    return { icon = "map-car", name = Work.vehicleName(worst.script):upper(), note = H.text("meter_" .. name):upper(), state = math.floor(low) .. " %", stateInk = ink,
        action = function() H.RigPage.open(panel, worst) end }
end

local function skyRow(panel)
    local day = Work.forecast[1]
    if not day then return { icon = "sky-clouds", name = H.text("NoSkyRow"), note = H.text("NoSkyNote"), action = function() panel:showPage("skills") end } end
    return { icon = "sky-" .. day.sky, name = H.text("Tomorrow"):upper(), note = H.text("sky_" .. day.sky):upper(), state = H.text("LowHigh", H.degrees(day.low), H.degrees(day.high)):upper(),
        action = function() panel:showPage("radio", "weather") end }
end

local function dangerRow(panel)
    local level = Me.danger(panel.player)
    return { icon = "danger", name = H.text("DangerLevel", tostring(level)), note = H.text("DeadNear", tostring(#Me.dead(panel.player))), state = H.text("DangerWord" .. level),
        stateInk = level >= 3 and C.bad or level > 0 and C.high or C.good, action = function() panel:showTab("danger") end }
end

local function crewItems(player)
    local items = {}
    for i, other in ipairs(Me.crew(player)) do
        if i > MOST_CREW then break end
        items[i] = { icon = "crew", name = other.name:upper(), note = other.isDead and H.text("CrewDead") or other.isAsleep and H.text("CrewAsleep") or H.text("MilesAway", H.miles(other.far)) }
    end
    if #items == 0 then items[1] = { icon = "crew", name = H.text("Alone"), note = H.text("AloneNote") } end
    return items
end

local function drawPoints(panel, cx, cy, radius)
    local level, into, need = H.levelFor(State.xp)
    Glass.arc(panel, cx, cy, radius, 0, 360, 10, C.line)
    Glass.arc(panel, cx, cy, radius, 0, 360 * into / need, 10, C.high)
    Glass.text(panel, "head", 52, tostring(level), cx, cy - 39, C.ink, "middle")
    local points = State.points()
    Glass.text(panel, "head", 21, H.text("PointsShort", tostring(points)), cx, cy + radius + 4, points > 0 and C.high or C.sub, "middle")
end

local DIAL_FROM, DIAL_STEP = -110, 44

local function drawDanger(panel, cx, cy, radius)
    local level = Me.danger(panel.player)
    local inks = { C.good, C.high, C.high, C.bad, C.bad }
    for i, ink in ipairs(inks) do
        local from = DIAL_FROM + (i - 1) * DIAL_STEP
        Glass.arc(panel, cx, cy, radius, from + 3, from + DIAL_STEP - 3, i <= level and 14 or 8, ink, i <= level and 1 or 0.45)
    end
    local angle = math.rad(DIAL_FROM + level * DIAL_STEP)
    Glass.line(panel, cx, cy, cx + math.sin(angle) * (radius - 14), cy - math.cos(angle) * (radius - 14), 5, C.ink)
    Glass.disc(panel, cx, cy, 8, C.ink)
    Glass.text(panel, "head", 21, H.text("DangerLevel", tostring(level)), cx, cy + 24, C.ink, "middle")
end

local BEAT = { [0] = 0, 0.08, 0.14, 0.08, 0, 0, -0.12, 1, -0.32, 0, 0, 0.05, 0.20, 0.24, 0.14, 0.02 }
local BEAT_LENGTH = 26

local function drawPulse(panel, x, y, w, h)
    local pulse = Me.pulse(panel.player)
    Glass.rect(panel, x, y, w, h, C.back, 0.8)
    Glass.frame(panel, x, y, w, h, 2, C.line)
    local moved = math.floor(getTimestampMs() / 60000 * pulse * BEAT_LENGTH)
    local step, middle, px, py = (w - 8) / BEAT_POINTS, y + h * 0.64
    for i = 0, BEAT_POINTS do
        local nx, ny = x + 4 + i * step, middle - (BEAT[(moved + i) % BEAT_LENGTH] or 0) * h * 0.46
        if px then Glass.line(panel, px, py, nx, ny, 2.5, C.good) end
        px, py = nx, ny
    end
    Glass.text(panel, "head", 30, tostring(pulse), x + w - 10, y + 2, C.good, "right")
end

local function drawNeeds(panel, x, y, w, step)
    for i, need in ipairs(Me.needs(panel.player)) do
        local top, ink = y + (i - 1) * step, Pages.shareInk(need.share)
        Glass.icon(panel, need.icon, x + 14, top + step / 2, 26, ink)
        Glass.text(panel, "head", 20, H.text("need_" .. need.id), x + 36, top + step / 2 - 15, C.ink)
        Glass.blocks(panel, x + 102, top + step / 2 - 8, w - 102, 16, BLOCKS, need.share, ink)
    end
end

local function drawMe(panel, x, y, w, h)
    local player = panel.player
    local left = w * 0.44
    Glass.rect(panel, x, y, left, h, C.panel)
    if panel.portrait then panel:placeControl(panel.portrait, x + 3, y + 3, left - 6, h - 70) end
    Glass.rect(panel, x, y + h - 67, left, 67, C.high)
    local person = player:getDescriptor()
    Glass.text(panel, "head", 30, (person:getForename():sub(1, 1) .. ". " .. person:getSurname()):upper(), x + 14, y + h - 67, C.back, nil, left - 24)
    Glass.text(panel, "body", 21, H.text("DaysAlive", tostring(Me.days(player))), x + 14, y + h - 29, C.back, nil, left - 24)
    Glass.frame(panel, x, y, left, h, 3, C.high)
    local rx, rw = x + left + 24, w - left - 24
    drawPoints(panel, rx + 62, y + 62, 52)
    drawDanger(panel, rx + rw - 88, y + 84, 62)
    drawNeeds(panel, rx, y + 156, rw, 36)
    local top = y + 156 + 36 * 6 + 14
    drawPulse(panel, rx, top, rw, y + h - top)
end

local function me(panel)
    local points = State.points()
    return { note = H.text("DayTime", tostring(Me.days(panel.player)), H.clock()), rows = { jobRow(panel), rigRow(panel), skyRow(panel), dangerRow(panel) }, sideTitle = H.text("Crew"), side = crewItems(panel.player),
        actions = { { text = H.text(points > 0 and "SpendPoints" or "SeeSkills"), run = function() panel:showPage("skills") end }, { text = H.text("SeeMap"), run = function() panel:showPage("map") end },
            { text = H.text("Wounds"), run = function() panel:showPage("body") end } }, draw = drawMe }
end

local GOOD_TRUST = 65

local function standing(panel)
    local senders = {}
    for id, trust in pairs(Work.trust) do senders[#senders + 1] = { id = id, name = H.text("sender_" .. id), trust = trust } end
    table.sort(senders, function(a, b) return a.name < b.name end)
    return { note = H.text("JobsDone", tostring(Work.done)), rows = { jobRow(panel), rigRow(panel), skyRow(panel), dangerRow(panel) }, sideTitle = H.text("YourName"),
        side = { { icon = "trust", name = H.text("JobsDone", tostring(Work.done)) }, { icon = "danger", name = H.text("KillsShort", H.groupDigits(State.kills)) }, { icon = "cash", name = H.money(Work.cash), note = H.text("OnTheCard") } },
        actions = { { text = H.text("SeeBoard"), run = function() panel:showPage("jobs") end } },
        draw = function(on, x, y, w, h)
            Glass.text(on, "head", 25, H.text("WhoTrusts"), x, y - 4, C.high)
            local step = math.min(78, (h - 44) / math.max(1, #senders))
            for i, sender in ipairs(senders) do
                local top, ink = y + 44 + (i - 1) * step, sender.trust >= GOOD_TRUST and C.good or Pages.shareInk(sender.trust / 100)
                Glass.text(on, "head", 23, sender.name:upper(), x, top, C.ink, nil, w - 80)
                Glass.text(on, "head", 23, tostring(math.floor(sender.trust)), x + w, top, ink, "right")
                Glass.bar(on, x, top + 36, w, 14, sender.trust / 100, ink)
            end
            if #senders == 0 then Glass.paragraph(on, "body", 25, H.text("NobodyKnows"), x, y + 44, w, C.sub) end
        end }
end

local MOST_LEVEL = 5

local function drawDangerPage(panel, x, y, w, h)
    local level, inScope = Me.danger(panel.player)
    drawDanger(panel, x + w * 0.24, y + 126, 104)
    local left = x + w * 0.52
    Glass.text(panel, "head", 62, tostring(inScope), left, y + 6, level >= 3 and C.bad or C.ink)
    Glass.paragraph(panel, "body", 25, H.text("DeadInScope", tostring(math.floor(Me.scopeRange(panel.player)))), left, y + 92, w * 0.48, C.sub)
    local top, step = y + 206, math.min(66, (h - 206 - 40) / (MOST_LEVEL + 1))
    for i = 0, MOST_LEVEL do
        local at, isNow = top + i * step, i == level
        local ink = i >= 3 and C.bad or i > 0 and C.high or C.good
        Glass.rect(panel, x, at, w, step - 6, isNow and C.line or C.panel, isNow and 1 or 0.6)
        Glass.rect(panel, x, at, 7, step - 6, ink, isNow and 1 or 0.5)
        Glass.text(panel, "head", 25, tostring(i), x + 34, at + (step - 6) / 2 - 19, isNow and ink or C.sub, "middle")
        Glass.text(panel, "head", 23, H.text("DangerWord" .. i), x + 62, at + (step - 6) / 2 - 17, isNow and C.ink or C.sub, nil, 150)
        Glass.text(panel, "body", 21, H.text("DangerAdvice" .. i), x + 220, at + (step - 6) / 2 - 13, isNow and C.ink or C.sub, nil, w - 230)
    end
    Glass.paragraph(panel, "body", 21, H.text("DangerHow"), x, top + (MOST_LEVEL + 1) * step + 2, w, C.sub)
end

local function dangerView(panel)
    local model = standing(panel)
    model.note, model.draw = H.text("DangerLevel", tostring((Me.danger(panel.player)))), drawDangerPage
    model.side[1] = { icon = "need-calm", name = tostring(Me.pulse(panel.player)), note = H.text("Pulse") }
    return model
end

local function crewView(panel)
    local lines = {}
    for _, other in ipairs(Me.crew(panel.player)) do
        lines[#lines + 1] = { icon = "crew", left = other.name, right = H.text("Away", H.miles(other.far), H.direction(other.x - panel.player:getX(), other.y - panel.player:getY())), ink = other.isDead and C.bad or C.good }
    end
    local model = me(panel)
    model.note, model.draw = H.text("CrewCount", tostring(#lines)), Pages.drawLines(H.text("Crew"), lines, H.text("CrewNone"))
    return model
end

local function logView(panel)
    local lines, model = {}, me(panel)
    for i, text in ipairs(State.log) do lines[i] = { icon = "log", left = text, leftInk = i > 1 and C.sub or nil } end
    model.draw = Pages.drawLines(H.text("Recent"):upper(), lines, H.text("NoRecent"))
    return model
end

local function today(panel)
    local lines, wounds = {}, Me.wounds(panel.player)
    for _, job in ipairs(Work.mine) do lines[#lines + 1] = { icon = Work.icon(job), left = Work.title(job), right = H.timeLeft(job.due - getGameTime():getWorldAgeHours()) } end
    for _, need in ipairs(Me.needs(panel.player)) do
        if need.share < 0.5 then lines[#lines + 1] = { icon = need.icon, left = H.text("Low_" .. need.id), right = math.floor(need.share * 100) .. " %", ink = Pages.shareInk(need.share) } end
    end
    if #wounds > 0 then lines[#lines + 1] = { icon = "page-body", left = H.text("WoundsOpen"), right = tostring(#wounds), ink = C.bad } end
    if State.points() > 0 then lines[#lines + 1] = { icon = "page-skills", left = H.text("PointsLeft"), right = tostring(State.points()), ink = C.high } end
    local model = me(panel)
    model.draw = Pages.drawLines(H.text("ForToday"), lines, H.text("NothingToday"))
    return model
end

Pages.add("home", { icon = "page-home", asks = true, keys = { { id = "me", view = me }, { id = "standing", view = standing }, { id = "danger", view = dangerView }, { id = "crew", view = crewView },
    { id = "log", view = logView }, { id = "goals", later = "goals", icon = "goals" }, { id = "badges", later = "badges", icon = "badges" }, { id = "today", view = today } } })
