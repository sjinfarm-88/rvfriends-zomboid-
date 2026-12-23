require "RVFRoadworthy_Sheet"

-- The shop binder: the vehicle's service log on the left, the manuals the player has read on the right
local R = RVFRoadworthy
local Jobs, Log, Rig, Sheet = R.Jobs, R.Log, R.Rig, R.Sheet
RVFRoadworthyBinder = Sheet:derive("RVFRoadworthyBinder")
local Binder = RVFRoadworthyBinder
R.Binder = Binder

local COVER = { x = 171, y = 40, w = 2200, h = 1360 }
local LOG = { x = 211, y = 80, w = 1044, h = 1280 }
local PAGE = { x = 1304, y = 80, w = 956, h = 1280 }
local RINGS = { x = 1224, y = 200, w = 112, h = 1040 }
local STAMP = { x = 480, y = 850, w = 616, h = 200 }
local TAB = { x = 2254, y = 100, w = 80, h = 198, step = 208 }
local NAME = { x = 58, y = 149, w = 600, h = 70 }
local MILES = { x = 692, y = 149 }
local COVER_OF_UNREAD = { x = 1586, y = 280, w = 390, h = 512 }
local ROWS = { y = 291, h = 57.33, count = 13 }
local COLUMNS = { day = { 62, 112 }, miles = { 185, 130 }, work = { 324, 344 }, parts = { 681, 150 }, by = { 844, 106 } }
local DUE = { x = 68, y = 1087, w = 440, h = 36, count = 6 }
local FOOT = { y = 1212, size = 60 }

local PEN, OLD_PEN, PRINT, FADED = { 0.13, 0.2, 0.44 }, { 0.2, 0.18, 0.17 }, { 0.09, 0.1, 0.11 }, { 0.42, 0.44, 0.47 }
local INK = { 0.93, 0.91, 0.88 }

local MANUALS = { "airBrakes", "trailers", "house", "diesel", "petrol", "swaps" }
local ALL_ENGINES = { "alternator", "starter", "waterPump", "radiator", "rebuild", "brakePads", "tireRotation", "batteryTerminals" }
local PAGES = {
    airBrakes = { "airDrain", "brakeAdjust", "linings", "airLines", "cage", "dryer", "chassis", "compressor" },
    trailers = { "hubOil", "bearings", "greaseBearings", "hub", "magnets", "electricAdjust", "electricLinings", "legs", "hitchPlate" },
    house = { "roof", "slideSeals", "waste", "freshTank", "airFilters", "houseBatteries" },
    diesel = { "engineOil", "fuelWater", "fuelFilter", "bleed", "engineAir", "coolantTest", "coolant", "coolantHose", "belts", "turbo", "drainFuel",
        "glowPlugs", "winterFuel", "engineWarmer", "startingFluid", "exhaustFluid", "codes" },
    petrol = { "petrolOil", "ignition", "petrolFuel", "petrolAir", "petrolCoolant", "petrolBelts", "timingBelt", "gearboxFluid", "gearbox", "petrolDrain", "petrolCodes", "fuelPump" },
    swaps = { "hoistWork", "engineOut", "engineMounts", "firewall", "swapGearbox", "swapSprings", "engineIn", "swapCooling", "swapExhaust", "swapFuel", "swapWiring",
        "firstStart", "engineRebuild" },
}
for _, manual in ipairs({ "diesel", "petrol" }) do
    for _, id in ipairs(ALL_ENGINES) do table.insert(PAGES[manual], id) end
end
local PETROL = { engineOil = "petrolOil", fuelFilter = "petrolFuel", engineAir = "petrolAir", coolant = "petrolCoolant", coolantHose = "petrolCoolant", belts = "petrolBelts",
    drainFuel = "petrolDrain", topUp = "petrolCoolant" }
local WINTER = { treatFuel = "winterFuel", clearWax = "winterFuel", fitWarmer = "engineWarmer", plugIn = "engineWarmer", fluidHolder = "startingFluid", sprayFluid = "startingFluid" }
local WORN = { tapStarter = "starter", rebuildStarter = "rebuild", rebuildAlternator = "rebuild", radiatorSolder = "radiator", topUp = "coolant" }
local ELECTRIC = { brakeAdjust = "electricAdjust", linings = "electricLinings", bearings = "greaseBearings" }

