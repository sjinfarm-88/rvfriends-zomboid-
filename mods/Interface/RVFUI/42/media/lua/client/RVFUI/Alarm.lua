require "ISUI/ISUIElement"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Senses"
require "RVFUI/RouteMap"
require "RVFUI/Settings"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Float = UI.Float
local Senses = UI.Senses
if UI.Alarm then return end

local Alarm = {}
UI.Alarm = Alarm

local FILE = "RVFUI_alarm.txt"
local SCAN_MS = 250
local KEEP = 40
local MAX_ARCS = 10
local MERGE = math.rad(10)
local WIDTH = math.rad(16)
local WIDER_PER_ZOMBIE = math.rad(2)
local MAX_WIDTH = math.rad(30)
local RING = 0.3
local SLICES = 6
local THICKNESS = 0.012
local PULSE_HZ = 2.5
local SOUND = "UIHighlightMainMenuItem"
local SOUND_GAP_MS = 1500
local AMBER = { r = 0.98, g = 0.72, b = 0.20 }

Alarm.RED_RANGE = 4
Alarm.RANGES = { 8, 12, 16 }
Alarm.STRENGTHS = { { "faint", "Faint", 0.6 }, { "normal", "Normal", 1 }, { "strong", "Strong", 1.5 } }

function Alarm.defaults() return { range = 12, strength = "normal", sound = false, vehicles = false } end
Alarm.settings = Alarm.defaults()

function Alarm.encode(s)
    return { "range=" .. s.range, "strength=" .. s.strength, "sound=" .. (s.sound and "1" or "0"), "vehicles=" .. (s.vehicles and "1" or "0") }
end

function Alarm.decode(lines)
    local kv = Float.pairsOf(lines)
    local s = Alarm.defaults()
    local range = tonumber(kv.range)
    for _, r in ipairs(Alarm.RANGES) do if r == range then s.range = r end end
    for _, choice in ipairs(Alarm.STRENGTHS) do if choice[1] == kv.strength then s.strength = kv.strength end end
    s.sound, s.vehicles = kv.sound == "1", kv.vehicles == "1"
    return s
end

function Alarm.save() Float.writeLines(FILE, Alarm.encode(Alarm.settings)) end
function Alarm.load()
    local lines = Float.readLines(FILE)
    if lines then Alarm.settings = Alarm.decode(lines) end
end

function Alarm.nearestFirst(zombies, keep)
    table.sort(zombies, function(a, b) return a.dist < b.dist end)
    for i = #zombies, keep + 1, -1 do zombies[i] = nil end
    return zombies
end

