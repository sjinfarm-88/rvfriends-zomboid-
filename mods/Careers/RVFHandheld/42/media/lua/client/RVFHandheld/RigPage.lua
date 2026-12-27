require "RVFHandheld/PageKit"

local H = RVFHandheld
local Draw, Glass, Pages, State, Work = H.Draw, H.Glass, H.Pages, H.State, H.Work
local C = Glass.color
if H.RigPage then return end

local Page = {}
H.RigPage = Page

local METERS = { "fuel", "engine", "tires", "brakes", "battery" }
local METER_ICONS = { fuel = "part-fuel", engine = "part-engine", tires = "tire", brakes = "brakes", battery = "part-battery" }
local PLAN_ICONS = { car = "map-car", pickup = "job-tow", van = "map-truck", trailer = "job-haul" }

local PLAN_W, PLAN_H = 320, 140
local WHEEL_W, WHEEL_H = 36, 13
local PLANS = {
    car = { front = 236, rear = 48, top = 23, bottom = 104, engine = { 254, 70 }, battery = { 280, 54 }, fuel = { 48, 70 } },
    pickup = { front = 244, rear = 48, top = 21, bottom = 106, engine = { 262, 70 }, battery = { 286, 56 }, fuel = { 144, 70 } },
    van = { front = 232, rear = 42, top = 18, bottom = 109, engine = { 284, 74 }, battery = { 284, 50 }, fuel = { 206, 70 } },
    trailer = { rear = 80, top = 20, bottom = 107 },
}
local KINDS = { { "Trailer", "trailer" }, { "PickUp", "pickup" }, { "Pickup", "pickup" }, { "Ranger", "pickup" }, { "Semi", "pickup" }, { "Van", "van" }, { "Bus", "van" },
    { "Coach", "van" }, { "Ambulance", "van" }, { "RV", "van" } }

local function planOf(script)
    for _, kind in ipairs(KINDS) do
        if script:find(kind[1], 1, true) then return kind[2] end
    end
    return "car"
end

local function ago(vehicle)
    local hours = getGameTime():getWorldAgeHours() - vehicle.hour
    if hours < 1 then return H.text("SeenNow") end
    if hours < 48 then return H.text("SeenHours", tostring(math.floor(hours))) end
    return H.text("SeenDays", tostring(math.floor(hours / 24)))
end

local function whereIs(vehicle)
    return vehicle.missing and H.text("NotThere") or Work.whereTo(vehicle)
end

function Page.open(panel, vehicle)
    Page.selected = vehicle.id
    panel:showPage("rig")
end

local function chosen()
    for _, vehicle in ipairs(Work.vehicles) do
        if vehicle.id == Page.selected then return vehicle end
    end
    return Work.vehicles[1]
end

local function rows()
    local out, shown = {}, chosen()
    for i, vehicle in ipairs(Work.vehicles) do
        out[i] = { icon = PLAN_ICONS[planOf(vehicle.script)], name = Work.vehicleName(vehicle.script):upper(), note = whereIs(vehicle):upper(), state = vehicle.fuel and H.text("FuelShort", tostring(vehicle.fuel)) or ago(vehicle):upper(),
            stateInk = vehicle.fuel and Pages.shareInk(vehicle.fuel / 100) or C.sub, isOn = vehicle == shown, action = function() Page.selected = vehicle.id end }
    end
    return out
end

local function tireItems(vehicle)
    local items = {}
    for i, value in ipairs(vehicle.wheels or {}) do items[i] = { icon = "tire", name = H.text("Tire" .. i), note = math.floor(value) .. "%", ink = Pages.shareInk(value / 100) } end
    if #items == 0 then items[1] = { icon = "tire", name = H.text("NoTires"), ink = C.line } end
    return items
end

local function worstOf(vehicle)
    local worst, low = nil, 50
    for _, name in ipairs(METERS) do
        if vehicle[name] and vehicle[name] < low then worst, low = name, vehicle[name] end
    end
    return worst
end

local pictures = {}

