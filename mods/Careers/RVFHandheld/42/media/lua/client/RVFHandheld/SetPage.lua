require "RVFHandheld/PageKit"
require "RVFHandheld/Card"
require "RVFHandheld/Machine"

local H = RVFHandheld
local Glass, Pages, Machine, Card, State = H.Glass, H.Pages, H.Machine, H.Card, H.State
local C = Glass.color

local LABEL_W, GAP = 150, 8
local MOST_ROW, MOST_BUTTON = 100, 54
local PLATE_W, PLATE_H, PLATE_X, PLATE_Y, PLATE_STEP, PLATE_ROOM = 677, 400, 262, 183, 62, 340

local function drawChoices(rows)
    return function(panel, x, y, w, h)
        local step = math.min(MOST_ROW, h / #rows)
        for i, row in ipairs(rows) do
            local top, high = y + (i - 1) * step, math.min(MOST_BUTTON, step - 22)
            if i > 1 then Glass.rect(panel, x, top, w, 2, C.line) end
            Glass.text(panel, "head", 23, row.label:upper(), x, top + step / 2 - 17, C.ink, nil, LABEL_W - 8)
            local wide = (w - LABEL_W - GAP * (#row.choices - 1)) / #row.choices
            for j, choice in ipairs(row.choices) do
                Glass.button(panel, x + LABEL_W + (j - 1) * (wide + GAP), top + (step - high) / 2, wide, high, choice[2]:upper(), row.get() == choice[1], row.isUsable ~= false and function() row.set(choice[1]) end or nil)
            end
        end
    end
end

local function rackRows()
    local rows = {}
    for _, name in ipairs(Machine.ORDER) do
        local choices = {}
        for i, choice in ipairs(Machine.CHOICES[name]) do choices[i] = { choice, H.text("pick_" .. choice) } end
        rows[#rows + 1] = { label = H.text("rack_" .. name), choices = choices, get = function() return Machine.now[name] end, set = function(value) Machine.set(name, value) end }
    end
    return rows
end

local function model(panel, draw)
    return { note = H.version(), rows = { { icon = "page-set", name = H.text("Key_look"), note = H.text("LookNote"), isOn = panel.tab == "look", action = function() panel:showTab("look") end },
        { icon = "tab-card", name = H.text("Key_card"), note = H.text("CardNoteShort"), isOn = panel.tab == "card", action = function() panel:showTab("card") end },
        { icon = "tape", name = H.text("Key_tape"), note = Machine.now.tape, isOn = panel.tab == "tape", action = function() panel:showTab("tape") end },
        { icon = "plate", name = H.text("Key_about"), note = H.text("AboutNote"), isOn = panel.tab == "about", action = function() panel:showTab("about") end } }, actions = { { text = H.text("Key_manual"), run = function() panel:showPage("notes", "manual") end } }, draw = draw,
        sideTitle = H.text("ThisPDA"), side = { { icon = "plate", name = H.version(), note = H.text("AboutVersion"):upper() }, { icon = "page-skills", name = tostring(#H.PERKS), note = H.text("PerksShort") }, { icon = "map-sign", name = tostring(#H.SITES), note = H.text("PlacesShort") } } }
end

local function look(panel)
    return model(panel, drawChoices(rackRows()))
end

local function card(panel)
    local rows, usable = {}, Card.shown ~= nil
    for i, row in ipairs(Card.rows()) do rows[i] = { label = row.label, choices = row.choices, get = row.get, set = row.set, isUsable = usable } end
    local choices = drawChoices(rows)
    local shown = model(panel, usable and choices or function(on, x, y, w, h)
        Glass.rect(on, x, y, w, 84, C.bad, 0.9)
        Glass.paragraph(on, "head", 23, H.text("CardOffLine"), x + 16, y + (#Glass.lines(on, "head", 23, H.text("CardOffLine"), w - 32) > 1 and 6 or 24), w - 32, C.back, 2)
        choices(on, x, y + 96, w, h - 96)
    end)
    shown.sideTitle, shown.side = H.text("CardTitle"):upper(), { { icon = "tab-card", name = H.text(usable and "CardIsOn" or "CardIsOff"), note = H.text("InModOptions") } }
    shown.actions = { { text = H.text("ResetIt"), run = usable and Card.reset or nil } }
    return shown
end

local function tape(panel)
    local shown = model(panel, function(on, x, y, w)
        Glass.text(on, "head", 25, H.text("TapeTitle"), x, y - 4, C.high)
        Glass.paper(on, x, y + 48, w, 120)
        Glass.text(on, "hand", 43, Machine.now.tape, x + w / 2, y + 74, C.pen, "middle", w - 30)
        on:ask({ id = "tape", hint = H.text("TapeHint"), text = Machine.now.tape, onEnter = function(text) Machine.set("tape", text:sub(1, Machine.MOST_TAPE):upper()) end }, x, y + 190, w)
        Glass.paragraph(on, "body", 25, H.text("TapeHow"), x, y + 250, w, C.sub)
    end)
    shown.actions = { { text = H.text("WriteIt"), run = function() panel:enterText() end } }
    return shown
end

local function about(panel)
    return model(panel, function(on, x, y, w, h)
        local high = w * PLATE_H / PLATE_W
        Glass.picture(on, "media/ui/RVFHandheld/plate.png", x, y, w, high)
        local k = w / PLATE_W
        for i, value in ipairs({ H.version(), H.nameOf(on.player), H.text("SerialNumber") }) do Glass.text(on, "typed", 25, value, x + PLATE_X * k, y + (PLATE_Y + (i - 1) * PLATE_STEP) * k, C.print, nil, PLATE_ROOM * k) end
        local text = State.resting and H.text("AboutResting") or H.text("AboutWhat", tostring(#H.PERKS), tostring(#H.SITES))
        Glass.paragraph(on, "body", 25, text, x, y + high + 20, w, State.resting and C.bad or C.sub)
    end)
end

Pages.add("set", { icon = "page-set", keys = { { id = "look", view = look }, { id = "card", view = card }, { id = "tape", view = tape }, { id = "about", view = about }, { id = "keybinds", later = "keybinds", icon = "page-set" },
    { id = "pageorder", later = "pageorder", icon = "page-home" }, { id = "crewset", later = "crewset", icon = "crew" }, { id = "backup", later = "backup", icon = "vault" } } })
