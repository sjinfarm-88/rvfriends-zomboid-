require "RVFHandheld/PageKit"
require "RVFHandheld/Bays"

local H = RVFHandheld
local Glass, Pages, State, Work, Bays, Machine, Me = H.Glass, H.Pages, H.State, H.Work, H.Bays, H.Machine, H.Me
local C = Glass.color

local function rows(panel)
    local out, now = {}, Bays.station()
    local icons = { crew = "crew", news = "log", cb = "map-tip", wx = "sky-clear" }
    for i, station in ipairs(Bays.STATIONS) do
        out[i] = { icon = icons[station.id], name = H.text("Air_" .. station.id):upper(), note = Bays.lines(station.id, panel.player)[1]:upper(), isOn = now == station, action = function()
            Bays.tune(station.id)
            panel:showTab(Pages.TAB_OF_STATION[station.id])
        end }
    end
    return out
end

local function model(panel, draw)
    local crew = Me.crew(panel.player)
    return { note = H.text("OnAir", tostring(#crew)), rows = rows(panel), sideTitle = H.text("TheSet"), side = { { icon = "mic", name = H.text(Machine.now.mic and "MicOn" or "MicOff"), note = H.text("MicNote") }, { icon = "crew", name = tostring(#crew), note = H.text("InTheGame") } },
        actions = {}, draw = draw }
end

local function drawLetter(panel, x, y, w, h)
    Glass.paper(panel, x, y, w, h, true)
    Glass.text(panel, "typed", 36, H.text("MailHead"), x + 44, y + 14, C.print, nil, w - 88)
    Glass.text(panel, "typed", 21, H.text("DayTime", tostring(Me.days(panel.player)), H.clock()), x + 44, y + 62, C.pen)
    Glass.rect(panel, x + 44, y + 94, w - 88, 2, C.print)
    local top = y + 106
    if #State.log == 0 then Glass.paragraph(panel, "typed", 25, H.text("NoRecent"), x + 44, top, w - 88, C.print) end
    for i, text in ipairs(State.log) do
        if top + 60 > y + h then break end
        top = Glass.paragraph(panel, "typed", 21, text, x + 44, top, w - 88, i == 1 and C.print or C.pen, 2) + 8
    end
end

local function mail(panel)
    Bays.read()
    return model(panel, drawLetter)
end

local function crew(panel)
    local lines = {}
    for _, other in ipairs(Me.crew(panel.player)) do lines[#lines + 1] = { left = other.name, right = H.text("MilesAway", H.miles(other.far)), ink = C.good } end
    return model(panel, Pages.drawLines(H.text("Crew"), lines, H.text("CrewNone")))
end

local function stations(panel)
    local lines = {}
    for _, text in ipairs(Bays.lines("cb", panel.player)) do lines[#lines + 1] = { left = text } end
    local shown = model(panel, Pages.drawLines(H.text("TipsHeard"), lines, ""))
    shown.actions = { { text = H.text("ShowMap"), run = function() panel:showPage("map") end } }
    return shown
end

local function drawWeather(panel, x, y, w, h)
    if #Work.forecast == 0 then
        Glass.icon(panel, "sky-clouds", x + w / 2, y + h * 0.3, 130, C.line)
        Glass.paragraph(panel, "body", 25, H.text("AirNoSky"), x + w * 0.1, y + h * 0.5, w * 0.8, C.sub)
        return
    end
    local step = math.min(150, h / #Work.forecast)
    for i, day in ipairs(Work.forecast) do
        local top = y + (i - 1) * step
        Glass.rect(panel, x, top, w, step - 8, C.panel, 0.8)
        Glass.icon(panel, "sky-" .. day.sky, x + 62, top + (step - 8) / 2, math.min(84, step - 24), i == 1 and C.high or C.ink)
        Glass.text(panel, "head", 30, H.text(i == 1 and "Tomorrow" or "InDays", tostring(i)):upper(), x + 126, top + step / 2 - 46, C.ink, nil, w - 330)
        Glass.text(panel, "body", 25, H.text("sky_" .. day.sky):upper(), x + 126, top + step / 2 - 4, C.sub, nil, w - 330)
        Glass.text(panel, "head", 36, H.text("LowHigh", H.degrees(day.low), H.degrees(day.high)), x + w - 18, top + step / 2 - 34, C.high, "right")
    end
end

local function weather(panel)
    local shown = model(panel, drawWeather)
    if #Work.forecast == 0 then shown.actions = { { text = H.text("ShowSkills"), run = function() panel:showPage("skills") end } } end
    return shown
end

local function tuneTo(station)
    return function() Bays.tune(station) end
end

Pages.add("radio", { icon = "page-radio", asks = true, keys = { { id = "mail", view = mail, onPush = tuneTo("news") }, { id = "crew", view = crew, onPush = tuneTo("crew") }, { id = "stations", view = stations, onPush = tuneTo("cb") }, { id = "weather", view = weather, onPush = tuneTo("wx") }, { id = "write", later = "write", icon = "page-notes" },
    { id = "saved", later = "saved", icon = "log" }, { id = "trade", later = "trade", icon = "page-shop" }, { id = "call", later = "call", icon = "mic" } } })
