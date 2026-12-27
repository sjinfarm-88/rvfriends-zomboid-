require "RVFHandheld/PageKit"
require "RVFHandheld/Notes"

local H = RVFHandheld
local Glass, Pages, Notes, Me = H.Glass, H.Pages, H.Notes, H.Me
local C = Glass.color

local LINE, MARGIN = 40, 62
local from = 0

local function drawPaper(panel, x, y, w, h)
    Glass.paper(panel, x, y, w, h)
    for top = y + LINE, y + h - 4, LINE do Glass.rect(panel, x, top, w, 1.5, C.cool, 0.6) end
    Glass.rect(panel, x + MARGIN - 12, y, 2, h, C.bad, 0.6)
end

local function drawList(panel, x, y, w, h)
    panel:ask({ id = "note", hint = H.text("NoteHint"), onEnter = Notes.add }, x, y + h - 42, w)
    h = h - 52
    drawPaper(panel, x, y, w, h)
    local fits = math.floor(h / LINE)
    from = H.clamp(from, 0, math.max(0, #Notes.list - fits))
    for i = 1, math.min(fits, #Notes.list - from) do
        local at, note, top = i + from, Notes.list[i + from], y + (i - 1) * LINE
        Glass.frame(panel, x + 14, top + 10, 24, 24, 2, C.print)
        if note.isDone then Glass.icon(panel, "done", x + 27, top + 21, 28, C.bad) end
        local width = Glass.text(panel, "hand", 25, note.text, x + MARGIN, top + 2, C.pen, nil, w - MARGIN - 14)
        if note.isDone then Glass.rect(panel, x + MARGIN, top + 22, width, 2, C.pen) end
        Glass.hit(panel, x, top, w, LINE, function() Notes.tick(at) end)
    end
    if #Notes.list == 0 then Glass.text(panel, "hand", 25, H.text("NoteEmpty"), x + MARGIN, y + 2, C.pen, nil, w - MARGIN - 10) end
end

local function rows(panel)
    return { { icon = "page-notes", name = H.text("MyList"), note = H.text("NotesOpen", tostring(Notes.open())), isOn = panel.tab == "list", action = function() panel:showTab("list") end },
        { icon = "log", name = H.text("Key_manual"), note = H.text("ManualNote"), isOn = panel.tab == "manual", action = function() panel:showTab("manual") end }, { icon = "page-jobs", name = H.text("Key_mine"), note = H.text("JobsTaken", tostring(#H.Work.mine)), action = function() panel:showPage("jobs", "mine") end },
        { icon = "map-sign", name = H.text("MapSigns"), note = tostring(#H.Work.signs), action = function() panel:showPage("map") end } }
end

local function list(panel)
    return { note = H.text("DayTime", tostring(Me.days(panel.player)), H.clock()), rows = rows(panel), sideTitle = H.text("NoteTitle"),
        side = { { icon = "page-notes", name = tostring(Notes.open()), note = H.text("StillOpen") }, { icon = "done", name = tostring(#Notes.list - Notes.open()), note = H.text("Ticked") } },
        actions = { { text = H.text("WriteIt"), run = function() panel:enterText() end }, { text = H.text("DropTicked"), run = #Notes.list > Notes.open() and Notes.dropDone or nil } }, draw = drawList }
end

local MANUAL = { "glass", "soft", "knob", "scope", "lamps", "close" }

local function drawManual(panel, x, y, w, h)
    Glass.paper(panel, x, y, w, h, true)
    local top = y + 8
    for _, id in ipairs(MANUAL) do
        Glass.text(panel, "typed", 25, H.text("man_" .. id), x + MARGIN, top, C.print, nil, w - MARGIN - 10)
        top = Glass.paragraph(panel, "typed", 21, H.text("man_" .. id .. "_text"), x + MARGIN, top + 34, w - MARGIN - 20, C.pen, 3) + 12
    end
end

local function manual(panel)
    local model = list(panel)
    model.draw, model.actions = drawManual, {}
    return model
end

Pages.add("notes", { icon = "page-notes", wheel = function(_, del) from = from + del end, keys = { { id = "list", view = list }, { id = "manual", view = manual }, { id = "photos", later = "photos", icon = "photos" },
    { id = "days", later = "days", icon = "days" }, { id = "alarms", later = "alarms", icon = "alarms" }, { id = "pins", later = "pins", icon = "map-sign" }, { id = "slips", later = "slips", icon = "print" }, { id = "share", later = "share", icon = "crew" } } })