local function drawPicture(panel, name, x, y, w, h, ink)
    pictures[name] = pictures[name] or getTexture("media/ui/RVFHandheld/plan-" .. name .. ".png")
    if not pictures[name] then return end
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    panel:drawTextureScaled(pictures[name], left, top, wide, high, 1, ink.r, ink.g, ink.b)
end

local function drawPlan(panel, vehicle, x, y, w)
    local name, k = planOf(vehicle.script), w / PLAN_W
    local plan, wheels = PLANS[name], vehicle.wheels or {}
    drawPicture(panel, name .. "-fill", x, y, w, PLAN_H * k, vehicle.far and C.back or C.panel)
    drawPicture(panel, name .. "-lines", x, y, w, PLAN_H * k, vehicle.far and C.line or C.cool)
    local wheel = function(value, at, top)
        if not at then return end
        Glass.rect(panel, x + at * k - 2, y + top * k - 2, WHEEL_W * k + 4, WHEEL_H * k + 4, C.back)
        Glass.rect(panel, x + at * k, y + top * k, WHEEL_W * k, WHEEL_H * k, value and Pages.shareInk(value / 100) or C.line)
    end
    wheel(wheels[1], plan.front, plan.top)
    wheel(wheels[2], plan.front, plan.bottom)
    wheel(wheels[3], plan.rear, plan.top)
    wheel(wheels[4], plan.rear, plan.bottom)
    for _, part in ipairs({ "engine", "battery", "fuel" }) do
        local spot = plan[part]
        if spot and vehicle[part] then
            Glass.disc(panel, x + spot[1] * k, y + spot[2] * k, 11 * k, C.back)
            Glass.disc(panel, x + spot[1] * k, y + spot[2] * k, 9 * k, Pages.shareInk(vehicle[part] / 100))
            Glass.icon(panel, "part-" .. part, x + spot[1] * k, y + spot[2] * k, 13 * k, C.back)
        end
    end
    return y + PLAN_H * k
end

local GAUGE_FROM, GAUGE_TO = -120, 120

local function drawGauge(panel, name, value, cx, cy, radius)
    local ink = value and Pages.shareInk(value / 100) or C.line
    Glass.arc(panel, cx, cy, radius, GAUGE_FROM, GAUGE_TO, 10, C.line)
    if value and value > 0 then Glass.arc(panel, cx, cy, radius, GAUGE_FROM, GAUGE_FROM + (GAUGE_TO - GAUGE_FROM) * value / 100, 10, ink) end
    Glass.text(panel, "head", 30, value and tostring(math.floor(value)) or "-", cx, cy - 24, C.ink, "middle")
    Glass.text(panel, "head", 20, H.text("meter_" .. name):upper(), cx, cy + radius * 0.62, C.sub, "middle")
end

local function drawRig(vehicle)
    return function(panel, x, y, w, h)
        Glass.text(panel, "head", 36, Work.vehicleName(vehicle.script):upper(), x, y - 6, C.ink, nil, w)
        Glass.text(panel, "body", 23, H.text("WhereWhen", whereIs(vehicle), ago(vehicle)):upper(), x, y + 46, C.sub, nil, w)
        local plan = math.min(w, (h - 250) * PLAN_W / PLAN_H)
        drawPlan(panel, vehicle, x + (w - plan) / 2, y + 88, plan)
        if vehicle.far then
            Glass.paragraph(panel, "body", 25, H.text((State.ranks["haul-a3"] or 0) > 0 and "TooFar" or "NeedsWalkAround"), x, y + h - 120, w, C.high)
            return
        end
        local step = w / #METERS
        for i, name in ipairs(METERS) do drawGauge(panel, name, vehicle[name], x + step * (i - 0.5), y + h - 66, math.min(48, step / 2 - 8)) end
    end
end

local SOON = { r = 0.70, g = 0.40, b = 0.04 }

local function penFor(value)
    if value < 25 then return "pen_now", C.bad end
    if value < 50 then return "pen_soon", SOON end
    return "pen_good", C.pen
end

