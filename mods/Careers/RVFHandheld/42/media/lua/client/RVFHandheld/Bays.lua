require "RVFHandheld/Glass"
require "RVFHandheld/Machine"
require "RVFHandheld/Me"
require "RVFHandheld/Work"

local H = RVFHandheld
local Draw, Glass, Rack, Machine, Me, Work, State = H.Draw, H.Glass, H.Rack, H.Machine, H.Me, H.Work, H.State
if H.Bays then return end

local Bays = {}
H.Bays = Bays

local AMBER = { back = { r = 0.08, g = 0.045, b = 0.012 }, ink = { r = 1, g = 0.70, b = 0.28 }, bright = { r = 1, g = 0.84, b = 0.56 }, hand = { r = 1, g = 0.34, b = 0.16 } }
local GREEN = { back = { r = 0.012, g = 0.055, b = 0.030 }, ink = { r = 0.53, g = 0.90, b = 0.48 }, dim = { r = 0.20, g = 0.42, b = 0.22 }, dead = { r = 1, g = 0.42, b = 0.24 } }

local LOWEST, HIGHEST, MARKS = 88, 108, 40
local STATIONS = { { id = "crew", at = 4 }, { id = "news", at = 10 }, { id = "cb", at = 15 }, { id = "wx", at = 20 } }
local LINE_MS, SLIP_MS = 4500, 4000
local ZOOMS = { 1, 0.66, 0.4 }
local TURN_MS = 3200
local LOW_FUEL, LOW_BATTERY = 15, 25
local MOST_DANGER = 5

Bays.STATIONS = STATIONS

local function frequency(stop)
    return LOWEST + (stop - 1) * (HIGHEST - LOWEST) / (Rack.KNOB_STOPS - 2)
end

