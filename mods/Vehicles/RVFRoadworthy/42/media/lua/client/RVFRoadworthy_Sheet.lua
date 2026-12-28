require "ISUI/ISUIElement"
require "RVFRoadworthy_Rig"

local R = RVFRW
local Rig = R.Rig

RVFRWSheet = ISUIElement:derive("RVFRWSheet")
local Sheet = RVFRWSheet
R.Sheet = Sheet

local WIDTH, HEIGHT = 2560, 1440
local ART_HEIGHT = 640
local GROUND = 610
local DRAWING = { x = 70, y = 250, w = 1660, h = 640, biggest = 1.15 }
local CALLOUT = { y = 186, w = 300, h = 66, gap = 14, most = 5 }
local LIST = { x = 80, y = 930, w = 1640, h = 430, top = 56, row = 90, rowW = 780, column = 805, rows = 4 }
local DETAIL = { x = 1770, y = 70, w = 710, h = 1290, pad = 34, button = 70, picture = 250 }
local SWAP = { x = 1055, y = 78, w = 330, h = 62 }
local STRIP = { x = 710, y = 78, w = 330, h = 62 }
local BINDER = { x = 1400, y = 78, w = 330, h = 62 }
local TOO_FAR = 12
local REFRESH_MS = 250
local BIG_TEXT_FROM = 0.9

local INK, QUIET = { 0.93, 0.91, 0.88 }, { 0.64, 0.64, 0.61 }
local PANEL, BUTTON_TEXT = { 0.086, 0.094, 0.102 }, { 0.1, 0.08, 0.03 }
local RED, AMBER, GREEN = { 0.94, 0.33, 0.25 }, { 0.94, 0.69, 0.3 }, { 0.58, 0.78, 0.52 }
local COLOURS = { leaking = RED, failed = RED, missing = RED, wornout = RED, worn = AMBER, overdue = RED, due = AMBER, woundback = AMBER, soon = AMBER, good = GREEN, offered = QUIET, unknown = QUIET }

local ART = {
    semi = { w = 830, back = 690, tanks = { 527, 487 }, leakFront = { 300, 480 }, leakRear = { 606, 487 }, wheel = { 752, 556 },
        chassis = { 192, 526 }, dryer = { 468, 554 }, compressor = { 218, 428 },
        battery = { 430, 470 }, hitch = { 694, 492 }, engine = { 262, 412 }, fuel = { 392, 538 }, cooling = { 118, 410 }, intake = { 272, 326 } },
    semitrailer = { w = 1000, pin = 20, fifthWheel = 110, back = 985, tanks = { 648, 505 }, leakRear = { 60, 440 }, wheel = { 856, 556 },
        legs = { 310, 540 } },
    truck = { w = 1010, back = 975, tanks = { 598, 515 }, leakFront = { 330, 484 }, leakRear = { 712, 518 }, wheel = { 770, 556 },
        chassis = { 196, 526 }, dryer = { 440, 554 }, compressor = { 214, 448 },
        battery = { 392, 470 }, engine = { 238, 412 }, fuel = { 366, 534 }, cooling = { 108, 420 }, intake = { 232, 344 } },
    bus = { w = 1150, back = 1120, tanks = { 622, 495 }, leakFront = { 360, 492 }, leakRear = { 744, 492 }, wheel = { 846, 556 },
        chassis = { 214, 526 }, dryer = { 560, 496 }, compressor = { 232, 434 },
        battery = { 300, 440 }, engine = { 226, 410 }, fuel = { 676, 548 }, cooling = { 107, 424 }, intake = { 206, 356 } },
    coach = { w = 1290, back = 1250, tanks = { 753, 483 }, leakFront = { 372, 484 }, leakRear = { 860, 484 }, wheel = { 962, 556 },
        chassis = { 250, 526 }, dryer = { 570, 484 }, compressor = { 1172, 444 }, roof = { 735, 132 }, slides = { 558, 154 }, waste = { 666, 494 }, freshTank = { 818, 494 },
        units = { 895, 125 }, batteries = { 400, 494 },
        battery = { 1044, 470 }, engine = { 1112, 432 }, fuel = { 528, 520 }, cooling = { 1226, 430 }, intake = { 1160, 356 } },
    armytruck = { w = 1040, back = 1010, tanks = { 491, 497 }, leakFront = { 300, 490 }, leakRear = { 640, 492 }, wheel = { 744, 556 },
        battery = { 400, 482 }, engine = { 240, 412 }, fuel = { 528, 552 }, cooling = { 108, 416 }, intake = { 258, 358 } },
    camper = { w = 860, pin = 30, back = 830, wheel = { 528, 568 },
        roof = { 600, 158 } },
    motorhome = { w = 1000, back = 970, chassis = { 214, 526 }, roof = { 600, 150 },
        wheel = { 716, 563 }, battery = { 148, 430 }, engine = { 199, 478 }, fuel = { 540, 526 }, cooling = { 94, 478 }, intake = { 224, 412 }, exhaust = { 608, 557 }, gearbox = { 336, 486 } },
    car = { w = 850, back = 812, towing = 0.76, wheel = { 640, 558 }, battery = { 152, 493 }, engine = { 196, 512 }, fuel = { 614, 526 }, cooling = { 102, 510 }, intake = { 202, 464 }, exhaust = { 728, 558 }, gearbox = { 316, 514 } },
    pickup = { w = 940, back = 912, towing = 0.8, wheel = { 724, 551 }, battery = { 150, 446 }, engine = { 206, 478 }, fuel = { 586, 522 }, cooling = { 104, 478 }, intake = { 220, 418 }, exhaust = { 582, 561 }, gearbox = { 336, 488 } },
    van = { w = 930, back = 900, towing = 0.8, wheel = { 716, 553 }, battery = { 150, 452 }, engine = { 204, 486 }, fuel = { 574, 522 }, cooling = { 98, 490 }, intake = { 230, 424 }, exhaust = { 545, 561 }, gearbox = { 338, 496 } },
    bigtrailer = { w = 900, pin = 30, back = 855, wheel = { 598, 568 } },
}

