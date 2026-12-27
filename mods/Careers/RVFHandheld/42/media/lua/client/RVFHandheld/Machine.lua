require "RVFHandheld/Float"
require "RVFHandheld/Rack"

local H = RVFHandheld
local Float, Rack = H.Float, H.Rack
if H.Machine then return end

local FILE = "RVFHandheld_rack.txt"
local MOST_TAPE = 12
local STATIONS = { "crew", "news", "cb", "wx" }

local Machine = {}
H.Machine = Machine

local SETTINGS = {
    size = { "small", "middle", "large" }, glass = { "bright", "dim", "auto" }, sound = { "off", "low", "full" },
}
Machine.CHOICES, Machine.MOST_TAPE = SETTINGS, MOST_TAPE
Machine.ORDER = { "size", "glass", "sound" }

local function defaults()
    return { stop = 10, station = "news", zoom = 1, mic = false, size = "large", glass = "auto", sound = "full", tape = "CONVOY 1" }
end

local function has(list, value)
    for _, entry in ipairs(list) do
        if entry == value then return true end
    end
    return false
end

Machine.now = defaults()

function Machine.save()
    Float.writeValues(FILE, Machine.now)
end

function Machine.load()
    local values, now = Float.readValues(FILE), defaults()
    now.stop = H.clamp(math.floor(tonumber(values.stop) or now.stop), 0, Rack.KNOB_STOPS - 1)
    now.zoom = H.clamp(math.floor(tonumber(values.zoom) or now.zoom), 1, 3)
    if has(STATIONS, values.station) then now.station = values.station end
    for name, choices in pairs(SETTINGS) do
        if has(choices, values[name]) then now[name] = values[name] end
    end
    if values.tape then now.tape = values.tape:sub(1, MOST_TAPE) end
    Machine.now = now
end

function Machine.set(name, value)
    if Machine.now[name] == value then return end
    Machine.now[name] = value
    Float.saveSoon(Machine.save)
end

function Machine.isOn()
    return Machine.now.stop > 0
end

function Machine.toggle()
    if Machine.isOn() then
        Machine.before = Machine.now.stop
        Machine.set("stop", 0)
    else
        Machine.set("stop", Machine.before or defaults().stop)
    end
end

function Machine.play(sound)
    if Machine.now.sound == "off" then return end
    getSoundManager():playUISound("RVFHandheld_" .. sound .. "_" .. Machine.now.sound)
end

Events.OnGameStart.Add(Machine.load)
