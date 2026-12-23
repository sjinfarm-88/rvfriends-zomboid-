RVFRoadPhysics = RVFRoadPhysics or {}

-- Speeds in m/s. Places on the body run from -1 to 1: atLeft 1 is the driver's side, atFront 1 the front bumper.
-- How deep the metal goes follows crash tests: nothing below about 5 mph, about half a metre at 30 mph into a wall.
local D = {}
RVFRoadPhysics.Damage = D

local BUMPERS_TAKE = 2.2
local CRUSH_PER_SPEED = 0.045
local NARROW = 1.3
local CORNER = 0.4
-- A guard stands this far in front of the metal, in metres: up to the first it does all it can, past the second it is folded flat
local GUARD_HOLDS, GUARD_FOLDS = 0.10, 0.40

local function ramp(x, from, to)
    return math.max(0, math.min(1, (x - from) / (to - from)))
end

--- Which face was hit, and on which side of it: "front", "left", "rear" or "right", then the place along that face from -1 to 1.
function D.face(report)
    if math.abs(report.dvFront) >= math.abs(report.dvLeft) then
        return report.dvFront <= 0 and "front" or "rear", report.atLeft
    end
    return report.dvLeft <= 0 and "left" or "right", report.atFront
end

function D.zone(report)
    if not report.onWheels then return report.rolls % 4 == 2 and "roof" or (report.dvLeft <= 0 and "left" or "right") end
    if math.abs(report.dvUp) > 2 * math.max(math.abs(report.dvFront), math.abs(report.dvLeft)) then return "underbody" end
    local face, along = D.face(report)
    if face == "left" or face == "right" then return face end
    if along > CORNER then return face .. "Left" end
    if along < -CORNER then return face .. "Right" end
    return face
end

function D.speedLost(report)
    return math.sqrt(report.dvLeft ^ 2 + report.dvFront ^ 2 + report.dvUp ^ 2)
end

local function crush(report, face, corner)
    local depth = math.max(0, CRUSH_PER_SPEED * (D.speedLost(report) - BUMPERS_TAKE))
    if report.hit == "tree" then depth = depth * NARROW end
    if face == "left" or face == "right" then depth = depth * 1.4 elseif face == "rear" then depth = depth * 1.1 end
    return corner and depth * 1.1 or depth
end

-- Trevor's pick: parts lose about half of what the crash tests say, less forgiving only in wrecks
local function soften(c)
    return 0.5 + 0.4 * ramp(c, 0.9, 1.8)
end

local function front(put, c, along, wide)
    local left, right = along > CORNER, along < -CORNER
    local middle = not left and not right
    if left or wide or c > 0.3 and middle then put("HeadlightLeft", ramp(c, 0.02, 0.12)) end
    if right or wide or c > 0.3 and middle then put("HeadlightRight", ramp(c, 0.02, 0.12)) end
    put("EngineDoor", ramp(c, 0.05, 0.45))
    put("Engine", ramp(c, 0.15, 0.75) * (middle and 1.15 or 0.7))
    put("Windshield", ramp(c, 0.3, 0.75))
    for side, hit in pairs({ Left = left, Right = right }) do
        if hit or wide and c > 0.5 then
            put("SuspensionFront" .. side, ramp(c, 0.2, 0.6) * 0.85)
            put("BrakeFront" .. side, ramp(c, 0.35, 0.8) * 0.6)
            put("TireFront" .. side, ramp(c, 0.35, 0.6))
            put("DoorFront" .. side, ramp(c, 0.45, 0.9) * 0.7)
        end
    end
    return { [0] = ramp(c, 0.6, 1.1), [1] = ramp(c, 0.6, 1.1) }
end

local function rear(put, c, along, wide)
    local left, right = along > CORNER, along < -CORNER
    if left or wide then put("HeadlightRearLeft", ramp(c, 0.02, 0.12)) end
    if right or wide then put("HeadlightRearRight", ramp(c, 0.02, 0.12)) end
    put("TrunkDoor", ramp(c, 0.04, 0.4))
    put("DoorRear", ramp(c, 0.04, 0.4))
    put("TruckBed", ramp(c, 0.15, 0.6))
    put("WindshieldRear", ramp(c, 0.25, 0.6))
    put("Muffler", ramp(c, 0.12, 0.5))
    put("GasTank", ramp(c, 0.4, 0.9) * 0.6)
    return {}
end

local FENDER, FRONT_DOOR, REAR_DOOR = 0.5, -0.1, -0.45