ART.dieselpickup = setmetatable({ like = "pickup" }, { __index = ART.pickup })
ART.dieselvan = setmetatable({ like = "van" }, { __index = ART.van })

local PICTURES = {
    pullEngine = { "lift", { "Leveler", 442, 62, INK }, { "Engine", 442, 120, AMBER }, { "HoistLegs", 442, 230, INK } },
    swap_mounts = { "mounts", { "Rubber", 442, 30, RED }, { "Weld", 442, 200, AMBER } },
    swap_firewall = { "firewall", { "Cardboard", 442, 14, INK }, { "Panel", 442, 170, AMBER } },
    swap_gearbox = { "gearbox", { "Clutches", 442, 14, AMBER }, { "Seal", 442, 180, RED }, { "Gears", 442, 236, INK } },
    swap_springs = { "springs", { "Spring", 442, 80, AMBER }, { "Jack", 442, 202, RED } },
    swap_cooling = { "radiator", { "Cap", 442, 20, AMBER }, { "DrainCock", 442, 232, AMBER } },
    swap_exhaust = { "exhaust", { "Hanger", 442, 60, INK }, { "Clamp", 442, 188, AMBER } },
    swap_fuel = { "fuellines", { "Supply", 442, 66, AMBER }, { "Return", 442, 236, INK } },
    swap_wiring = { "wires", { "Fuse", 442, 14, INK }, { "Harness", 442, 120, AMBER }, { "Ground", 442, 206, INK } },
    swap_start = { "oilgauge", { "OilGauge", 442, 34, AMBER }, { "Starter", 442, 105, INK } },
    airDrain = { "drain", { "Valve", 442, 180, AMBER }, { "Water", 442, 128, INK } },
    airLines = { "hose", { "Fitting", 136, 212, AMBER, true }, { "Leak", 304, 32, RED, true } },
    airLines_assisted = { "hose", { "Fitting", 136, 212, AMBER, true }, { "Leak", 304, 32, RED, true } },
    brakeAdjust = { "adjust", { "Nut", 442, 146, AMBER }, { "Travel", 235, 52, INK, true }, { "Chamber", 97, 214, QUIET, true } },
    brakeAdjust_electric = { "star", { "Star", 382, 196, AMBER }, { "Lining", 382, 78, INK } },
    linings = { "linings", { "Lining", 382, 70, AMBER }, { "Drum", 382, 36, INK } },
    hub = { "bearing", { "Bearing", 150, 10, AMBER, true }, { "Cup", 296, 12, INK, true }, { "Seal", 412, 52, RED, true } },
    bearings = { "bearing", { "Bearing", 150, 10, AMBER, true }, { "Cup", 296, 12, INK, true }, { "Seal", 412, 52, RED, true } },
    bearings_electric = { "bearing", { "Bearing", 150, 10, AMBER, true }, { "Cup", 296, 12, INK, true }, { "Seal", 412, 52, RED, true } },
    hubOil = { "hub", { "Plug", 442, 80, RED }, { "Line", 442, 170, INK } },
    magnets = { "magnet", { "Wire", 442, 40, GREEN }, { "Magnet", 442, 184, AMBER } },
    legs = { "legs", { "Fitting2", 442, 126, AMBER }, { "Crank", 430, 158, INK } },
    chassis = { "grease", { "Grease", 442, 34, RED }, { "Fitting2", 442, 196, AMBER } },
    dryer = { "dryer", { "Base", 442, 58, INK }, { "Cartridge", 442, 200, AMBER } },
    compressor = { "compressor", { "Valves", 442, 44, AMBER }, { "Rings", 442, 118, AMBER }, { "Crankcase", 442, 200, INK } },
    roof = { "roof", { "Vent", 442, 24, INK }, { "Bead", 442, 200, AMBER } },
    slideSeals = { "slides", { "Wall", 442, 20, INK }, { "Seal", 442, 114, AMBER } },
    waste = { "waste", { "Tank", 442, 48, INK }, { "Handle", 442, 130, AMBER } },
    freshTank = { "water", { "Bleach", 442, 32, AMBER }, { "Fresh", 442, 108, INK } },
    airFilters = { "filter", { "Filter", 442, 116, AMBER }, { "Grille", 442, 184, INK } },
    houseBatteries = { "battery", { "Clamp", 442, 18, AMBER }, { "Level", 442, 158, INK } },
    engineOil = { "oil", { "OilFilter", 442, 90, AMBER }, { "DrainPlug", 442, 222, AMBER } },
    fuelWater = { "separator", { "Fuel", 442, 146, AMBER }, { "Water", 442, 192, INK } },
    drainFuel = { "drainfuel", { "Fuel", 442, 90, AMBER }, { "DrainPlug", 442, 152, AMBER } },
    glowPlugs = { "glow", { "Connector", 442, 34, RED }, { "GlowPlug", 442, 112, AMBER } },
    exhaustFluid = { "exhaustfluid", { "ExhaustFluid", 442, 34, AMBER }, { "BlueCap", 442, 112, INK }, { "Fuel", 442, 186, AMBER } },
    treatFuel = { "additive", { "Additive", 442, 34, AMBER }, { "Tank2", 442, 146, INK } },
    clearWax = { "wax", { "Additive", 442, 82, AMBER }, { "FuelFilter", 442, 190, INK } },
    fitWarmer = { "warmer", { "Warmer", 442, 34, AMBER }, { "Cord", 442, 192, AMBER } },
    plugIn = { "cord", { "Cord", 268, 30, AMBER, true }, { "Outlet", 442, 126, INK } },
    fluidHolder = { "holder", { "Can", 442, 30, AMBER }, { "Holder", 442, 80, INK } },
    sprayFluid = { "holder", { "Can", 442, 30, AMBER }, { "Holder", 442, 80, INK } },
    fuelFilter = { "fuelfilter", { "Seal", 442, 84, RED }, { "FuelFilter", 442, 200, AMBER } },
    bleed = { "bleed", { "HandPump", 442, 160, INK }, { "BleedScrew", 442, 232, AMBER } },
    engineAir = { "airfilter", { "AirFilter", 442, 26, AMBER }, { "Housing", 442, 240, INK } },
    coolantTest = { "strip", { "Strip", 442, 20, INK }, { "Conditioner", 442, 161, RED } },
    coolant = { "radiator", { "Cap", 442, 20, AMBER }, { "DrainCock", 442, 232, AMBER } },
    coolantHose = { "coolhose", { "Clamp", 442, 52, AMBER }, { "Split", 442, 214, RED } },
    belts = { "belts", { "Belt", 442, 110, AMBER }, { "Pulley", 442, 214, INK } },
    engineOil_petrol = { "caroil", { "OilFilter", 442, 60, AMBER }, { "DrainPlug", 442, 210, AMBER } },
    fuelFilter_petrol = { "carfuel", { "Fitting", 442, 54, AMBER }, { "Arrow", 442, 204, INK } },
    engineAir_petrol = { "carair", { "Clips", 442, 44, INK }, { "AirFilter", 442, 114, AMBER } },
    coolant_petrol = { "radiator", { "Cap", 442, 20, AMBER }, { "DrainCock", 442, 232, AMBER } },
    coolantHose_petrol = { "coolhose", { "Clamp", 442, 52, AMBER }, { "Split", 442, 214, RED } },
    belts_petrol = { "belts", { "Belt", 442, 110, AMBER }, { "Pulley", 442, 214, INK } },
    ignition = { "plug", { "PlugWire", 442, 34, RED }, { "Distributor", 442, 100, INK }, { "SparkPlug", 442, 204, AMBER } },
    timingBelt = { "timing", { "Marks", 442, 34, RED }, { "Belt", 442, 100, AMBER }, { "Tensioner", 442, 190, INK } },
    gearboxFluid = { "gearoil", { "FluidFilter", 442, 56, AMBER }, { "Gasket", 442, 105, AMBER }, { "Pan", 442, 166, RED } },
    gearbox = { "gearbox", { "Clutches", 442, 14, AMBER }, { "Seal", 442, 180, RED }, { "Gears", 442, 236, INK } },
    turbo = { "turbo", { "Bearings", 442, 34, AMBER }, { "TurboWheel", 442, 222, INK } },
    alternator = { "alternator", { "AdjustBolt", 442, 20, AMBER }, { "BatteryOff", 442, 46, RED }, { "Belt", 442, 200, AMBER } },
    starter = { "starter", { "BatteryOff", 442, 30, RED }, { "RingGear", 442, 126, INK }, { "StarterBolts", 442, 222, AMBER } },
    tapStarter = { "tap", { "NotHere", 146, 14, RED }, { "Hammer", 442, 56, INK }, { "TapHere", 442, 206, AMBER } },
    waterPump = { "waterpump", { "Gasket", 442, 26, RED }, { "Pulley", 442, 104, INK }, { "WeepHole", 442, 214, GREEN } },
    fuelPump = { "fuelpump", { "LockRing", 442, 40, AMBER }, { "Seal", 442, 84, RED }, { "Pump", 442, 146, AMBER }, { "Strainer", 442, 212, INK } },
    radiatorSolder = { "solder", { "BrightMetal", 442, 46, AMBER }, { "Solder", 442, 150, INK }, { "Flame", 442, 216, INK } },
    radiator = { "radiator", { "Cap", 442, 20, AMBER }, { "DrainCock", 442, 232, AMBER } },
    topUp = { "topup", { "Cap", 442, 128, AMBER }, { "FullMark", 442, 190, INK } },
    rebuildAlternator = { "brushes", { "Bearing", 442, 34, AMBER }, { "BrushPin", 442, 166, INK }, { "Brushes", 442, 226, AMBER } },
    brakePads = { "pads", { "Caliper", 442, 8, INK }, { "Pad", 442, 114, AMBER }, { "Squealer", 442, 204, RED } },
    tireRotation = { "rotate", { "RearTires", 442, 22, INK }, { "FrontTires", 442, 210, AMBER } },
    batteryTerminals = { "terminals", { "Crust", 442, 16, GREEN }, { "BakingSoda", 442, 132, AMBER }, { "BlackFirst", 442, 208, INK } },
    hitchPlate = { "hitch", { "Grease", 442, 14, AMBER }, { "Jaws", 442, 102, RED } },
    cage = { "cage", { "Bolt", 462, 22, AMBER }, { "Spring", 462, 232, INK } },
    uncage = { "cage", { "Bolt", 462, 22, AMBER }, { "Spring", 462, 232, INK } },
}
PICTURES.refitEngine, PICTURES.swap_out, PICTURES.swap_fit = PICTURES.pullEngine, PICTURES.pullEngine, PICTURES.pullEngine
for _, id in ipairs(R.Salvage.ORDER) do PICTURES[R.Salvage.PARTS[id].take] = PICTURES[id] end
PICTURES.mountWeld, PICTURES.rebuildStarter, PICTURES.exhaustPatch, PICTURES.sensor = PICTURES.swap_mounts, PICTURES.rebuildAlternator, PICTURES.swap_exhaust, PICTURES.swap_wiring