function Alarm.arcs(cam, nearestFirst, limit)
    local arcs = {}
    for _, z in ipairs(nearestFirst) do
        if not Senses.onScreen(cam, z.x, z.y) then
            local angle = Senses.bearing(cam, z.x, z.y)
            local joined = false
            for _, arc in ipairs(arcs) do
                if math.abs(UI.floorMod(angle - arc.angle + math.pi, 2 * math.pi) - math.pi) < MERGE then
                    arc.count = arc.count + 1
                    joined = true
                    break
                end
            end
            if not joined and #arcs < limit then
                arcs[#arcs + 1] = { angle = angle, dist = z.dist, count = 1, red = z.dist <= Alarm.RED_RANGE }
            end
        end
    end
    return arcs
end

function Alarm.strength()
    for _, choice in ipairs(Alarm.STRENGTHS) do
        if choice[1] == Alarm.settings.strength then return choice[3] end
    end
    return 1
end

function Alarm.alpha(arc, range, now)
    local alpha = 0.35 + 0.45 * math.max(0, 1 - arc.dist / range)
    if arc.red then alpha = 0.75 + 0.2 * math.sin(now / 1000 * 2 * math.pi * PULSE_HZ) end
    return math.min(1, alpha * Alarm.strength())
end

local Layer = ISUIElement:derive("RVFUIAlarm")
Alarm.Layer = Layer

function Layer:new(pn)
    local o = ISUIElement.new(self, 0, 0, 2, 2)
    o.pn = pn
    o.zombies = {}
    o.nextScan = 0
    o.lastSound = 0
    return o
end

function Layer:instantiate()
    ISUIElement.instantiate(self)
    self.javaObject:setConsumeMouseEvents(false)
end

function Layer:wanted(player)
    if not player or player:isDead() then return false end
    if UI.screenCovered and UI.screenCovered() then return false end
    if not Senses.view3D() then return false end
    return Alarm.settings.vehicles or player:getVehicle() == nil
end

function Layer:scan(player)
    local cell = getCell()
    self.zombies = Alarm.nearestFirst(Senses.zombies(player, cell and cell:getZombieList(), Alarm.settings.range), KEEP)
end

function Layer:drawArc(arc, now)
    local core = getCore()
    local cx, cy = core:getScreenWidth() / 2 - self:getAbsoluteX(), core:getScreenHeight() / 2 - self:getAbsoluteY()
    local inner = core:getScreenHeight() * RING
    local outer = inner + core:getScreenHeight() * THICKNESS * (arc.red and 1.6 or 1)
    local width = math.min(MAX_WIDTH, WIDTH + (arc.count - 1) * WIDER_PER_ZOMBIE)
    local alpha = Alarm.alpha(arc, Alarm.settings.range, now)
    local color = arc.red and C.warn or AMBER
    local step = width / SLICES
    for k = 0, SLICES - 1 do
        local a0 = arc.angle - width / 2 + k * step
        local a1 = a0 + step
        local s0, c0, s1, c1 = math.sin(a0), math.cos(a0), math.sin(a1), math.cos(a1)
        local soft = (k == 0 or k == SLICES - 1) and 0.45 or 1
        UI.RouteMap.quad(self, cx + s0 * outer, cy - c0 * outer, cx + s1 * outer, cy - c1 * outer,
            cx + s1 * inner, cy - c1 * inner, cx + s0 * inner, cy - c0 * inner, color, alpha * soft)
    end
end

function Layer:tick(arcs, now)
    local close = 0
    for _, arc in ipairs(arcs) do if arc.red then close = close + 1 end end
    if Alarm.settings.sound and close > (self.close or 0) and now - self.lastSound >= SOUND_GAP_MS then
        self.lastSound = now
        getSoundManager():playUISound(SOUND)
    end
    self.close = close
end

function Layer:render()
    local player = getSpecificPlayer(self.pn)
    if not self:wanted(player) then
        self.zombies, self.close = {}, 0
        return
    end
    local now = getTimestampMs()
    if now >= self.nextScan then
        self.nextScan = now + SCAN_MS
        self:scan(player)
    end
    local arcs = Alarm.arcs(Senses.camera(player), self.zombies, MAX_ARCS)
    self.arcs = arcs
    self:tick(arcs, now)
    for _, arc in ipairs(arcs) do self:drawArc(arc, now) end
end

function Alarm.changed() Float.saveSoon(Alarm.save) end

function Alarm.addMenuOption(menu)
    menu:addOption("Zombie warning arcs...", nil, function() UI.Settings.open("arcs") end)
end

local ranges, strengths = {}, {}
for _, r in ipairs(Alarm.RANGES) do ranges[#ranges + 1] = { r, r .. " tiles" } end
for _, choice in ipairs(Alarm.STRENGTHS) do strengths[#strengths + 1] = { choice[1], choice[2] } end

local function bind(row, key)
    row.get = function() return Alarm.settings[key] end
    row.set = function(v) Alarm.settings[key] = v; Alarm.changed() end
    return row
end

Alarm.PAGE = { id = "arcs", title = "Warning arcs", order = 50, resetLabel = "Reset the warning arcs",
    note = "Arcs show in first and third person, not in the isometric view.", why = "The RVF zombie warning arcs are off in Mod Options.",
    enabled = function() return Alarm.layer ~= nil end,
    reset = function() Alarm.settings = Alarm.defaults(); Alarm.save() end, sections = {
    { title = "Warning arcs", rows = {
        bind({ kind = "choice", label = "Warn within", choices = ranges,
            tip = "Arcs at the screen edge show zombies your character can see or hear but your screen does not show. Nothing behind walls or out of earshot." }, "range"),
        bind({ kind = "choice", label = "Strength", choices = strengths,
            tip = "Amber at the edge of your eye, red and pulsing within " .. Alarm.RED_RANGE .. " tiles." }, "strength"),
        bind({ kind = "tick", label = "Sound", tip = "A soft tick when one gets within " .. Alarm.RED_RANGE .. " tiles." }, "sound"),
        bind({ kind = "tick", label = "In a vehicle", tip = "Also warn while you drive or ride." }, "vehicles"),
    } },
} }
UI.Settings.addPage(Alarm.PAGE)

function Alarm.ensure()
    if not getSpecificPlayer(0) then return end
    local wanted = UI.options.hudAlarm == true
    if wanted and not Alarm.layer then
        Alarm.load()
        Alarm.layer = Layer:new(0)
        Alarm.layer:initialise()
        Alarm.layer:instantiate()
        Alarm.layer:addToUIManager()
    elseif not wanted and Alarm.layer then
        Alarm.layer:removeFromUIManager()
        Alarm.layer = nil
    end
end

table.insert(UI.onOptionsApplied, Alarm.ensure)

return Alarm
