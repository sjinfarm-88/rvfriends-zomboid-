require "ISUI/ISUIElement"
require "ISUI/PlayerData/ISPlayerData"
require "RVFRoadworthy_Client"

local R = RVFRoadworthy

-- For whoever keeps the game's own dashboard: the air gauge and the warning lamps beside it. Every size below is in the pixels of a 1090 wide dashboard, as at 2560x1440
RVFRoadworthyPod = ISUIElement:derive("RVFRoadworthyPod")
local Pod = RVFRoadworthyPod
R.Pod = Pod

local DASHBOARD_WIDTH = 1090
local GAP = 6
local WIDE, NARROW, HEIGHT = 380, 280, 270
local DIAL = { x = 140, y = 160, zero = -120, sweep = 240, full = 150 }
local NEEDLE = 200
local KNOB = 100
local PARK = { x = 287, y = 96 }
local TRAILER = { x = 287, y = 203 }
local LAMPS = { inset = 16, bottom = 19, height = 75, edge = 10, gap = 4, glow = 10, cellTop = 11, cell = 49 }
local STRIPS = { air = { "water", "check", "stop" }, petrol = { "oil", "temp", "check" } }
local LAMPS_PROVE_MS = 2500
local WORDS_FROM_SCALE = 0.85
local NEEDLE_LAG_MS = 250

local function art(name)
    return getTexture("media/ui/RVFRoadworthy/rvfr_" .. name .. ".png")
end

function Pod:put(name, x, y, w, h)
    local s = self.scale
    self:drawTextureScaled(art(name), x * s, y * s, w * s, h * s, 1, 1, 1, 1)
end

function Pod:putCentred(name, at, size)
    self:put(name, at.x - size / 2, at.y - size / 2, size, size)
end

function Pod:needle(name, psi)
    local angle = math.rad(DIAL.zero + DIAL.sweep * math.max(0, math.min(1, psi / DIAL.full)))
    local half = NEEDLE / 2 * self.scale
    local across, up = math.cos(angle) * half, math.sin(angle) * half
    local x, y = self:getAbsoluteX() + DIAL.x * self.scale, self:getAbsoluteY() + DIAL.y * self.scale
    self.javaObject:DrawTexture(art(name), x - across + up, y - up - across, x + across + up, y + up - across,
        x + across - up, y + up + across, x - across - up, y - up + across, 1, 1, 1, 1)
end

function Pod:word(key, x, y, lit)
    if self.scale < WORDS_FROM_SCALE then return end
    local r, g, b = 0.62, 0.61, 0.58
    if lit then r, g, b = 1, 0.75, 0.29 end
    self:drawTextCentre(getText("IGUI_RVFRoadworthy_" .. key), x * self.scale, y * self.scale, r, g, b, 1, UIFont.Small)
end

-- All lamps light up for a moment when the engine starts, so that a dead bulb would show
function Pod:drawLamps(width, lamps)
    local size = self.wide and "" or "_small"
    local inset, bottom = LAMPS.inset, LAMPS.bottom
    if not self.air then inset, bottom = 0, LAMPS.height end
    local cell = (width - 2 * LAMPS.edge - 2 * LAMPS.gap) / 3
    local shrink = (width - 2 * inset) / width
    local function place(art, x, y, w, h)
        self:put(art .. size, inset + x * shrink, bottom + (y - LAMPS.height) * shrink, w * shrink, h * shrink)
    end
    local petrol = lamps.oil ~= nil
    place(petrol and "lamps_petrol" or "lamps", 0, 0, width, LAMPS.height)
    for i, name in ipairs(petrol and STRIPS.petrol or STRIPS.air) do
        if lamps[name] or lamps[name] == false and self.lastMs < (self.proveUntil or 0) then
            place("lamp_" .. name, LAMPS.edge + (i - 1) * (cell + LAMPS.gap) - LAMPS.glow, LAMPS.cellTop - LAMPS.glow,
                cell + 2 * LAMPS.glow, LAMPS.cell + 2 * LAMPS.glow)
        end
    end