local SWAPS = { pullEngine = "engineOut", refitEngine = "engineIn", mountWeld = "engineMounts", swap_out = "engineOut", swap_mounts = "engineMounts",
    swap_firewall = "firewall", swap_gearbox = "swapGearbox", swap_springs = "swapSprings", swap_fit = "engineIn", swap_cooling = "swapCooling",
    swap_exhaust = "swapExhaust", swap_fuel = "swapFuel", swap_wiring = "swapWiring", swap_start = "firstStart" }

local function text(key, ...)
    return getText("IGUI_RVFRoadworthy_" .. key, ...)
end

local function art(name)
    return getTexture("media/ui/RVFRoadworthy/binder/rvfr_" .. name .. ".png")
end

local function inside(box, x, y)
    return box and x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h
end

local function pageOf(id, kind)
    if id == "uncage" then return "cage" end
    if SWAPS[R.SERVICES[id].words or id] then return SWAPS[R.SERVICES[id].words or id] end
    if R.KINDS[kind].petrol and PETROL[id] then return PETROL[id] end
    return R.KINDS[kind].brakes == "electric" and ELECTRIC[id] or WINTER[id] or WORN[id] or id
end

function Binder:picture(name, area, alpha)
    local box = self:box(area)
    self:drawTextureScaled(art(name), math.floor(box.x), math.floor(box.y), box.w, box.h, alpha or 1, 1, 1, 1)
end

-- Handwriting: the game's own pen font, shrunk further when a line needs more room than there is
function Binder:hand(string, x, y, size, colour, room)
    local font = UIFont.Handwritten
    local zoom = size * self.scale
    local w = getTextManager():MeasureStringX(font, string) * zoom
    if room and w > room * self.scale then zoom = zoom * room * self.scale / w end
    local lift = getTextManager():getFontHeight(font) * (size * self.scale - zoom) / 2
    self:drawTextZoomed(string, self.left + (LOG.x + x) * self.scale, self.top + (LOG.y + y) * self.scale + lift, zoom,
        colour[1], colour[2], colour[3], 1, font)
end

local function partsUsed(parts)
    for _, part in ipairs(parts or {}) do
        local words = getTextOrNull("IGUI_RVFRoadworthy_Part_" .. string.match(part[1], "[^.]+$"), tostring(part[2]))
        if words then return words end
    end
    return ""
end

function Binder:drawLine(line, row)
    local mine = not string.match(line.by, "^%u%.%u%.$")
    local cells = {
        day = Log.short(line.day), miles = Rig.grouped(line.miles), work = text("Log_" .. R.wordsFor(line.id)), parts = partsUsed(line.parts), by = line.by,
    }
    for name, column in pairs(COLUMNS) do
        if cells[name] ~= "" then
            self:hand(cells[name], column[1], ROWS.y + row * ROWS.h + 6, 1.1, mine and PEN or OLD_PEN, column[2])
        end
    end
end

