require "ISUI/ISUIElement"
require "ISUI/PlayerData/ISPlayerData"
require "RVFRoadworthy_DashLayout"
require "RVFRoadworthy_DashRead"
require "RVFRoadworthy_DashClicks"
require "RVFRoadworthy_Flash"

local R = RVFRoadworthy
local Read, Clicks = R.DashRead, R.DashClicks

-- Our own dashboard, one look per kind of vehicle, in place of the game's. Sizes are pixels of a 2560x1440 screen
RVFRoadworthyDash = ISUIElement:derive("RVFRoadworthyDash")
local Dash = RVFRoadworthyDash
R.Dash = Dash

Dash.options = { on = true, size = 100, units = 1 }

local SCREEN_HEIGHT = 1440
local NEEDLE_LAG_MS = 250
local LAMPS_PROVE_MS = 2500
local BIG_SWEEP, SMALL_SWEEP = 126, 62
local LAMP = { dx = 35, dy = 37, icon = 31, glow = 64 }
local RED, AMBER, GREEN, BLUE = { 1, 0.231, 0.157 }, { 1, 0.690, 0.180 }, { 0.294, 0.878, 0.478 }, { 0.310, 0.616, 1 }
local WHITE, UNLIT, GREY, DIGIT, TENTHS = { 0.984, 0.980, 0.961 }, { 0.204, 0.216, 0.227 }, { 0.663, 0.655, 0.624 }, { 0.925, 0.914, 0.875 }, { 0.1, 0.1, 0.1 }
local LAMPS = {
    { "belt", RED }, { "check", AMBER }, { "batt", RED }, { "oil", RED }, { "temp", RED }, { "brake", RED },
    { "wait", AMBER }, { "wrench", AMBER }, { "door", AMBER },
}
local BUTTON_COLOURS = { lights = GREEN, heat = AMBER, lock = BLUE, trunk = BLUE, radio = AMBER, cruise = GREEN }
local BUTTON_WORDS = {
    lights = "Tooltip_Dashboard_Headlights", heat = "Tooltip_Dashboard_Heater", lock = "Tooltip_Dashboard_LockedDoors",
    radio = "Tooltip_Dashboard_Radio", cruise = "IGUI_RVFRoadworthy_Dash_cruise",
}
local KEY_TURNED = 48

local pictures = {}

local function art(name)
    if not pictures[name] then pictures[name] = getTexture("media/ui/RVFRoadworthy/rvfr_" .. name .. ".png") end
    return pictures[name]
end

function Dash:put(name, x, y, w, h, colour, alpha)
    local s, c = self.scale, colour or { 1, 1, 1 }
    self:drawTextureScaled(art(name), x * s, y * s, w * s, h * s, alpha or 1, c[1], c[2], c[3])
end

function Dash:putCentred(name, x, y, size, colour, alpha)
    self:put(name, x - size / 2, y - size / 2, size, size, colour, alpha)
end

function Dash:turn(name, x, y, size, degrees, colour)
    local angle, half = math.rad(degrees), size / 2 * self.scale
    local across, up = math.cos(angle) * half, math.sin(angle) * half
    x, y = self:getAbsoluteX() + x * self.scale, self:getAbsoluteY() + y * self.scale
    self.javaObject:DrawTexture(art(name), x - across + up, y - up - across, x + across + up, y + up - across,
        x + across - up, y + up + across, x - across - up, y - up + across, colour[1], colour[2], colour[3], 1)
end

function Dash:needle(name, x, y, size, sweep, value, colour)
    self:turn("dash_needle_" .. name, x, y, size, -sweep + 2 * sweep * (value or 0), colour)
end