local LAYERS = { wheel = "_brakes", chassis = "_chassis", dryer = "_dryer", compressor = "_compressor", legs = "_legs", roof = "_roof", slides = "_slides", waste = "_waste",
    freshTank = "_freshTank", units = "_units", batteries = "_batteries", engine = "_engine", fuel = "_fuel", cooling = "_cooling", intake = "_intake", gearbox = "_gearbox",
    battery = "_battery", hitch = "_hitch", exhaust = "_exhaust" }

local function text(key, ...)
    return getText("IGUI_RVFRoadworthy_" .. key, ...)
end

local function art(name)
    return getTexture("media/ui/RVFRoadworthy/rvfr_" .. name .. ".png")
end

local function inside(box, x, y)
    return box and x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h
end

function Sheet:fill(x, y, w, h, colour, alpha)
    self:drawRect(x, y, w, h, alpha, colour[1], colour[2], colour[3])
end

function Sheet:quarter(name, x, y, r, right, bottom, colour, alpha)
    local x1, x2 = right and x + r or x, right and x or x + r
    local y1, y2 = bottom and y + r or y, bottom and y or y + r
    self.javaObject:DrawTexture(art(name), x1, y1, x2, y1, x2, y2, x1, y2, colour[1], colour[2], colour[3], alpha)