local function side(put, c, along, name)
    if along > FENDER then
        put("EngineDoor", ramp(c, 0.2, 0.7) * 0.6)
        put("Headlight" .. name, ramp(c, 0.1, 0.3))
        put("SuspensionFront" .. name, ramp(c, 0.2, 0.6) * 0.85)
        put("BrakeFront" .. name, ramp(c, 0.35, 0.8) * 0.6)
        put("TireFront" .. name, ramp(c, 0.3, 0.6))
        put("Engine", ramp(c, 0.5, 1.2) * 0.5)
        return {}
    elseif along > REAR_DOOR then
        local door = along > FRONT_DOOR and "Front" or "Rear"
        put("Door" .. door .. name, ramp(c, 0.03, 0.45))
        put("Window" .. door .. name, ramp(c, 0.04, 0.16))
        if door == "Front" then put("Windshield", ramp(c, 0.35, 0.8)) end
        local seat = (door == "Front" and 0 or 2) + (name == "Left" and 0 or 1)
        return { [seat] = ramp(c, 0.12, 0.45) }
    end
    put("TruckBed", ramp(c, 0.04, 0.5))
    put("SuspensionRear" .. name, ramp(c, 0.2, 0.6) * 0.85)
    put("BrakeRear" .. name, ramp(c, 0.35, 0.8) * 0.6)
    put("TireRear" .. name, ramp(c, 0.3, 0.6))
    put("GasTank", ramp(c, 0.35, 0.9) * 0.6)
    put("HeadlightRear" .. name, ramp(c, 0.1, 0.3))
    return {}
end

local WINDOWS = { "WindowFrontLeft", "WindowFrontRight", "WindowMiddleLeft", "WindowMiddleRight", "WindowRearLeft", "WindowRearRight" }

local function onTheRoof(put, c)
    put("Windshield", ramp(c, 0.02, 0.3))
    put("WindshieldRear", ramp(c, 0.02, 0.3))
    for _, window in ipairs(WINDOWS) do put(window, ramp(c, 0.04, 0.3)) end
    put("EngineDoor", ramp(c, 0.1, 0.6) * 0.6)
    return {}
end

local function onTheSide(put, c, name)
    for _, place in ipairs({ "Front", "Middle", "Rear" }) do
        put("Window" .. place .. name, ramp(c, 0.02, 0.2))
        put("Door" .. place .. name, ramp(c, 0.05, 0.6) * 0.7)
    end
    return {}
end

local function underneath(put, c)
    for _, place in ipairs({ "FrontLeft", "FrontRight", "RearLeft", "RearRight" }) do put("Suspension" .. place, ramp(c, 0.15, 0.6) * 0.6) end
    put("Muffler", ramp(c, 0.1, 0.5) * 0.7)
    put("GasTank", ramp(c, 0.4, 1) * 0.4)
    return {}
end

local function pastGuard(share, c)
    return share + (1 - share) * ramp(c, GUARD_HOLDS, GUARD_FOLDS)
end

--- @param guard share of a light hit that a bolt-on guard on that end lets through, and guardPart the part that takes the rest; both may be nil
--- @return share of its condition each part loses, by part id, and how far the body is pushed into each seat, by seat number
function D.of(report, guard, guardPart)
    local parts = {}
    local zone = D.zone(report)
    local face, along = D.face(report)
    local corner = (face == "front" or face == "rear") and math.abs(along) > CORNER
    local c = crush(report, zone ~= "underbody" and face or nil, corner)
    local through = guard and pastGuard(guard, c) or 1
    local function put(id, share)
        local loss = math.min(1, share) * soften(c) * through
        if loss > 0.02 then parts[id] = math.max(parts[id] or 0, loss) end
    end
    local wide = report.hit ~= "tree" and not corner
    local seats
    if zone == "roof" then seats = onTheRoof(put, c)
    elseif zone == "underbody" then seats = underneath(put, c)
    elseif not report.onWheels then seats = onTheSide(put, c, zone == "left" and "Left" or "Right")
    elseif face == "front" then seats = front(put, c, along, wide)
    elseif face == "rear" then seats = rear(put, c, along, wide)
    else seats = side(put, c, along, face == "left" and "Left" or "Right") end
    if guardPart and c > 0 then parts[guardPart] = ramp(c, 0, 0.6) * soften(c) end
    return parts, seats, c
end

function D.guardedEnd(report)
    local zone = D.zone(report)
    return zone:find("^front") and "front" or zone:find("^rear") and "rear" or nil
end