function Dash:digits(text, x, y, w, h, step, colour, lastColour)
    for i = 1, #text do
        self:put("dash_digit_" .. string.sub(text, i, i), x + (i - 1) * step, y, w, h, i == #text and lastColour or colour)
    end
end

function Dash:drawNeedles(layout)
    local at = self.at
    for name, place in pairs(layout.small) do
        self:needle("small", place[1], place[2] + layout.pivot, 100 * layout.reach, SMALL_SWEEP, at[name], layout.needle)
    end
    self:needle("big", layout.speed[1], layout.speed[2], 200 * layout.big, BIG_SWEEP, at.speed, layout.needle)
    self:needle("big", layout.tach[1], layout.tach[2], 200 * layout.big, BIG_SWEEP, at.tach, layout.needle)
    if not layout.air then return end
    self:needle("air", layout.air[1], layout.air[2], 140, BIG_SWEEP, at.rear, AMBER)
    self:needle("air", layout.air[1], layout.air[2], 140, BIG_SWEEP, at.front, WHITE)
end

function Dash:drawLamps(layout, flick)
    for i, lamp in ipairs(LAMPS) do
        local name, colour = lamp[1], lamp[2]
        local x, y = layout.centre + ((i - 1) % 3 - 1) * LAMP.dx, layout.lampY + math.floor((i - 1) / 3) * LAMP.dy
        local on = self.proving or self.lamps[name]
        if name == "wait" and self.lamps.water and not self.proving then name, on = "water", true end
        if name == "check" and R.Flash.isOn(self.vehicle) then
            on = self.flash ~= nil
            colour = self.flash == "active" and RED or AMBER
        end
        if on then self:putCentred("dash_glow", x, y, LAMP.glow, colour, flick) end
        self:putCentred("dash_icon_" .. name, x, y, LAMP.icon, on and colour or UNLIT, on and flick or 1)
    end
end

function Dash:drawButtons(layout, flick)
    for name, box in pairs(layout.buttons) do
        local state, colour = self.buttons[name], GREY
        if state then colour = state == "bad" and RED or state == "some" and AMBER or BUTTON_COLOURS[name] end
        local x, y = box[1] + box[3] / 2, box[2] + box[4] / 2
        if state then self:putCentred("dash_glow", x, y, 60, colour, 0.8 * flick) end
        self:putCentred("dash_icon_" .. name, x, y, 32, colour, name == "trunk" and not self.trunk and 0.3 or 1)
    end
end

function Dash:drawKey(layout)
    local x, y, r = layout.key[1], layout.key[2], layout.key[3]
    local vehicle, size = self.vehicle, 90 * r / 42
    if vehicle:isHotwired() then
        self:putCentred("dash_wires", x, y, size)
    elseif vehicle:isKeysInIgnition() or self.running then
        self:turn("dash_key", x, y, size, (self.running or vehicle:isStarting()) and KEY_TURNED or 0, WHITE)
    end
end

function Dash:drawAir(layout)
    local snap, air = self.snap, layout.air
    if not air or not snap or not snap.front then return end
    if snap.lowAir then self:put("dash_low_air", air[1] - 47, air[2] + air[3] * 0.55 - 20, 94, 56) end
    local park, trailer = layout.park, layout.trailer
    if park then self:putCentred(snap.parked and "park_out" or "park_in", park[1], park[2], 2 * park[3]) end
    if trailer then
        local cut = not snap.trailer or snap.parked or snap.lowAir
        self:putCentred(cut and "trailer_out" or "trailer_in", trailer[1], trailer[2], 2 * trailer[3])
    end
end

function Dash:drawFuelSide(layout)
    local side = self.vehicle:leftSideFuel() and "left" or self.vehicle:rightSideFuel() and "right"
    local place = layout.small.fuel
    if side then self:putCentred("dash_arrow_" .. side, place[1] + (side == "left" and -23 or 23), place[2] + layout.pivot + 17, 12, GREY) end
end

function Dash:prerender()
    local layout = R.DashLayout[self.look]
    if not self.vehicle or not layout then return end
    local whole, w, h = self.look, layout.w, layout.h
    local panel = getPlayerVehicleDashboard(0)
    local flick = panel and panel.getAlphaFlick and panel:getAlphaFlick(1) or 1
    local ink = self.vehicle:getHeadlightsOn() and self.powered and layout.night or layout.ink
    self:put("dash_base_" .. whole, 0, 0, w, h)
    self:put("dash_ink_" .. whole, 0, 0, w, h, ink, flick)
    self:putCentred((self.metric and "dash_kmh_" or "dash_mph_") .. (whole == "bus" and "semi" or whole), layout.speed[1], layout.speed[2], 200, ink, flick)
    self:drawFuelSide(layout)
    if self.miles then self:digits(self.miles, layout.speed[1] - 38, layout.speed[2] + 40 * layout.big, 12, 18, 12.7, DIGIT, TENTHS) end
    self:drawNeedles(layout)
    self:put("dash_top_" .. whole, 0, 0, w, h)
    if self.powered then self:put("dash_gear_" .. self.gear, layout.centre - 20, layout.gear[2], 40, 46, AMBER, flick) end
    if self.cruise then
        self:digits(self.cruise, layout.gear[1] + layout.gear[3] - 6 - 9 * #self.cruise, layout.gear[2] + 5, 9, 13.5, 9, AMBER)
    end
    self:drawLamps(layout, flick)
    self:drawButtons(layout, flick)
    self:drawKey(layout)
    self:drawAir(layout)
end

local function inRound(place, x, y)
    return place and (x - place[1]) ^ 2 + (y - place[2]) ^ 2 <= place[3] ^ 2
end

-- What is under the mouse: the name of a control, a gauge or a lamp, and which half of it
function Dash:under(x, y)
    local layout = R.DashLayout[self.look]
    if not layout then return nil end
    x, y = x / self.scale, y / self.scale
    for name, box in pairs(layout.buttons) do
        if x >= box[1] and x <= box[1] + box[3] and y >= box[2] and y <= box[2] + box[4] then return name end
    end
    if inRound(layout.key, x, y) then return "key", x >= layout.key[1] end
    if self.snap and self.snap.front then
        if inRound(layout.park, x, y) then return "park" end
        if inRound(layout.trailer, x, y) then return "trailer" end
    end
    for i, lamp in ipairs(LAMPS) do
        local dx = x - layout.centre - ((i - 1) % 3 - 1) * LAMP.dx
        local dy = y - layout.lampY - math.floor((i - 1) / 3) * LAMP.dy
        if math.abs(dx) < LAMP.dx / 2 and math.abs(dy) < LAMP.dy / 2 then return "lamp", lamp[1] end
    end
    return nil
end

function Dash:onMouseDown(x, y)
    local name, right = self:under(x, y)
    if name and self.vehicle then Clicks.press(name, self.player, self.vehicle, right) end
    return true
end

function Dash:onMouseUp() return true end

local KEY_WORDS = { start = "Dash_start", stop = "Dash_stop", out = "Dash_out", insert = "Dash_insert" }

function Dash:words(name, detail)
    local ours, snap = "IGUI_RVFRoadworthy_", self.snap
    if name == "key" then
        if self.vehicle:isHotwired() and not self.running then return getText("Tooltip_Dashboard_Hotwired") end
        local does = Clicks.keyDoes(self.player, self.vehicle, detail)
        return does and getText(ours .. KEY_WORDS[does])
    elseif name == "lamp" then
        local on = self.lamps[detail] or detail == "wait" and self.lamps.water
        if detail == "wait" and self.lamps.water then detail = "water" end
        return on and getText(ours .. "Lamp_" .. detail)
    elseif name == "park" then
        return getText(ours .. (snap.parked and "Release" or "Park"))
    elseif name == "trailer" then
        return getText(ours .. (not snap.trailer and "NoTrailer" or (snap.parked or snap.lowAir) and "NoAir" or "Supplied"))
    elseif name == "trunk" then
        return getText(self.buttons.trunk and "Tooltip_Dashboard_TrunkLocked" or "Tooltip_Dashboard_TrunkUnlocked")
    end
    return BUTTON_WORDS[name] and getText(BUTTON_WORDS[name])
end

function Dash:render()
    if not self.vehicle or not self:isMouseOver() then return end
    local x, y = self:getMouseX(), self:getMouseY()
    local name, detail = self:under(x, y)
    local text = name and self:words(name, detail)
    if not text then return end
    local w, h = getTextManager():MeasureStringX(UIFont.Small, text) + 16, 26
    x, y = math.max(0, math.min(self.width - w, x - w / 2)), y - h - 10
    self:drawRect(x, y, w, h, 0.92, 0.085, 0.09, 0.098)
    self:drawText(text, x + 8, y + 5, 0.93, 0.92, 0.88, 1, UIFont.Small)
end

local function towards(now, goal, ms)
    if not now or not goal then return goal end
    return goal + (now - goal) * math.exp(-ms / NEEDLE_LAG_MS)
end

-- The game's panel makes these sounds, and it is asleep while ours shows
local function keySound(self, panel)
    local keyIn = self.vehicle:isKeysInIgnition() and not self.vehicle:isHotwired()
    if panel.wasKeyInIgnition ~= nil and keyIn ~= panel.wasKeyInIgnition then
        self.player:playSound(keyIn and "VehicleInsertIgnitionKey" or "VehicleRemoveIgnitionKey")
    end
    panel.wasKeyInIgnition = keyIn
end

function Dash:follow(player, vehicle, panel)
    local ms, same = getTimestampMs(), vehicle == self.vehicle
    local passed = same and ms - self.lastMs or 60000
    local powered = Read.powered(vehicle)
    if not same then
        self.look, self.proveUntil, self.poweredAt = Read.look(vehicle), 0, ms - 60000
        self.trunk = vehicle:getPartById("TruckBed") ~= nil
    elseif powered and not self.powered then
        self.proveUntil, self.poweredAt = ms + LAMPS_PROVE_MS, ms
    end
    self.lastMs, self.player, self.vehicle, self.powered, self.running = ms, player, vehicle, powered, vehicle:isEngineRunning()
    keySound(self, panel)
    local units, layout = Dash.options.units, R.DashLayout[self.look]
    self.metric = units == 3 or units == 1 and getCore():isCelsius()
    self.snap = R.Client.of(vehicle)
    self.proving = powered and ms < self.proveUntil
    self.lamps = powered and Read.lamps(vehicle, self.snap, ms, ms - self.poweredAt) or {}
    self.flash = R.Flash.lamp(vehicle, ms)
    self.buttons, self.gear = Read.buttons(vehicle), Read.gear(vehicle)
    self.cruise, self.miles = Read.cruise(vehicle, self.metric), Read.odometer(self.snap, self.metric)
    local goals = Read.needles(vehicle, self.snap, layout, self.metric)
    for name, goal in pairs(goals) do goals[name] = towards(same and self.at[name] or nil, goal, passed) end
    self.at = goals
    self:place(layout)
end

function Dash:place(layout)
    local wide, high = getPlayerScreenWidth(0), getPlayerScreenHeight(0)
    self.scale = math.min(high / SCREEN_HEIGHT * Dash.options.size / 100, wide / layout.w)
    self:setWidth(layout.w * self.scale)
    self:setHeight(layout.h * self.scale)
    self:setX(getPlayerScreenLeft(0) + (wide - self.width) / 2)
    self:setY(getPlayerScreenTop(0) + high - self.height)
end

function Dash:show(on)
    if on == self.shown then return end
    self.shown = on
    if on then self:addToUIManager() else self:removeFromUIManager() end
end

function Dash:new()
    local o = ISUIElement.new(self, 0, 0, 1080, 222)
    o.scale, o.at, o.lamps, o.buttons = 1, {}, {}, {}
    return o
end

-- The coach shows its own built-in dash to its driver in first person
local function coachEyes(vehicle)
    return TRV_TourCoach ~= nil and TRVEngine_ownEyes ~= nil and TRV_TourCoach.isCoach(vehicle) and TRVEngine_ownEyes()
end

local dash

-- How long the key has been turned in this vehicle, as far as our dash has seen
function Dash.secondsOfPower(vehicle)
    return dash and dash.vehicle == vehicle and dash.powered and not dash.running and (dash.lastMs - dash.poweredAt) / 1000 or 0
end

function Dash.tick()
    local player = getSpecificPlayer(0)
    local vehicle = player and player:getVehicle()
    local panel = getPlayerVehicleDashboard(0)
    local driving = vehicle and vehicle:isDriver(player) and panel and panel.vehicle == vehicle and vehicle:getPartById("Engine")
    local on = Dash.options.on and driving and not coachEyes(vehicle)
    Dash.hides = on and true or false
    if on then
        panel:setVisible(false)
        Dash.hidden = panel
    elseif Dash.hidden then
        if not (vehicle and coachEyes(vehicle)) then Dash.hidden:setVisible(true) end
        Dash.hidden = nil
    end
    on = on and ISUIHandler.allUIVisible
    if on and not dash then
        dash = Dash:new()
        dash:initialise()
        dash:instantiate()
    end
    if not dash then return end
    if on then dash:follow(player, vehicle, panel) else dash.vehicle = nil end
    dash:show(on and true or false)
end

local function readOptions()
    local options = PZAPI.ModOptions:getOptions("RVFRoadworthy")
    if not options then return end
    Dash.options.on = options:getOption("dash"):getValue() == true
    Dash.options.size = tonumber(options:getOption("size"):getValue()) or 100
    Dash.options.units = options:getOption("units"):getValue()
end

if PZAPI and PZAPI.ModOptions then
    local options = PZAPI.ModOptions:create("RVFRoadworthy", "RVF Roadworthy")
    options:addTickBox("dash", "IGUI_RVFRoadworthy_Option_dash", true, "IGUI_RVFRoadworthy_Option_dash_tooltip")
    options:addSlider("size", "IGUI_RVFRoadworthy_Option_size", 50, 150, 5, 100)
    local units = options:addComboBox("units", "IGUI_RVFRoadworthy_Option_units")
    units:addItem("IGUI_RVFRoadworthy_Option_units_game", true)
    units:addItem("IGUI_RVFRoadworthy_Option_units_mph")
    units:addItem("IGUI_RVFRoadworthy_Option_units_kmh")
    options.apply = readOptions
    Events.OnMainMenuEnter.Add(readOptions)
    Events.OnGameStart.Add(readOptions)
end

-- The seat belt mod has a lamp of its own for the game's panel. Ours is on the dash
Events.OnGameStart.Add(function()
    local belts = RVFSeatBelts and RVFSeatBelts.Client
    local theirs = belts and belts.drawLamp
    if not theirs then return end
    belts.drawLamp = function(...)
        if not Dash.hides then return theirs(...) end
    end
end)

Events.OnPreUIDraw.Add(Dash.tick)