local function drawService(vehicle)
    return function(panel, x, y, w, h)
        Glass.paper(panel, x, y, w, h, true)
        local left, inner = x + 46, w - 92
        Glass.text(panel, "typed", 36, H.text("ServiceSheet"), left, y + 12, C.print, nil, inner)
        Glass.text(panel, "typed", 21, Work.vehicleName(vehicle.script) .. ", " .. ago(vehicle), left, y + 58, C.pen, nil, inner)
        Glass.rect(panel, left, y + 90, inner, 2, C.print)
        local plan = math.min(inner * 0.62, (h - 440) * PLAN_W / PLAN_H)
        local below = y + 100 + plan * PLAN_H / PLAN_W
        drawPicture(panel, planOf(vehicle.script) .. "-lines", x + (w - plan) / 2, y + 100, plan, plan * PLAN_H / PLAN_W, C.print)
        local worst, step = worstOf(vehicle), math.min(52, (y + h - 92 - below) / #METERS)
        for i, name in ipairs(METERS) do
            local top, value = below + 6 + (i - 1) * step, vehicle[name]
            Glass.icon(panel, METER_ICONS[name], left + 16, top + step / 2, 32, C.print)
            local wide = Glass.text(panel, "typed", 25, H.text("meter_" .. name), left + 44, top + step / 2 - 16, C.print, nil, inner * 0.44)
            local shown = value and math.floor(value) .. "%" or H.text("Unknown")
            local from, to = left + 52 + wide, left + inner - 120 - Glass.width(panel, "typed", 25, shown)
            for at = from, to, 12 do Glass.rect(panel, at, top + step / 2 + 9, 3, 3, C.print, 0.6) end
            Glass.text(panel, "typed", 25, shown, left + inner - 106, top + step / 2 - 16, C.print, "right")
            if value then
                local word, ink = penFor(value)
                local long = Glass.text(panel, "hand", 30, H.text(word), left + inner - 88, top + step / 2 - 22, ink)
                if name == worst then
                    for line = 0, 1 do Glass.line(panel, left + inner - 92, top + step / 2 + 17 + line * 5, left + inner - 84 + long, top + step / 2 + 14 + line * 5, 2.5, C.bad) end
                end
            end
        end
        Glass.paragraph(panel, "hand", 25, H.text(worst and "tip_" .. worst or "tip_fine"), left, y + h - 82, inner, worst and C.bad or C.pen, 2)
    end
end

local function drawNone(panel, x, y, w, h)
    Glass.icon(panel, "map-car", x + w / 2, y + h * 0.32, 130, C.line)
    Glass.paragraph(panel, "body", 25, H.text("NoVehicles"), x + w * 0.1, y + h * 0.5, w * 0.8, C.sub)
end

local function base()
    return { text = H.text("BaseHere"), run = function() State.send("setBase") end }
end

local function view(draw)
    return function(panel)
        local vehicle = chosen()
        local note = Work.base and H.text("BaseAt", Work.whereTo(Work.base)):upper() or H.text("NoBaseShort")
        if not vehicle then return { note = note, actions = { base() }, draw = drawNone } end
        local actions = { { text = H.text("ShowMap"), run = function() panel:showPlaceOnMap("vehicle", vehicle.id, vehicle) end } }
        if vehicle.far then actions[2] = { text = H.text("ShowSkill"), run = function() panel:showPerk(H.perkById["haul-a3"]) end } end
        actions[#actions + 1] = base()
        actions[#actions + 1] = { text = H.text("Forget"), run = function() State.send("forgetVehicle", { id = vehicle.id }) end }
        return { note = note, rows = rows(), sideTitle = H.text("Tires"), side = tireItems(vehicle), actions = actions, draw = draw(vehicle) }
    end
end

Pages.add("rig", { icon = "page-rig", asks = true, keys = { { id = "outside", view = view(drawRig) }, { id = "service", view = view(drawService) }, { id = "inside", later = "inside", icon = "inside" },
    { id = "enginebay", later = "enginebay", icon = "part-engine" }, { id = "stores", later = "stores", icon = "stores" }, { id = "paint", later = "paint", icon = "paint" },
    { id = "carkeys", later = "carkeys", icon = "carkeys" }, { id = "slips", later = "slips", icon = "print" } } })
