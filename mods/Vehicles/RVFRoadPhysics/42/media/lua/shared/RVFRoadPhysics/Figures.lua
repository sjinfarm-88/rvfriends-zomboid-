require "RVFRoadPhysics/Cars"

-- Finds the real figures of a vehicle for the Java side, which asks about each driven car once a second.
-- The same table must come back as long as nothing changed, because Java compares tables, not their contents.
local R = RVFRoadPhysics
local NM_PER_LBFT = 1.3558
local ready = {}

local function curve(pairsOfTorque, scale)
    local rpm, nm = {}, {}
    for i = 1, #pairsOfTorque, 2 do
        rpm[#rpm + 1] = pairsOfTorque[i]
        nm[#nm + 1] = pairsOfTorque[i + 1] * scale
    end
    return rpm, nm
end

local function fromKind(kind)
    local rpm, nm = curve(kind.torque, NM_PER_LBFT)
    return {
        kg = kind.kg, front = kind.front, height = kind.height, wheelbase = kind.wheelbase, drives = kind.drives, drag = kind.drag,
        grip = kind.grip, brakes = kind.brakes, antilock = kind.antilock, automatic = kind.automatic,
        rpm = rpm, nm = nm, best = kind.best, idle = kind.idle, redline = kind.redline,
        ratios = kind.gearbox.ratios, reverse = kind.gearbox.reverse, axle = kind.axle, tire = kind.tire,
    }
end

local LIGHT_ENGINE = "i4_23"
local OVER_THE_FRONT_WHEELS = 0.95

local function fromOurVehicle(physics, engineId, gearboxId)
    local engine, data = RVFVehicles.engines[engineId], RVFVehicles.engineData[engineId]
    local base = physics.massKg[LIGHT_ENGINE] or physics.massKg[engineId]
    local kg = physics.massKg[engineId] or base
    local figures = {
        kg = kg, front = (base * physics.frontShare + (kg - base) * OVER_THE_FRONT_WHEELS) / kg, height = physics.cgHeight,
        wheelbase = physics.wheelbase, drives = physics.driven, drag = physics.dragArea,
    }
    if not engine or not data then return figures end
    local boxes = physics.gearboxesByEngine and physics.gearboxesByEngine[engineId] or physics.gearboxes
    local box = boxes[gearboxId] or physics.gearboxes[gearboxId]
    figures.rpm, figures.nm = {}, {}
    for i, point in ipairs(data.torque) do figures.rpm[i], figures.nm[i] = point[1], point[2] end
    figures.best, figures.idle, figures.redline = data.hp[1], data.idle, data.redline
    figures.ratios, figures.reverse, figures.axle = box.ratios, box.reverse, physics.final
    figures.automatic = string.find(gearboxId, "auto", 1, true) ~= nil
    figures.tire = physics.tire.rim * 0.0127 + physics.tire.width * physics.tire.aspect / 100000
    figures.gamePower, figures.top = engine.power, engine.topSpeed
    return figures
end

local function once(key, make, ...)
    if not ready[key] then ready[key] = make(...) end
    return ready[key]
end

--- For other mods: the figures of a vehicle in the shape of one entry of RVFRoadPhysics.kinds, in lb-ft, kg and metres.
function R.register(scriptName, figures)
    R.kinds[scriptName] = figures
    R.cars[scriptName] = scriptName
    ready[scriptName] = nil
end

function R.figures(vehicle)
    local name = vehicle:getScriptName()
    local physics = RVFVehicles and RVFVehicles.physics and RVFVehicles.physics[name]
    if physics then
        local engine, gearbox = RVFVehicles.fittedEngine(vehicle) or "none", RVFVehicles.factoryGearbox(vehicle) or "manual5"
        return once(name .. "|" .. engine .. "|" .. gearbox, fromOurVehicle, physics, engine, gearbox)
    end
    local kind = R.cars[name]
    return kind and once(kind, fromKind, R.kinds[kind])
end
