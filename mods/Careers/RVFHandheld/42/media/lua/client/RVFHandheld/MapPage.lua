require "RVFHandheld/PageKit"
require "RVFHandheld/JobPage"
require "RVFHandheld/MapView"

local H = RVFHandheld
local Glass, Pages, State, Work, Way, Me = H.Glass, H.Pages, H.State, H.Work, H.Way, H.Me
local C = Glass.color
if H.MapPage then return end

local Page = { layers = { places = true, signs = true, crew = true } }
H.MapPage = Page

local MOST_ROWS = 24

local function jobPins(add)
    for _, job in ipairs(Work.jobs) do
        local isMine = Work.isMine(job)
        if isMine or job.state == "open" then
            local isShut = not isMine and H.JobPage.lockOf(job) ~= nil
            add("job", job.id, Work.icon(job), Work.nextStop(job), isMine and C.high or isShut and C.line or C.ink, Work.title(job), job)
        end
    end
end

function Page.pins()
    local pins, selected = {}, Page.selected or {}
    local add = function(kind, id, icon, spot, color, name, thing)
        pins[#pins + 1] = { kind = kind, id = id, icon = icon, x = spot.x, y = spot.y, color = color, name = name, thing = thing, isOn = selected.kind == kind and selected.id == id }
    end
    if Page.layers.signs then
        for _, sign in ipairs(Work.signs) do add("sign", sign.id, "map-sign", sign, C.paper, sign.text ~= "" and sign.text or H.text("SignBy", sign.by), sign) end
        for _, tip in ipairs(Work.tips) do
            local site = H.siteById[tip.site]
            if site then add("tip", tip.site, "map-tip", site, C.high, H.siteName(site), tip) end
        end
    end
    if Page.layers.crew then
        for _, other in ipairs(Me.crew(H.player())) do add("crew", other.name, "crew", other, C.good, other.name, other) end
    end
    if Page.layers.places then
        for _, vehicle in ipairs(Work.vehicles) do
            if not vehicle.missing then add("vehicle", vehicle.id, "map-car", vehicle, C.cool, Work.vehicleName(vehicle.script), vehicle) end
        end
        if Work.base then add("base", 1, "map-base", Work.base, C.cool, H.text("Base"), Work.base) end
        jobPins(add)
    end
    return pins
end

function Page.pick(pin)
    Page.selected = pin
end

function Page.newView()
    local view = H.MapView:new()
    view.pins, view.onPick = Page.pins, Page.pick
    view:initialise()
    view:instantiate()
    Page.view = view
    return view
end

function Page.show(kind, id, spot, thing)
    Page.selected = { kind = kind, id = id, x = spot.x, y = spot.y, thing = thing or spot }
    if Page.view then Page.view:goTo(spot.x, spot.y, true) end
end

local function has(list, id)
    for _, entry in ipairs(list) do
        if entry.id == id then return true end
    end
    return false
end

local LIST_OF = { job = "jobs", sign = "signs", vehicle = "vehicles" }

local function selectedPin(pins)
    local list = Page.selected and LIST_OF[Page.selected.kind]
    if list and not has(Work[list], Page.selected.id) then Page.selected = nil end
    if not Page.selected then return nil end
    for _, pin in ipairs(pins) do
        if pin.isOn then return pin end
    end
    return Page.selected.thing and Page.selected or nil
end

local function stateOf(pin)
    if pin.kind == "job" then return H.money(pin.thing.pay) end
    if pin.kind == "vehicle" and pin.thing.fuel then return H.text("FuelShort", tostring(pin.thing.fuel)) end
    return nil
end

local function rowsFor(pins)
    table.sort(pins, function(a, b) return Work.metersFromMe(a.x, a.y) < Work.metersFromMe(b.x, b.y) end)
    local rows = {}
    for i, pin in ipairs(pins) do
        if i > MOST_ROWS then break end
        rows[i] = { icon = pin.icon, name = pin.name:upper(), note = Work.whereToShort(pin):upper(), state = stateOf(pin), stateInk = pin.kind == "vehicle" and pin.thing.fuel and Pages.shareInk(pin.thing.fuel / 100) or nil, isOn = pin.isOn, action = function() Page.show(pin.kind, pin.id, pin, pin.thing) end }
    end
    return rows
end

local function goalItems()
    local goal = Way.goal()
    if not goal then return { { icon = "route", name = H.text("NoRoute"), note = H.text("NoRouteNote") } } end
    local items = { { icon = "route", name = (goal.label ~= "" and goal.label or H.text("Place_picked")):upper(), note = Work.whereTo(goal):upper() } }
    return items
end

local function describe(pin)
    if pin.kind == "job" then return { icon = "page-jobs", name = H.text(Work.nextStop(pin.thing).id == pin.thing.to and "Deliver" or "PickUp"), note = H.text("site_" .. Work.nextStop(pin.thing).kind):upper() } end
    if pin.kind == "sign" then return { icon = "map-sign", name = pin.thing.by:upper(), note = H.text("LeftSign") } end
    if pin.kind == "tip" then return { icon = "map-tip", name = H.text("Tip"), note = H.text("TipShort") } end
    return nil
end

local function actionsFor(panel, pin)
    local actions = {}
    if pin then
        actions[1] = { text = H.text("GoThere"), run = function() Way.to(pin.x, pin.y, pin.name or "") end }
        if pin.kind == "job" then actions[2] = { text = H.text("OpenJobShort"), run = function() H.JobPage.open(panel, pin.thing) end } end
        if pin.kind == "vehicle" then actions[2] = { text = H.text("OpenRig"), run = function() H.RigPage.open(panel, pin.thing) end } end
        if pin.kind == "sign" and pin.thing.by == H.nameOf(H.player()) then actions[2] = { text = H.text("RemoveSignShort"), run = function() State.send("removeSign", { id = pin.id }) end } end
    end
    if Way.goal() then actions[#actions + 1] = { text = H.text("StopRoute"), run = Way.clear } end
    actions[#actions + 1] = { text = H.text("ToMeShort"), run = function() Page.view:goToMe() end }
    return actions
end

local function drawMap(panel, x, y, w, h)
    if not panel.map then return end
    panel:placeControl(panel.map, x, y, w, h)
    panel.map.unit = panel.glass.unit
    panel.map:firstLook()
end

local function atlas(panel)
    local pins = Page.pins()
    local pin, side = selectedPin(pins), goalItems()
    if pin then side[2] = describe(pin) end
    return { note = H.text("PlacesNear", tostring(#pins)), rows = rowsFor(pins), sideTitle = H.text("RouteTitle"), side = side, actions = actionsFor(panel, pin), draw = drawMap }
end

local function signsUsed()
    local used = 0
    for _, sign in ipairs(Work.signs) do
        if sign.by == H.nameOf(H.player()) then used = used + 1 end
    end
    return used, H.bonus(H.player(), "signs")
end

local function mark(panel)
    local used, most = signsUsed()
    local model = atlas(panel)
    model.note = H.text("SignsUsed", tostring(used), tostring(most)):upper()
    model.draw = function(on, x, y, w, h)
        if most == 0 then
            Glass.icon(on, "map-sign", x + w / 2, y + h * 0.3, 120, C.high)
            Glass.paragraph(on, "body", 25, H.text("SignsNeedPerk"), x + w * 0.1, y + h * 0.5, w * 0.8, C.sub)
            return
        end
        on:ask({ id = "sign", most = H.SIGN_LETTERS, hint = H.text("SignText"), onEnter = function(text)
            if used < most then State.send("placeSign", { text = text }) end
            on:showTab("atlas")
        end }, x, y, w)
        drawMap(on, x, y + 52, w, h - 52)
    end
    model.actions = { { text = H.text("PutSign"), run = used < most and function() panel:enterText() end or nil } }
    if most == 0 then model.actions = { { text = H.text("ShowSkills"), run = function() panel:showPage("skills") end } } end
    return model
end

local function toggle(name)
    return { id = name, run = function(panel)
        Page.layers[name] = not Page.layers[name]
        if panel.tab ~= "atlas" then panel:showTab("atlas") end
    end, isSwitch = true, isOn = function() return Page.layers[name] end }
end

local function zoom(id, by)
    return { id = id, run = function(panel)
        if panel.tab ~= "atlas" then panel:showTab("atlas") end
        Page.view:zoom(by)
    end, isOn = function() return false end }
end

function Page.drawOver(panel)
    local x, y, w, h = Glass.middle(Glass.WIDE, Glass.HIGH)
    Glass.frame(panel, x, y, w, h, 2, C.line)
end

function Page.wheel(panel, del)
    if Page.view and panel.tab == "atlas" then Page.view:zoom(-del) end
end

Pages.add("map", { icon = "page-map", asks = true, wheel = Page.wheel, keys = { zoom("zoomin", 2), zoom("zoomout", -2), { id = "atlas", view = atlas }, { id = "mark", view = mark }, toggle("signs"), toggle("places"),
    toggle("crew"), { id = "slips", later = "slips", icon = "print" } } })
