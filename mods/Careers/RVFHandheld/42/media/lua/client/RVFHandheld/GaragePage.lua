require "RVFHandheld/List"
require "RVFHandheld/Work"

local H = RVFHandheld
local State, Draw, Look, Work = H.State, H.Draw, H.Look, H.Work
local C = Draw.color
if H.GaragePage then return end

local Page = { list = H.List.new() }
H.GaragePage = Page

local PAD, LIST_SHARE, MOST_PLAN = 16, 0.42, 620
local LOW, POOR = 25, 50
local METERS = { "fuel", "engine", "tires", "brakes", "battery" }

local function where(vehicle)
    if vehicle.missing then return H.text("NotThere") end
    return Work.whereTo(vehicle)
end

local function ago(vehicle)
    local hours = getGameTime():getWorldAgeHours() - vehicle.hour
    if hours < 1 then return H.text("SeenNow") end
    if hours < 48 then return H.text("SeenHours", tostring(math.floor(hours))) end
    return H.text("SeenDays", tostring(math.floor(hours / 24)))
end

function Page.vehicle()
    for _, vehicle in ipairs(Work.vehicles) do
        if vehicle.id == Page.selected then return vehicle end
    end
    return Work.vehicles[1]
end

local PLAN_ICONS = { car = "map-car", pickup = "job-tow", van = "map-truck", trailer = "job-haul" }

local function rows()
    local out, shown = {}, Page.vehicle()
    for _, vehicle in ipairs(Work.vehicles) do
        out[#out + 1] = { icon = PLAN_ICONS[Page.planOf(vehicle.script)], title = Work.vehicleName(vehicle.script), note = where(vehicle), right = vehicle.fuel and H.text("FuelLeft", tostring(vehicle.fuel)) or nil,
            below = ago(vehicle), isOn = vehicle == shown, isDim = vehicle.missing, action = function() Page.selected = vehicle.id end }
    end
    return out
end

local function meterColor(value)
    return value < LOW and C.warn or value < POOR and C.key or C.bright
end

local function drawMeters(panel, vehicle, x, y, w)
    local font = Look.fontHeight()
    for _, name in ipairs(METERS) do
        local value = vehicle[name]
        if value then
            value = math.floor(value)
            Draw.text(panel, H.text("meter_" .. name), x, y, C.dim)
            Draw.bar(panel, x + w * 0.3, y + 3, w * 0.55, font - 6, value / 100, meterColor(value))
            Draw.right(panel, value .. "%", x + w, y, meterColor(value))
            y = y + font + 12
        end
    end
    return y
end

local function advice(vehicle)
    local worst, lowest = nil, POOR
    for _, name in ipairs(METERS) do
        if vehicle[name] and vehicle[name] < lowest then worst, lowest = name, vehicle[name] end
    end
    return worst and H.text("tip_" .. worst) or H.text("tip_fine")
end

-- Where things sit on a plan 320 wide and 140 high, front to the right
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
local pictures = {}

function Page.planOf(script)
    for _, kind in ipairs(KINDS) do
        if script:find(kind[1], 1, true) then return kind[2] end
    end
    return "car"
end

local function drawPicture(panel, name, x, y, w, h, color)
    pictures[name] = pictures[name] or getTexture("media/ui/RVFHandheld/plan-" .. name .. ".png")
    if pictures[name] then panel:drawTextureScaled(pictures[name], x, y, w, h, 1, color.r, color.g, color.b) end
end

local function drawPart(panel, name, spot, value, x, y, scale)
    if not spot or not value then return end
    local px, py, radius = x + spot[1] * scale, y + spot[2] * scale, 10 * scale
    Draw.disc(panel, px, py, radius, C.ink)
    Draw.disc(panel, px, py, radius - 3, meterColor(value))
    Draw.icon(panel, "part-" .. name, px, py, radius * 1.3, C.ink)
end

