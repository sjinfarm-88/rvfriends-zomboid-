require "RVFHandheld/MapView"

local H = RVFHandheld
local State, Draw, Look, Work, Way = H.State, H.Draw, H.Look, H.Work, H.Way
local C = Draw.color
if H.MapPage then return end

local Page = { layers = { jobs = true, vehicles = true, signs = true } }
H.MapPage = Page

local PAD, SIDE = 16, 0.27
local LAYERS = { "jobs", "vehicles", "signs" }

local function addJobPins(add)
    for _, job in ipairs(Work.jobs) do
        local isMine = Work.isMine(job)
        if isMine or job.state == "open" then
            local stop = Work.nextStop(job)
            local isShut = not isMine and H.JobPage.lockOf(job) ~= nil
            add("job", job.id, Work.icon(job), stop, isMine and C.key or isShut and C.shade or C.bright, Work.title(job), job)
        end
    end
end

function Page.pins()
    local pins, selected = {}, Page.selected or {}
    local function add(kind, id, icon, spot, color, name, thing)
        pins[#pins + 1] = { kind = kind, id = id, icon = icon, x = spot.x, y = spot.y, color = color, name = name, thing = thing,
            isOn = selected.kind == kind and selected.id == id }
    end
    if Page.layers.signs then
        for _, sign in ipairs(Work.signs) do add("sign", sign.id, "map-sign", sign, C.text, sign.text ~= "" and sign.text or H.text("SignBy", sign.by), sign) end
        for _, tip in ipairs(Work.tips) do
            local site = H.siteById[tip.site]
            add("tip", tip.site, "map-tip", site, C.key, H.siteName(site), tip)
        end
    end
    if Page.layers.vehicles then
        for _, vehicle in ipairs(Work.vehicles) do
            if not vehicle.missing then add("vehicle", vehicle.id, "map-car", vehicle, C.soft, Work.vehicleName(vehicle.script), vehicle) end
        end
        if Work.base then add("base", 1, "map-base", Work.base, C.soft, H.text("Base"), Work.base) end
    end
    if Page.layers.jobs then addJobPins(add) end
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

local function selectedPin()
    if not Page.selected then return nil end
    for _, pin in ipairs(Page.pins()) do
        if pin.isOn then return pin end
    end
    return Page.selected.thing and Page.selected or nil
end

function Page.show(kind, id, spot, thing)
    Page.selected = { kind = kind, id = id, x = spot.x, y = spot.y, thing = thing or spot }
    if Page.view then Page.view:goTo(spot.x, spot.y, true) end
end

local function describe(pin)
    if pin.kind == "job" then
        local job, stop = pin.thing, Work.nextStop(pin.thing)
        return H.text(stop.id == job.to and "JobGoes" or "JobStarts", H.siteName(stop), H.money(job.pay))
    end
    if pin.kind == "sign" then return H.text("SignBy", pin.thing.by) end
    if pin.kind == "tip" then return H.text("TipWhy") end
    if pin.kind == "vehicle" then return H.text("VehicleWhy") end
    return H.text("BaseWhy")
end

local function drawPin(panel, pin, x, y, w)
    Draw.text(panel, Look.fit(pin.name, w, UIFont.Large), x, y, C.bright, UIFont.Large)
    y = y + Look.fontHeight(UIFont.Large) + 6
    y = Draw.paragraph(panel, describe(pin), x, y, w, C.text) + 6
    y = Draw.paragraph(panel, Work.whereTo(pin), x, y, w, C.dim) + PAD
    local h
    if pin.kind == "job" then
        _, h = Draw.button(panel, H.text("OpenJob"), x, y, function() panel:showJob(pin.thing) end, nil, w)
        y = y + h + 6
    elseif pin.kind == "sign" and pin.thing.by == H.nameOf(H.player()) then
        _, h = Draw.button(panel, H.text("RemoveSign"), x, y, function() State.send("removeSign", { id = pin.id }) end, nil, w)
        y = y + h + 6
    end
    _, h = Draw.button(panel, H.text("ShowWay"), x, y, function() Way.to(pin.x, pin.y, pin.name) end, "key", w)
    return y + h + PAD
end

local function drawSigns(panel, x, y, w)
    local most, used = H.bonus(H.player(), "signs"), 0
    if most == 0 then return y end
    for _, sign in ipairs(Work.signs) do
        if sign.by == H.nameOf(H.player()) then used = used + 1 end
    end
    Draw.text(panel, H.text("SignsUsed", tostring(used), tostring(most)), x, y, C.dim)
    y = y + Look.fontHeight() + 6
    panel:placeSignBox(x, y, w)
    local _, h = Draw.buttonSize("A")
    y = y + h + 6
    _, h = Draw.button(panel, H.text("PlaceSign"), x, y, used < most and function() State.send("placeSign", { text = panel:takeSignText() }) end or nil, nil, w)
    return y + h + PAD
end

local function drawSide(panel, x, y, w, h)
    Draw.box(panel, x, y, w, h)
    local left, inner, at = x + PAD, w - PAD * 2, y + PAD
    local pin = selectedPin()
    if pin then
        at = drawPin(panel, pin, left, at, inner)
    else
        at = Draw.paragraph(panel, H.text("MapHelp"), left, at, inner, C.dim) + PAD
    end
    local goal = Way.goal()
    if goal then
        at = Draw.paragraph(panel, H.text("WayTo", goal.label ~= "" and goal.label or H.text("Place_picked")), left, at, inner, C.key) + 6
        local _, height = Draw.button(panel, H.text("ClearWay"), left, at, Way.clear, nil, inner)
        at = at + height + PAD
    end
    drawSigns(panel, left, at, inner)
end

function Page.render(panel, x, y, w, h)
    local side = math.floor(w * SIDE)
    local mapW, left, top = w - side - PAD, x, 0
    for _, layer in ipairs(LAYERS) do
        local width, height = Draw.button(panel, H.text("Layer_" .. layer), left, y, function() Page.layers[layer] = not Page.layers[layer] end,
            Page.layers[layer] and "on" or nil)
        left, top = left + width + 6, y + height + 10
    end
    local view, right = Page.view, x + mapW
    for _, button in ipairs({ { "+", function() view:zoom(2) end }, { "-", function() view:zoom(-2) end }, { H.text("ToMe"), function() view:goToMe() end } }) do
        local width = Draw.buttonSize(button[1])
        right = right - width
        Draw.button(panel, button[1], right, y, button[2])
        right = right - 6
    end
    panel:placeMap(x, top, mapW, y + h - top)
    drawSide(panel, x + mapW + PAD, y, side, h)
end

function Page.wheel() end