end

function Sheet:corners(name, x, y, w, h, r, colour, alpha)
    self:quarter(name, x, y, r, false, false, colour, alpha)
    self:quarter(name, x + w - r, y, r, true, false, colour, alpha)
    self:quarter(name, x, y + h - r, r, false, true, colour, alpha)
    self:quarter(name, x + w - r, y + h - r, r, true, true, colour, alpha)
end

function Sheet:rounded(x, y, w, h, r, colour, alpha)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    r = math.floor(math.min(r, w / 2, h / 2))
    self:corners("corner", x, y, w, h, r, colour, alpha)
    self:fill(x + r, y, w - 2 * r, h, colour, alpha)
    self:fill(x, y + r, r, h - 2 * r, colour, alpha)
    self:fill(x + w - r, y + r, r, h - 2 * r, colour, alpha)
end

function Sheet:outline(x, y, w, h, r, colour)
    x, y, w, h, r = math.floor(x), math.floor(y), math.floor(w), math.floor(h), math.floor(r)
    self:corners("edge", x, y, w, h, r, colour, 1)
    self:fill(x + r, y, w - 2 * r, 2, colour, 1)
    self:fill(x + r, y + h - 2, w - 2 * r, 2, colour, 1)
    self:fill(x, y + r, 2, h - 2 * r, colour, 1)
    self:fill(x + w - 2, y + r, 2, h - 2 * r, colour, 1)
end

function Sheet:panel(box, alpha)
    self:rounded(box.x, box.y, box.w, box.h, 10 * self.scale, PANEL, alpha)
    self:fill(box.x + 10 * self.scale, box.y, box.w - 20 * self.scale, 1, INK, 0.25)
end

function Sheet:bar(x, y, w, h, entry)
    self:rounded(x, y, w, h, h / 2, INK, 0.12)
    if entry.state == "offered" or entry.state == "unknown" or entry.seen == 0 then return end
    self:rounded(x, y, math.max(h, w * math.min(1, entry.seen or entry.rank)), h, h / 2, COLOURS[entry.state], 1)
end

function Sheet:write(string, x, y, font, colour, align)
    local draw = align == "right" and self.drawTextRight or align == "centre" and self.drawTextCentre or self.drawText
    draw(self, string, math.floor(x), math.floor(y), colour[1], colour[2], colour[3], 1, font)
end

local function wide(string, font)
    return getTextManager():MeasureStringX(font, string)
end

local function tall(font)
    return getTextManager():getFontHeight(font)
end

function Sheet:short(string, font, room)
    if wide(string, font) <= room then return string end
    local key = room .. "|" .. string
    if not self.shortened[key] then
        local cut = #string
        while cut > 1 and wide(string.sub(string, 1, cut) .. "...", font) > room do cut = cut - 1 end
        self.shortened[key] = string.sub(string, 1, cut) .. "..."
    end
    return self.shortened[key]
end

