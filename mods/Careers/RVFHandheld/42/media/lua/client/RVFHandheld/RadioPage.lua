require "RVFHandheld/PageKit"
require "RVFHandheld/Bays"

local H = RVFHandheld
local Glass, Pages, State, Work, Bays, Machine, Me = H.Glass, H.Pages, H.State, H.Work, H.Bays, H.Machine, H.Me
local C = Glass.color

local function noteOf(station, player)
    local site = station == "cb" and Work.tips[1] and H.siteById[Work.tips[1].site]
    return site and H.siteName(site) or Bays.lines(station, player)[1]
end

local function rows(panel)
    local out = {}
    local icons = { crew = "crew", news = "log", cb = "cb", wx = Work.forecast[1] and "sky-" .. Work.forecast[1].sky or "sky-clouds" }
    for i, station in ipairs(Bays.STATIONS) do
        out[i] = { icon = icons[station.id], name = H.text("Air_" .. station.id):upper(), note = noteOf(station.id, panel.player):upper(), isOn = Pages.TAB_OF_STATION[station.id] == panel.tab, action = function()
            Bays.tune(station.id)
            panel:showTab(Pages.TAB_OF_STATION[station.id])
        end }
    end
    return out
end

local function model(panel, draw)
    local crew = Me.crew(panel.player)
    local onAir = 0
    for _, other in ipairs(crew) do onAir = onAir + ((other.isAsleep or other.isDead) and 0 or 1) end
    return { note = H.text("OnAir", tostring(onAir)), rows = rows(panel), sideTitle = H.text("TheSet"), side = { { icon = "mic", name = H.text(Machine.now.mic and "MicOn" or "MicOff"), note = H.text("MicNote") }, { icon = "crew", name = tostring(#crew), note = H.text("InTheGame") } },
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
    return model(panel, Pages.drawCrew)
end

local CHANNELS, OURS = 40, 19
local SWEEP = 0.40

local function drawAir(panel, x, y, w, h, isHeard)
    Glass.rect(panel, x, y, w, h, C.shade, 0.55)
    Glass.frame(panel, x, y, w, h, 2, C.line)
    Glass.text(panel, "head", 25, H.text("Channel"), x + 14, y + 4, C.high)
    local step, floor, now = (w - 40) / CHANNELS, y + h - 40, getTimestampMs() / 260
    Glass.rect(panel, x + 20 + (OURS - 1) * step - 4, y + 44, step + 4, floor - y - 44, C.high, 0.14)
    for i = 1, CHANNELS do
        local noise = 0.10 + 0.06 * math.sin(now + i * 1.7) + 0.05 * math.sin(now * 1.9 + i * 0.6)
        local ours = isHeard and math.max(0, 1 - math.abs(i - OURS) / 2.5) * (0.72 + 0.12 * math.sin(now * 2.3)) or 0
        local high = (floor - y - 50) * math.max(noise, ours)
        Glass.rect(panel, x + 20 + (i - 1) * step, floor - high, step - 4, high, ours > noise and C.high or C.good, ours > noise and 1 or 0.7)
        if i == 1 or i % 10 == 0 and i ~= OURS + 1 or i == OURS then Glass.text(panel, "body", 20, tostring(i), x + 20 + (i - 0.5) * step - 2, floor + 6, i == OURS and C.high or C.sub, "middle") end
    end
end

local function drawTips(panel, x, y, w, h)
    local tips = {}
    for _, tip in ipairs(Work.tips) do tips[#tips + 1] = H.siteById[tip.site] end
    drawAir(panel, x, y, w, h * SWEEP, #tips > 0)
    local top = y + h * SWEEP + 26
    Glass.paper(panel, x + 24, top, w - 48, y + h - top)
    Glass.rect(panel, x + w / 2 - 60, top - 12, 120, 26, C.paper, 0.75)
    Glass.text(panel, "typed", 25, H.text("TipsHeard"), x + 50, top + 18, C.print, nil, w - 100)
    Glass.rect(panel, x + 50, top + 56, w - 100, 2, C.print)
    local line = top + 66
    if #tips == 0 then Glass.paragraph(panel, "hand", 25, H.text("AirNoTips"), x + 50, line, w - 100, C.pen) end
    for _, site in ipairs(tips) do
        if line + 120 > y + h then break end
        Glass.icon(panel, "site-" .. site.kind, x + 78, line + 44, 56, C.print)
        Glass.text(panel, "hand", 30, H.siteName(site), x + 124, line, C.pen, nil, w - 174)
        Glass.text(panel, "hand", 25, Work.whereTo(site), x + 124, line + 40, C.bad, nil, w - 174)
        Glass.text(panel, "hand", 21, H.text("NobodyTouched"), x + 124, line + 76, C.pen, nil, w - 174)
        line = line + 122
    end
end

local function stations(panel)
    local shown = model(panel, drawTips)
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