function Binder:drawLog()
    local vehicle = self.vehicles[self.index]
    local snap = R.Client.of(vehicle)
    self:picture("log", LOG)
    if not snap then return end
    self:hand(Rig.name(vehicle), NAME.x, NAME.y, 1.4, PEN, NAME.w)
    self:hand(Rig.grouped(snap.miles), MILES.x, MILES.y, 1.4, PEN)
    local lines = R.Client.log(self.player, vehicle) or {}
    self.scroll = math.max(0, math.min(self.scroll, #lines - ROWS.count))
    local first = math.max(0, #lines - ROWS.count) - self.scroll
    for row = 1, math.min(ROWS.count, #lines) do self:drawLine(lines[first + row], row - 1) end
    if #lines == 0 then self:hand(text("NothingWritten"), COLUMNS.work[1], ROWS.y + 6, 1.1, OLD_PEN) end
    local due, good = Rig.due(vehicle, snap)
    for i = 1, math.min(DUE.count, #due) do
        self:hand(due[i], DUE.x + ((i - 1) % 2) * (DUE.w + 10), DUE.y + math.floor((i - 1) / 2) * DUE.h, 1, PEN, DUE.w)
    end
    if good then self:picture("stamp", STAMP, 0.8) end
    self:picture("log_wear", LOG)
end

function Binder:knows(manual)
    return Jobs.hasRead(self.player, manual)
end

function Binder:arrow(name, area)
    local box = self:box(area)
    local hot = inside(box, self:getMouseX(), self:getMouseY())
    self:drawTextureScaled(art(name), box.x, box.y, box.w, box.h, hot and 1 or 0.6, 0.1, 0.12, 0.15)
    return box
end

function Binder:drawPage()
    local s = self.scale
    local middle = self.left + (PAGE.x + PAGE.w / 2) * s
    if self:knows(self.manual) then
        local pages = PAGES[self.manual]
        self:picture("page_" .. pages[self.page], PAGE)
        self.back, self.forward = nil, nil
        if self.page > 1 then self.back = self:arrow("arrow_left", { x = PAGE.x + 84, y = PAGE.y + FOOT.y, w = FOOT.size, h = FOOT.size }) end
        if self.page < #pages then
            self.forward = self:arrow("arrow_right", { x = PAGE.x + PAGE.w - 50 - FOOT.size, y = PAGE.y + FOOT.y, w = FOOT.size, h = FOOT.size })
        end
        self:write(text("PageOf", tostring(self.page), tostring(#pages)), middle, self.top + (PAGE.y + FOOT.y + 14) * s, self.body, FADED, "centre")
    else
        self.back, self.forward = nil, nil
        self:picture("page_blank", PAGE)
        self:picture("cover_" .. self.manual, COVER_OF_UNREAD, 0.55)
        local room, y = (PAGE.w - 240) * s, self.top + (PAGE.y + 750) * s
        self:write(R.Menu.manualName(self.manual), middle, y, self.title, PRINT, "centre")
        y = y + getTextManager():getFontHeight(self.title) + 14 * s
        for _, line in ipairs(self:lines(text("WhereToFind"), self.body, room)) do
            self:write(line, middle, y, self.body, FADED, "centre")
            y = y + getTextManager():getFontHeight(self.body)
        end
    end
    self:picture("page_wear", PAGE)
end

function Binder:drawTabs()
    self.tabs = {}
    for i, manual in ipairs(MANUALS) do
        local out = manual == self.manual and 18 or 0
        local area = { x = TAB.x + out, y = TAB.y + (i - 1) * TAB.step, w = TAB.w, h = TAB.h }
        self:picture("tab_" .. manual, area, self:knows(manual) and 1 or 0.45)
        self.tabs[i] = self:box(area)
        self.tabs[i].manual = manual
    end
end

function Binder:render()
    if not self.vehicles or not self.vehicles[self.index] then return end
    self:picture("binder", COVER)
    self:drawTabs()
    self:drawLog()
    self:drawPage()
    self:picture("rings", RINGS)
    if #self.vehicles > 1 then
        self.other = self:arrow("arrow_right", { x = LOG.x + 612, y = LOG.y + 156, w = 48, h = 48 })
    end
    self:drawClose()
end

function Binder:turn(by)
    local page = self.page + by
    if self:knows(self.manual) and PAGES[self.manual][page] then self.page = page end
end

function Binder:open(manual, page)
    self.manual, self.page = manual, 1
    for i, id in ipairs(PAGES[manual]) do
        if id == page then self.page = i end
    end
end

function Binder:leave()
    self:close()
    Sheet.show(self.player, self.vehicle).chosen = self.chosen
end

function Binder:onMouseDown(x, y)
    if inside(self.cross, x, y) then
        self:leave()
    elseif inside(self.back, x, y) then
        self:turn(-1)
    elseif inside(self.forward, x, y) then
        self:turn(1)
    elseif #self.vehicles > 1 and (inside(self.other, x, y) or inside(self:box({ x = LOG.x + 53, y = LOG.y + 123, w = 621, h = 101 }), x, y)) then
        self.index, self.scroll = self.index % #self.vehicles + 1, 0
    else
        for _, tab in ipairs(self.tabs or {}) do
            if inside(tab, x, y) then self:open(tab.manual) end
        end
    end
    return true
end

function Binder:onRightMouseUp()
    self:leave()
    return true
end

function Binder:onMouseWheel(turn)
    if self:getMouseX() > self.left + PAGE.x * self.scale then
        self:turn(turn > 0 and 1 or -1)
    else
        self.scroll = self.scroll + (turn > 0 and -1 or 1)
    end
    return true
end

function Binder:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:leave() end
end

-- Opens at the log of the vehicle and the page of the job that the sheet was showing
function Binder.show(player, vehicle, entry)
    local binder = Binder:new(player, vehicle)
    binder.index = entry and entry.index or 1
    binder.chosen = entry and entry.key
    binder:open("airBrakes")
    if entry then binder:open(Jobs.manual(entry.id, entry.snap.kind), pageOf(entry.id, entry.snap.kind)) end
    return Sheet.put(binder)
end