function Sheet:lines(string, font, room)
    local key = math.floor(room) .. "|" .. string
    if self.wrapped[key] then return self.wrapped[key] end
    local list, line = {}, ""
    for word in string.gmatch(string, "%S+") do
        local longer = line == "" and word or line .. " " .. word
        if line ~= "" and wide(longer, font) > room then
            list[#list + 1] = line
            longer = word
        end
        line = longer
    end
    list[#list + 1] = line
    self.wrapped[key] = list
    return list
end

function Sheet:box(area)
    local s = self.scale
    return { x = self.left + area.x * s, y = self.top + area.y * s, w = area.w * s, h = area.h * s }
end

function Sheet:layout()
    local w, h = getCore():getScreenWidth(), getCore():getScreenHeight()
    if w == self.width and h == self.height and self.scale then return end
    self:setWidth(w)
    self:setHeight(h)
    self.scale = math.min(w / WIDTH, h / HEIGHT)
    self.left, self.top = (w - WIDTH * self.scale) / 2, (h - HEIGHT * self.scale) / 2
    self.wrapped, self.shortened = {}, {}
    local big = self.scale >= BIG_TEXT_FROM
    self.title, self.body, self.small = big and UIFont.Large or UIFont.Medium, big and UIFont.Medium or UIFont.Small, UIFont.Small
end

function Sheet:chosenEntry()
    for _, entry in ipairs(self.work) do
        if entry.key == self.chosen then return entry end
    end
    return self.work[1]
end

function Sheet:refresh()
    local ms = getTimestampMs()
    if self.readAt and ms - self.readAt < REFRESH_MS then return end
    self.readAt = ms
    self.vehicles = Rig.vehicles(self.vehicle)
    self.work = Rig.work(self.vehicles, self.player, self.strip)
    self.name, self.facts = Rig.headline(self.vehicles)
    local entry = self:chosenEntry()
    if not entry then return end
    self.chosen = entry.key
    self.detail = {
        effect = Rig.effect(entry), needs = Rig.needs(entry, self.player), banked = Rig.banked(entry),
        practice = Rig.practice(entry, self.player), tools = Rig.tools(entry),
    }
    self.detail.steps, self.detail.unread = Rig.steps(entry, self.player)
    self.detail.time, self.detail.real = Rig.time(entry)
end

function Sheet:arrange()
    local at, from, to, x, behind = {}, 0, 0, 0, nil
    for i, vehicle in ipairs(self.vehicles) do
        local drawing = ART[R.kindOf(vehicle)]
        if drawing then
            local overlap = x > 0 and (behind == "semi" and drawing.fifthWheel or drawing.pin) or 0
            local size = #self.vehicles > 1 and drawing.towing or 1
            at[i] = { x = x - overlap, art = drawing, size = size, kind = drawing.like or R.kindOf(vehicle), snap = R.Client.of(vehicle) }
            behind = at[i].kind
            from, to = math.min(from, at[i].x), math.max(to, at[i].x + drawing.w * size)
            x = at[i].x + drawing.back * size
        end
    end
    local area = self:box(DRAWING)
    local size = math.min(area.w / math.max(1, to - from), DRAWING.biggest * self.scale)
    self.places, self.size = at, size
    self.drawX = area.x + (area.w - (to - from) * size) / 2 - from * size
    self.drawY = area.y + (area.h - ART_HEIGHT * size) / 2 + (area.h / size - ART_HEIGHT) * size / 2
end

function Sheet:layer(name, place, colour)
    local size = place.size * self.size
    self:drawTextureScaled(art(name), self.drawX + place.x * self.size, self.drawY + GROUND * (1 - place.size) * self.size,
        place.art.w * size, ART_HEIGHT * size, 1, colour[1], colour[2], colour[3])
end

local WHITE = { 1, 1, 1 }

local function lineColour(leak, snap)
    return leak and RED or snap.lowAir and AMBER or GREEN
end

local function worst(work, index, id)
    for _, entry in ipairs(work) do
        if entry.index == index and entry.id == id then return COLOURS[entry.state] end
    end
    return GREEN
end

function Sheet:drawVehicle(index)
    local place = self.places[index]
    local kind, snap = place.kind, place.snap
    self:layer(kind, place, WHITE)
    if not snap then return end
    if place.art.leakFront then self:layer(kind .. "_front", place, lineColour(snap.leakFront, snap)) end
    if place.art.wheel and R.KINDS[kind].brakes ~= "hydraulic" then self:layer(kind .. "_rear", place, lineColour(snap.leakRear, snap)) end
    if place.art.tanks then self:layer(kind .. "_tanks", place, worst(self.work, index, "airDrain")) end
    local chosen, drawn = self:chosenEntry(), {}
    for _, entry in ipairs(self.work) do
        local layer = LAYERS[entry.place]
        if entry.index == index and layer and not drawn[layer] and (entry.rank >= 1 or entry == chosen) then
            drawn[layer] = true
            self:layer(kind .. layer, place, COLOURS[entry.state])
        end
    end
end

function Sheet:spot(entry)
    local place = self.places[entry.index]
    local at = place and place.art[entry.place]
    if not at then return nil end
    return self.drawX + (place.x + at[1] * place.size) * self.size, self.drawY + (GROUND - (GROUND - at[2]) * place.size) * self.size
end

function Sheet:chooseCallouts()
    local chosen, list = self:chosenEntry(), {}
    for _, entry in ipairs(self.work) do
        if #list < CALLOUT.most and (entry == chosen or entry.rank >= 1 and #list < CALLOUT.most - 1) then
            local x, y = self:spot(entry)
            if x then list[#list + 1] = { entry = entry, spotX = x, spotY = y } end
        end
    end
    table.sort(list, function(a, b)
        if a.spotX ~= b.spotX then return a.spotX < b.spotX end
        return a.entry.order < b.entry.order
    end)
    return list
end

function Sheet:drawCallouts()
    local s, area = self.scale, self:box(DRAWING)
    local list = self:chooseCallouts()
    local w, step = CALLOUT.w * s, (CALLOUT.w + CALLOUT.gap) * s
    local free = area.x
    for i, box in ipairs(list) do
        local last = area.x + area.w - w - (#list - i) * step
        box.x = math.max(free, math.min(last, box.spotX - w / 2))
        box.y, box.w, box.h = self.top + CALLOUT.y * s, w, CALLOUT.h * s
        free = box.x + step
    end
    for _, box in ipairs(list) do
        local colour = COLOURS[box.entry.state]
        self:drawLine(art("dot"), math.max(box.x + 20 * s, math.min(box.x + w - 20 * s, box.spotX)), box.y + box.h, box.spotX, box.spotY,
            2, 0.9, colour[1], colour[2], colour[3])
        self:drawTextureScaled(art("spot"), box.spotX - 11 * s, box.spotY - 11 * s, 22 * s, 22 * s, 1, colour[1], colour[2], colour[3])
    end
    for _, box in ipairs(list) do self:drawCallout(box) end
    self.callouts = list
end

function Sheet:drawCallout(box)
    local s, entry = self.scale, box.entry
    local colour = COLOURS[entry.state]
    self:rounded(box.x, box.y, box.w, box.h, 8 * s, PANEL, 0.95)
    self:fill(box.x, box.y + 10 * s, math.max(2, 4 * s), box.h - 20 * s, colour, 1)
    local gap = (box.h - 2 * tall(self.small)) / 3
    local room = box.w - 32 * s
    self:write(self:short(entry.name, self.small, room), box.x + 18 * s, box.y + gap, self.small, INK)
    self:write(self:short(entry.note, self.small, room), box.x + 18 * s, box.y + 2 * gap + tall(self.small), self.small, colour)
    if entry == self:chosenEntry() then self:outline(box.x, box.y, box.w, box.h, 8 * s, colour) end
end

function Sheet:drawWork()
    local s, area = self.scale, self:box(LIST)
    self:panel(area, 0.86)
    self:write(text(self.strip and "Strippable" or "Sorted"), area.x + 34 * s, area.y + 18 * s, self.small, AMBER)
    local shown = LIST.rows * 2
    self.scroll = math.max(0, math.min(self.scroll, math.ceil((#self.work - shown) / 2)))
    if #self.work > shown then
        self:write(text("More", tostring(#self.work - shown)), area.x + area.w - 34 * s, area.y + 18 * s, self.small, QUIET, "right")
    end
    self.rows = {}
    for i = 1, shown do
        local entry = self.work[i + self.scroll * 2]
        if not entry then break end
        local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local box = {
            x = area.x + (22 + column * LIST.column) * s, y = area.y + (LIST.top + row * LIST.row) * s,
            w = LIST.rowW * s, h = (LIST.row - 6) * s, entry = entry,
        }
        self.rows[i] = box
        self:drawRow(box)
    end
end

function Sheet:drawRow(box)
    local s, entry = self.scale, box.entry
    local colour = COLOURS[entry.state]
    if entry == self:chosenEntry() then
        self:rounded(box.x, box.y, box.w, box.h, 8 * s, AMBER, 0.16)
        self:outline(box.x, box.y, box.w, box.h, 8 * s, AMBER)
    elseif inside(box, self:getMouseX(), self:getMouseY()) then
        self:rounded(box.x, box.y, box.w, box.h, 8 * s, INK, 0.07)
    end
    local icon = 60 * s
    self:drawTextureScaledAspect(R.icon(entry.job.icon), box.x + 12 * s, box.y + (box.h - icon) / 2, icon, icon, 1, 1, 1, 1)
    local x, right, thick = box.x + 90 * s, box.x + box.w - 18 * s, math.max(4, 8 * s)
    local gap = math.max(0, (box.h - tall(self.body) - tall(self.small) - thick) / 4)
    local word = text("State_" .. entry.state)
    local y = box.y + gap
    self:write(self:short(entry.name, self.body, right - x - wide(word, self.small) - 16 * s), x, y, self.body, INK)
    self:write(word, right, y + (tall(self.body) - tall(self.small)) / 2, self.small, colour, "right")
    y = y + tall(self.body) + gap
    self:bar(x, y, right - x, thick, entry)
    local said = #self.vehicles > 1 and entry.owner .. ": " .. entry.note or entry.note
    self:write(self:short(said, self.small, right - x), x, y + thick + gap, self.small, QUIET)
end

function Sheet:heading(key, x, y)
    self:write(text(key), x, y, self.small, AMBER)
    return y + tall(self.small) + 6 * self.scale
end

function Sheet:paragraph(string, x, y, room, font, colour)
    for _, line in ipairs(self:lines(string, font, room)) do
        self:write(line, x, y, font, colour)
        y = y + tall(font)
    end
    return y
end

function Sheet:drawNeed(need, x, y, w)
    local s = self.scale
    local h = math.max(46 * s, tall(self.body) + 8)
    self:rounded(x, y, w, h, 6 * s, INK, 0.06)
    self:fill(x, y, math.max(2, 4 * s), h, need.have and GREEN or RED, 1)
    if need.icon then self:drawTextureScaledAspect(need.icon, x + 14 * s, y + 3 * s, h - 6 * s, h - 6 * s, need.have and 1 or 0.45, 1, 1, 1) end
    local had = need.partly and "UsesSome" or need.usedUp and "UsedUp" or need.type and "YouHave" or need.read and "YouRead" or "YouKnow"
    local word = need.said or text(need.have and had or need.type and "Missing" or need.read and "NotRead" or "TooLow")
    local from = x + (need.icon and 26 * s + h or 18 * s)
    self:write(self:short(need.name, self.body, x + w - from - wide(word, self.small) - 30 * s), from, y + (h - tall(self.body)) / 2, self.body, INK)
    self:write(word, x + w - 16 * s, y + (h - tall(self.small)) / 2, self.small, need.have and QUIET or RED, "right")
    return y + h + 6 * s
end

function Sheet:drawTools(tools, x, y, w)
    local s = self.scale
    local h, right = math.max(40 * s, tall(self.small) + 8), x + w
    local at = x
    for _, tool in ipairs(tools) do
        local wideness = h + wide(tool.saves, self.small) + 16 * s
        if at + wideness > right then at, y = x, y + h + 6 * s end
        self:rounded(at, y, wideness, h, 6 * s, GREEN, 0.14)
        self:drawTextureScaledAspect(tool.icon, at + 5 * s, y + 4 * s, h - 8 * s, h - 8 * s, 1, 1, 1, 1)
        self:write(tool.saves, at + h + 4 * s, y + (h - tall(self.small)) / 2, self.small, GREEN)
        if inside({ x = at, y = y, w = wideness, h = h }, self:getMouseX(), self:getMouseY()) then self.hint = { tool.name, at, y + h + 4 * s } end
        at = at + wideness + 8 * s
    end
    return y + h
end

function Sheet:drawHint()
    local hint, s = self.hint, self.scale
    self.hint = nil
    if not hint then return end
    local w, h = wide(hint[1], self.small) + 20 * s, tall(self.small) + 12 * s
    local x = math.min(hint[2], self.width - w - 8)
    self:rounded(x, hint[3], w, h, 6 * s, { 0.03, 0.035, 0.04 }, 1)
    self:write(hint[1], x + 10 * s, hint[3] + 6 * s, self.small, INK)
end

function Sheet:drawPicture(entry, x, y, w)
    local picture = PICTURES[entry.words]
    if not picture then return end
    local size = w / 642
    self:drawTextureScaled(art("how_" .. picture[1]), x, y, w, DETAIL.picture * size, 1, 1, 1, 1)
    for i = 2, #picture do
        local word = picture[i]
        self:write(text("Word_" .. word[1]), x + word[2] * size, y + word[3] * size - tall(self.small) / 2, self.small, word[4], word[5] and "centre")
    end
end

function Sheet:drawButton(entry, x, y, w)
    local s, h = self.scale, DETAIL.button * self.scale
    self.button = { x = x, y = y, w = w, h = h }
    local ready = entry.job.enabled
    local hot = ready and inside(self.button, self:getMouseX(), self:getMouseY())
    self:rounded(x, y, w, h, 8 * s, ready and AMBER or INK, ready and (hot and 1 or 0.9) or 0.1)
    local word = self:short(ready and text("DoIt") or entry.job.why, self.body, w - 24 * s)
    self:write(word, x + w / 2, y + (h - tall(self.body)) / 2, self.body, ready and BUTTON_TEXT or QUIET, "centre")
end

function Sheet:drawDetail()
    local s, area, entry = self.scale, self:box(DETAIL), self:chosenEntry()
    self:panel(area, 0.92)
    local x, w, y = area.x + DETAIL.pad * s, area.w - 2 * DETAIL.pad * s, area.y + 28 * s
    local colour, detail = COLOURS[entry.state], self.detail
    local word = text("State_" .. entry.state)
    local pill = wide(word, self.small) + 36 * s
    local pillH = tall(self.small) + 14 * s
    self:rounded(x + w - pill, y, pill, pillH, pillH / 2, colour, 1)
    self:write(word, x + w - pill / 2, y + 7 * s, self.small, BUTTON_TEXT, "centre")
    self:write(self:short(entry.name, self.title, w - pill - 16 * s), x, y, self.title, INK)
    y = y + tall(self.title) + 4 * s
    self:write(self:short(entry.owner, self.body, w), x, y, self.body, QUIET)
    y = y + tall(self.body) + 16 * s
    self:bar(x, y, w, 12 * s, entry)
    y = y + 20 * s
    self:write(self:short(entry.note, self.small, w), x, y, self.small, INK)
    y = self:heading("Effect", x, y + tall(self.small) + 22 * s)
    y = self:paragraph(detail.effect, x, y, w, self.body, entry.job.danger and RED or INK)
    y = self:heading("YouNeed", x, y + 22 * s)
    if #detail.needs == 0 then y = self:paragraph(text("ByHand"), x, y, w, self.body, INK) end
    for _, need in ipairs(detail.needs) do y = self:drawNeed(need, x, y, w) end
    y = self:heading("HowLong", x, y + 18 * s)
    y = self:paragraph(detail.time, x, y, w, self.body, INK)
    y = self:paragraph(detail.banked and detail.real .. " " .. detail.banked or detail.real, x, y, w, self.small, QUIET)
    if #detail.tools > 0 then y = self:drawTools(detail.tools, x, y + 10 * s, w) end
    if detail.practice then y = self:paragraph(detail.practice, x, y + 6 * s, w, self.small, GREEN) end
    y = self:heading("HowTo", x, y + 22 * s)
    if detail.unread then y = self:paragraph(detail.unread, x, y, w, self.body, INK) end
    for i, step in ipairs(detail.steps) do y = self:drawStep(i, step, x, y, w) end
    local bottom = area.y + area.h - (DETAIL.button + 34) * s
    local high = DETAIL.picture * w / 642
    if y + high + 12 * s <= bottom then self:drawPicture(entry, x, bottom - high - 20 * s, w) end
    self:drawButton(entry, x, bottom, w)
end

function Sheet:drawStep(number, step, x, y, w)
    local s, size = self.scale, math.max(24 * self.scale, tall(self.small) + 4)
    self:rounded(x, y, size, size, size / 2, INK, 0.12)
    self:write(tostring(number), x + size / 2, y + (size - tall(self.small)) / 2, self.small, INK, "centre")
    local ends = self:paragraph(step, x + size + 14 * s, y + (size - tall(self.body)) / 2, w - size - 14 * s, self.body, INK)
    return math.max(y + size, ends) + 8 * s
end

function Sheet:drawClose()
    local s = self.scale
    local size = 44 * s
    self.cross = { x = self.left + (WIDTH - 62) * s, y = self.top + 14 * s, w = size, h = size }
    local hot = inside(self.cross, self:getMouseX(), self:getMouseY())
    self:drawTextureScaled(art("close"), self.cross.x, self.cross.y, size, size, hot and 1 or 0.65, 1, 1, 1)
end

function Sheet:drawTopButton(area, word)
    local s, box = self.scale, self:box(area)
    local hot = inside(box, self:getMouseX(), self:getMouseY())
    self:rounded(box.x, box.y, box.w, box.h, 8 * s, PANEL, 0.92)
    self:outline(box.x, box.y, box.w, box.h, 8 * s, hot and AMBER or QUIET)
    self:write(text(word), box.x + box.w / 2, box.y + (box.h - tall(self.body)) / 2, self.body, hot and AMBER or INK, "centre")
    return box
end

function Sheet:swappable()
    for _, vehicle in ipairs(self.vehicles) do
        if R.Swap.engines(vehicle) and R.Client.of(vehicle) then return vehicle end
    end
    return nil
end

function Sheet:strippable()
    for _, vehicle in ipairs(self.vehicles) do
        if #R.Menu.jobs(vehicle, self.player, nil, true) > 0 then return true end
    end
    return false
end

function Sheet:prerender()
    self:layout()
    self:refresh()
    self:fill(0, 0, self.width, self.height, { 0.02, 0.025, 0.03 }, 0.84)
end

function Sheet:render()
    if not self.work then return end
    local s = self.scale
    local x = self.left + 110 * s
    self:write(self:short(self.name, self.title, ((self:swappable() and STRIP.x or SWAP.x) - 140) * s), x, self.top + 62 * s, self.title, INK)
    self:write(self.facts, x, self.top + 62 * s + tall(self.title) + 4 * s, self.body, QUIET)
    self:arrange()
    for i = #self.vehicles, 1, -1 do
        if self.places[i] then self:drawVehicle(i) end
    end
    self:drawClose()
    self.binder = self:drawTopButton(BINDER, "OpenBinder")
    self.swap = self:swappable() and self:drawTopButton(SWAP, "OpenSwap") or nil
    self.stripper = (self.strip or self:strippable()) and self:drawTopButton(self.swap and STRIP or SWAP, self.strip and "OpenService" or "OpenStrip") or nil
    if #self.work == 0 then return end
    self:drawCallouts()
    self:drawWork()
    self:drawDetail()
    self:drawHint()
end

function Sheet:update()
    ISUIElement.update(self)
    if self.player:isDead() or self.player:getVehicle() or not Rig.near({ self.vehicle }, self.player, TOO_FAR) then self:close() end
end

function Sheet:onMouseDown(x, y)
    if inside(self.cross, x, y) then
        self:close()
        return true
    end
    if inside(self.binder, x, y) then
        R.Binder.show(self.player, self.vehicle, self.work and self:chosenEntry())
        return true
    end
    if inside(self.swap, x, y) then
        R.SwapSheet.show(self.player, self:swappable())
        return true
    end
    if inside(self.stripper, x, y) then
        self.strip, self.scroll, self.chosen, self.readAt = not self.strip, 0, nil, nil
        return true
    end
    for _, list in ipairs({ self.callouts or {}, self.rows or {} }) do
        for _, box in ipairs(list) do
            if inside(box, x, y) then
                self.chosen, self.readAt = box.entry.key, nil
                return true
            end
        end
    end
    local entry = self.work and self:chosenEntry()
    if entry and entry.job.enabled and inside(self.button, x, y) then
        self:close()
        R.Menu.start(self.player, entry.vehicle, entry.id)
    end
    return true
end

function Sheet:onMouseUp() return true end
function Sheet:onRightMouseDown() return true end
function Sheet:onRightMouseUp()
    self:close()
    return true
end

function Sheet:onMouseWheel(turn)
    self.scroll = self.scroll + (turn > 0 and 1 or -1)
    return true
end

function Sheet:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

function Sheet:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:close() end
end

function Sheet:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if Sheet.open == self then Sheet.open = nil end
end

function Sheet:new(player, vehicle, strip)
    local o = ISUIElement.new(self, 0, 0, getCore():getScreenWidth(), getCore():getScreenHeight())
    o.player, o.vehicle, o.scroll, o.strip = player, vehicle, 0, strip
    -- Forced by Viewpoint Interface: only a window with moveWithMouse frees the cursor
    o.moveWithMouse = true
    return o
end

function Sheet.put(window)
    if Sheet.open then Sheet.open:close() end
    window:initialise()
    window:instantiate()
    window:setWantKeyEvents(true)
    window:addToUIManager()
    window:setAlwaysOnTop(true)
    Sheet.open = window
    return window
end

function Sheet.show(player, vehicle, strip)
    return Sheet.put(Sheet:new(player, vehicle, strip))
end