local function drawPlan(panel, vehicle, x, y, w)
    local name, scale = Page.planOf(vehicle.script), w / PLAN_W
    local plan, wheels = PLANS[name], vehicle.wheels or {}
    local function wheel(value, at, top)
        if not at then return end
        Draw.rect(panel, x + at * scale - 2, y + top * scale - 2, WHEEL_W * scale + 4, WHEEL_H * scale + 4, C.ink)
        Draw.rect(panel, x + at * scale, y + top * scale, WHEEL_W * scale, WHEEL_H * scale, value and meterColor(value) or C.shade)
    end
    drawPicture(panel, name .. "-fill", x, y, w, PLAN_H * scale, vehicle.far and C.ink or C.lit)
    drawPicture(panel, name .. "-lines", x, y, w, PLAN_H * scale, vehicle.far and C.shade or C.half)
    wheel(wheels[1], plan.front, plan.top)
    wheel(wheels[2], plan.front, plan.bottom)
    wheel(wheels[3], plan.rear, plan.top)
    wheel(wheels[4], plan.rear, plan.bottom)
    for _, part in ipairs({ "engine", "battery", "fuel" }) do drawPart(panel, part, plan[part], vehicle[part], x, y, scale) end
    return y + PLAN_H * scale
end

local function drawVehicle(panel, vehicle, x, y, w)
    local big = UIFont.Large
    Draw.text(panel, Look.fit(Work.vehicleName(vehicle.script), w, big), x, y, C.bright, big)
    y = y + Look.fontHeight(big) + 6
    y = Draw.paragraph(panel, H.text("WhereWhen", where(vehicle), ago(vehicle)), x, y, w, C.dim) + PAD
    local plan = math.min(w, MOST_PLAN * Look.scale())
    y = drawPlan(panel, vehicle, x + (w - plan) / 2, y, plan) + PAD
    if vehicle.far then
        y = Draw.paragraph(panel, H.text((State.ranks["haul-a3"] or 0) > 0 and "TooFar" or "NeedsWalkAround"), x, y, w, C.text) + 8
        local perk = H.perkById["haul-a3"]
        local _, h = Draw.button(panel, H.text("ShowPerk"), x, y, function() panel:showPerk(perk) end, nil, w)
        y = y + h + PAD
    else
        y = drawMeters(panel, vehicle, x, y, w) + 4
        y = Draw.paragraph(panel, advice(vehicle), x, y, w, C.text) + PAD
    end
    local _, h = Draw.button(panel, H.text("ShowOnMap"), x, y, function() panel:showPlaceOnMap("vehicle", vehicle.id, vehicle) end, "key", w)
    y = y + h + 6
    _, h = Draw.button(panel, H.text("ForgetVehicle"), x, y, function() State.send("forgetVehicle", { id = vehicle.id }) end, nil, w)
    return y + h + PAD
end

local function drawBase(panel, x, y, w)
    Draw.text(panel, H.text("Base"), x, y, C.bright)
    y = y + Look.fontHeight() + 4
    y = Draw.paragraph(panel, Work.base and Work.whereTo(Work.base) or H.text("NoBase"), x, y, w, C.dim) + 6
    Draw.button(panel, H.text("SetBase"), x, y, function() State.send("setBase") end, nil, w)
end

function Page.render(panel, x, y, w, h)
    local left = math.floor(w * LIST_SHARE)
    local right, side = x + left + PAD, w - left - PAD
    Draw.text(panel, H.text("GarageHead"), x, y + 6, C.dim)
    local _, buttonH = Draw.buttonSize("A")
    local top = y + buttonH + PAD
    local list = rows()
    if #list == 0 then Draw.paragraph(panel, H.text("NoVehicles"), x, top, left, C.text) end
    Page.list:draw(panel, list, x, top, left, y + h - top)
    Draw.box(panel, right, y, side, h)
    local at, vehicle = y + PAD, Page.vehicle()
    if vehicle then at = drawVehicle(panel, vehicle, right + PAD, at, side - PAD * 2) end
    drawBase(panel, right + PAD, at, side - PAD * 2)
end

function Page.wheel(del)
    Page.list:wheel(del)
end