end

function Pod:render()
    local snap = self.snap
    if not snap then return end
    local width = self.wide and WIDE or NARROW
    if snap.lamps then self:drawLamps(width, snap.lamps) end
    if not self.air then return end
    self:put(self.wide and "housing" or "housing_small", 0, 0, width, HEIGHT)
    if snap.lowAir then self:put("low_air", width / 2 - 80, 8, 160, 60) end
    self:put("dial", 0, 0, NARROW, HEIGHT)
    self:needle("needle_rear", self.rear)
    self:needle("needle_front", self.front)
    self:putCentred("glass", DIAL, NEEDLE)
    self:word("Front", 62, 66)
    self:word("Rear", 220, 66)
    if not self.wide then return end
    self:putCentred(snap.parked and "park_out" or "park_in", PARK, KNOB)
    self:word(snap.parked and "Set" or "Released", PARK.x, PARK.y + 39, snap.parked)
    local cut = snap.trailer and (snap.parked or snap.lowAir)
    self:putCentred(cut and "trailer_out" or "trailer_in", TRAILER, KNOB)
    self:word(not snap.trailer and "NoTrailer" or cut and "NoAir" or "Supplied", TRAILER.x, TRAILER.y + 39, cut)
end

function Pod:onMouseDown(x, y)
    if not self.wide then return false end
    local dx, dy = x / self.scale - PARK.x, y / self.scale - PARK.y
    if dx * dx + dy * dy > KNOB * KNOB / 4 then return false end
    R.Menu.togglePark(self.player, self.vehicle)
    return true
end

local function towards(now, goal, ms)
    if not now then return goal end
    return goal + (now - goal) * math.exp(-ms / NEEDLE_LAG_MS)
end

function Pod:follow(player, vehicle, snap, dashboard)
    local ms = getTimestampMs()
    local passed = vehicle == self.vehicle and ms - (self.lastMs or ms) or 60000
    local running = vehicle:isEngineRunning()
    if running and vehicle == self.vehicle and not self.running then self.proveUntil = ms + LAMPS_PROVE_MS end
    self.lastMs, self.player, self.vehicle, self.snap, self.running = ms, player, vehicle, snap, running
    self.air = snap.front ~= nil
    self.wide = R.KINDS[snap.kind].brakes == "spring"
    if self.air then
        self.front = towards(self.front, snap.front, passed)
        self.rear = towards(self.rear, snap.rear, passed)
    end
    self.scale = dashboard:getWidth() / DASHBOARD_WIDTH
    self:setWidth((self.wide and WIDE or NARROW) * self.scale)
    self:setHeight((self.air and HEIGHT or LAMPS.height) * self.scale)
    self:setX(dashboard:getX() + dashboard:getWidth() + GAP * self.scale)
    self:setY(dashboard:getY() + dashboard:getHeight() - self.height)
end

function Pod:show(on)
    if on == self.shown then return end
    self.shown = on
    if on then self:addToUIManager() else self:removeFromUIManager() end
end

function Pod:new()
    local o = ISUIElement.new(self, 0, 0, WIDE, HEIGHT)
    o.scale = 1
    return o
end

local pod

-- The driver has the gauge with air brakes and the lamps with our engines, for as long as the dashboard itself shows
function Pod.tick()
    local player = getSpecificPlayer(0)
    local vehicle = player and player:getVehicle()
    local snap = vehicle and vehicle:isDriver(player) and R.Client.of(vehicle)
    local dashboard = snap and (snap.front or snap.lamps) and getPlayerVehicleDashboard(0)
    local on = dashboard and not (R.Dash and R.Dash.hides) and dashboard.vehicle and dashboard:getIsVisible() and ISUIHandler.allUIVisible
    if not on then
        if pod then pod:show(false) end
        return
    end
    if not pod then
        pod = Pod:new()
        pod:initialise()
        pod:instantiate()
    end
    pod:follow(player, vehicle, snap, dashboard)
    pod:show(true)
end

Events.OnPreUIDraw.Add(Pod.tick)