local function crewLines(player)
    local lines = {}
    for _, other in ipairs(Me.crew(player)) do lines[#lines + 1] = H.text("AirCrew", other.name, H.miles(other.far), H.direction(other.x - player:getX(), other.y - player:getY())) end
    if #lines == 0 then lines[1] = H.text("AirNoCrew") end
    return lines
end

local function newsLines()
    local lines = {}
    for i = 1, math.min(3, #State.log) do lines[i] = State.log[i] end
    if #lines == 0 then lines[1] = H.text("AirNoNews") end
    return lines
end

local function cbLines()
    local lines = {}
    for _, tip in ipairs(Work.tips) do
        local site = H.siteById[tip.site]
        if site then lines[#lines + 1] = H.text("AirTip", H.siteName(site), Work.whereTo(site)) end
    end
    if #lines == 0 then lines[1] = H.text("AirNoTips") end
    return lines
end

local function wxLines()
    local lines = {}
    for i, day in ipairs(Work.forecast) do
        lines[i] = H.text("AirSky", H.text(i == 1 and "Tomorrow" or "InDays", tostring(i)), H.text("sky_" .. day.sky), H.degrees(day.low), H.degrees(day.high))
    end
    if #lines == 0 then lines[1] = H.text("AirNoSky") end
    return lines
end

local LINES = { crew = crewLines, news = newsLines, cb = cbLines, wx = wxLines }

function Bays.station()
    for _, station in ipairs(STATIONS) do
        if math.abs(Machine.now.stop - station.at) <= 1 then return station end
    end
    return nil
end

function Bays.tune(id)
    for _, station in ipairs(STATIONS) do
        if station.id == id then Machine.set("stop", station.at) end
    end
    Bays.tunedAt = getTimestampMs()
end

function Bays.lines(id, player)
    return LINES[id](player)
end

local function drawDial(panel, player)
    local w, h = Glass.on(panel, "dial")
    Glass.rect(panel, 0, 0, w, h, AMBER.back)
    if not Machine.isOn() then return end
    local from, step = 16, (w - 32) / MARKS
    for i = 0, MARKS do
        local isBig, isMiddle = i % 10 == 0, i % 5 == 0
        local long, thick = isBig and 30 or isMiddle and 20 or 12, isBig and 3 or 1.5
        Glass.rect(panel, from + i * step - thick / 2, 8, thick, long, AMBER.ink)
        if isBig then Glass.text(panel, "body", 21, tostring(LOWEST + i / 2), H.clamp(from + i * step, 28, w - 28), 38, AMBER.ink, "middle") end
    end
    local tuned = frequency(Machine.now.stop)
    Glass.rect(panel, from + (tuned - LOWEST) * 2 * step - 2, 0, 4, 66, AMBER.hand)
    Glass.text(panel, "body", 36, string.format("%.1f", tuned), from, 76, AMBER.bright)
    local station = Bays.station()
    local lines = station and Bays.lines(station.id, player) or { H.text("AirNothing") }
    local heard = (getTimestampMs() - (Bays.tunedAt or 0)) / LINE_MS
    local line = lines[math.floor(heard) % #lines + 1]:upper()
    local x, room = from + 82, w - from * 2 - 82
    Glass.text(panel, "body", 18, H.text(station and "Air_" .. station.id or "Air_none"):upper(), x, 72, AMBER.ink, nil, room)
    local hidden = math.max(0, Glass.width(panel, "body", 25, line) - room)
    if hidden > 0 then Glass.clip(panel, x, 88, room, 34) end
    Glass.text(panel, "body", 25, line, x - hidden * H.clamp((heard % 1 - 0.2) / 0.6, 0, 1), 90, AMBER.bright)
    if hidden > 0 then Glass.unclip(panel) end
end

local function drawScope(panel, player)
    local w, h = Glass.on(panel, "scope")
    local cx, cy, radius = w / 2, h / 2, w / 2
    Glass.rect(panel, 0, 0, w, h, GREEN.back)
    if not Machine.isOn() then return end
    for i = 1, 3 do Glass.arc(panel, cx, cy, radius * i / 3 - 2, 0, 360, 1.5, GREEN.dim) end
    Glass.rect(panel, cx - 0.75, 0, 1.5, h, GREEN.dim)
    Glass.rect(panel, 0, cy - 0.75, w, 1.5, GREEN.dim)
    local turn = getTimestampMs() % TURN_MS / TURN_MS * 360
    for i = 0, 3 do
        local angle = math.rad(turn - i * 5)
        Glass.line(panel, cx, cy, cx + math.sin(angle) * radius, cy - math.cos(angle) * radius, 2.5, GREEN.ink, 0.7 - i * 0.18)
    end
    local range = Me.scopeRange(player) * ZOOMS[Machine.now.zoom]
    local dot = function(dx, dy, far, size, ink)
        if far <= range then Glass.disc(panel, cx + dx / range * radius, cy + dy / range * radius, size, ink) end
    end
    for _, zombie in ipairs(Me.dead(player)) do dot(zombie.dx, zombie.dy, zombie.far, 5, GREEN.dead) end
    for _, other in ipairs(Me.crew(player)) do dot(other.x - player:getX(), other.y - player:getY(), other.far, 6, GREEN.ink) end
    Glass.disc(panel, cx, cy, 5, AMBER.bright)
    Glass.text(panel, "body", 21, H.text("ScopeRange", tostring(math.floor(range + 0.5))), cx, h - 42, GREEN.ink, "middle")
end

function Bays.say(text)
    Bays.slip = { text = text, at = getTimestampMs() }
end

local function drawSlip(panel)
    local w, h = Glass.on(panel, "slip")
    Glass.rect(panel, 0, 0, w, h, GREEN.back)
    if not Machine.isOn() then return end
    local slip = Bays.slip
    if slip and getTimestampMs() - slip.at < SLIP_MS then
        Glass.paragraph(panel, "body", 21, slip.text:upper(), 12, 12, w - 20, GREEN.ink, 3)
        return
    end
    Glass.text(panel, "body", 21, H.text("Balance"):upper(), 12, 6, GREEN.ink)
    local cash = tostring(math.floor(Work.cash))
    local size = Glass.width(panel, "digits", 30, cash) <= w - 24 and 30 or 21
    Glass.text(panel, "digits", size, cash, w - 12, 38, GREEN.ink, "right")
end

function Bays.isLow()
    for _, vehicle in ipairs(Work.vehicles) do
        if vehicle.fuel and vehicle.fuel < LOW_FUEL or vehicle.battery and vehicle.battery < LOW_BATTERY then return true end
    end
    return false
end

Bays.heard = 0

function Bays.hasNews()
    return State.heard > Bays.heard
end

function Bays.read()
    Bays.heard = State.heard
end

local function drawLamps(panel, player, tint)
    if not Machine.isOn() then return end
    local lit = (1 + tint) / 2
    if Bays.hasNews() then Rack.drawPart(panel, "lamp-msg", lit) end
    if Bays.isLow() then Rack.drawPart(panel, "lamp-low", lit) end
    if #Me.crew(player) > 0 then Rack.drawPart(panel, "lamp-link", lit) end
end

local TAPE_X, TAPE_Y, TAPE_W = 1435, 172, 190
local CARD_X, CARD_Y, CARD_W = 1757, 1216, 200

local function drawOnCase(panel, player, tint)
    local at = panel.rack
    panel.glass = { x = at.x, y = at.y, unit = at.scale }
    local pen = { r = 0.11 * tint, g = 0.12 * tint, b = 0.17 * tint }
    local ink, under = { r = 0.79 * tint, g = 0.78 * tint, b = 0.66 * tint }, { r = 0.05 * tint, g = 0.09 * tint, b = 0.06 * tint }
    Glass.text(panel, "hand", 34, Machine.now.tape, TAPE_X, TAPE_Y - 25, pen, "middle", TAPE_W)
    local person = player:getDescriptor()
    local name = (person:getForename():sub(1, 1) .. ". " .. person:getSurname()):upper()
    Glass.text(panel, "body", 21, name, CARD_X + 1.5, CARD_Y + 1.5, under, nil, CARD_W)
    Glass.text(panel, "body", 21, name, CARD_X, CARD_Y, ink, nil, CARD_W)
end

function Bays.drawScreens(panel, player)
    drawDial(panel, player)
    drawScope(panel, player)
    drawSlip(panel)
end

function Bays.drawParts(panel, player, tint)
    for _, name in ipairs({ "dial", "scope", "slip" }) do Rack.drawShine(panel, name, tint) end
    drawOnCase(panel, player, tint)
    drawLamps(panel, player, tint)
    if Machine.now.mic then Rack.drawPart(panel, "mic-down", tint) end
    Rack.drawKnob(panel, Machine.now.stop, tint)
    Bays.needle = Bays.needle or 0
    local level = Machine.isOn() and Me.danger(player) / MOST_DANGER or 0
    Bays.needle = Bays.needle + (level - Bays.needle) * 0.12
    Rack.drawNeedle(panel, Bays.needle, tint)
end

function Bays.zoom(by)
    Machine.set("zoom", H.clamp(Machine.now.zoom + by, 1, #ZOOMS))
end
