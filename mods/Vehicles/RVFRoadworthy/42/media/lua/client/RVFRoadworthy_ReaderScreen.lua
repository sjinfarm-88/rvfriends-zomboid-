require "RVFRoadworthy_DashRead"

-- What the code reader's four lines of twenty letters say
local R = RVFRoadworthy
local Screen = {}
R.ReaderScreen = Screen

local WIDTH = 20
local MPH = 0.621371
local BRAKE_CODES = { [117] = true, [118] = true }
local SAYS_MS = 2500

local function sides(left, right)
    return left .. string.rep(" ", math.max(1, WIDTH - #left - #right)) .. right
end

local function centred(text)
    return string.rep(" ", math.floor((WIDTH - #text) / 2)) .. text
end

local function whole(value)
    return tostring(math.floor(value + 0.5))
end

local function fuelLeft(vehicle)
    local tank = vehicle:getPartById("GasTank")
    return whole(100 * tank:getContainerContentAmount() / math.max(1, tank:getContainerCapacity())) .. " %"
end

local LIVE = {
    { "OIL PRESSURE", function(_, snap, on) return (on and snap.oil and whole(snap.oil) or "0") .. " PSI" end },
    { "COOLANT", function(_, snap) return snap.coolant and whole(snap.coolant) .. " F" end },
    { "TURBO BOOST", function(_, snap) return snap.boost and whole(snap.boost * 100) .. " % OF NEW" end },
    { "BATTERY", function(vehicle) return string.format("%.1f VOLTS", R.Client.volts(vehicle)) end },
    { "AIR FRONT / REAR", function(_, snap) return snap.front and whole(snap.front) .. " / " .. whole(snap.rear) .. " PSI" end },
    { "ENGINE POWER", function(_, snap) return whole((snap.power or 1) * 100) .. " %" end },
    { "ROAD SPEED", function(vehicle) return whole(math.abs(vehicle:getCurrentSpeedKmHour()) * BaseVehicle.getFakeSpeedModifier() * MPH) .. " MPH" end },
    { "FUEL", fuelLeft },
    { "EXHAUST FLUID", function(_, snap) return snap.def and whole(snap.def.level * 100) .. " %" end },
    [0] = { "ENGINE HOURS", function(_, snap) return snap.engineHours and whole(snap.engineHours) end },
}

function Screen.new()
    return { mode = "start", at = 1, saysUntil = 0 }
end

local function own(code)
    return BRAKE_CODES[code.pid] and "BRAKES" or "ENGINE"
end

local function count(codes, chosen)
    local n = 0
    for _, code in ipairs(codes) do
        if own(code) == own(chosen) and code.active == chosen.active then n = n + 1 end
    end
    return n
end

local function codeLines(view, codes)
    local code = codes[view.at]
    if not code then return { "ENGINE AND BRAKES", "NO FAULT CODES", "", "1-9,0=LIVE VALUES" } end
    local number = code.flash and "CODE " .. code.flash or "FMI " .. code.fmi
    return {
        sides(own(code), count(codes, code) .. (code.active and " ACTIVE" or " STORED")),
        sides(number, "PID " .. code.pid),
        string.upper(code.text),
        "ENTER=NEXT  FN=CLEAR",
    }
end

function Screen.lines(view, vehicle, snap, ms)
    if not R.DashRead.powered(vehicle) then return nil end
    if not snap then return { "PLEASE WAIT", "", "", "" } end
    local lines
    if view.mode == "codes" then
        lines = codeLines(view, snap.codes)
    elseif view.mode == "live" then
        local name, read = LIVE[view.key][1], LIVE[view.key][2]
        lines = { sides("LIVE VALUE", view.key .. "/9"), name, centred(read(vehicle, snap, vehicle:isEngineRunning()) or "NOT FITTED"), "ENTER=CODES" }
    else
        lines = { "LONG HAUL", "DIESEL CODE READER", "ENTER=CODES", "1-9,0=LIVE VALUES" }
    end
    if ms < view.saysUntil then lines[4] = view.says end
    return lines
end

function Screen.say(view, text, ms)
    view.says, view.saysUntil = text, ms + SAYS_MS
end

-- Returns true when the driver asks for the codes to be cleared
function Screen.press(view, key, snap, ms)
    if not snap then return false end
    if key == "ENTER" then
        view.at = view.mode == "codes" and view.at < #snap.codes and view.at + 1 or 1
        view.mode, view.saysUntil = "codes", 0
    elseif key ~= "FN" then
        view.mode, view.key, view.saysUntil = "live", tonumber(key), 0
    elseif view.mode == "codes" and #snap.codes > 0 then
        for _, code in ipairs(snap.codes) do
            if not code.active then
                view.at = 1
                Screen.say(view, "STORED CODES CLEARED", ms)
                return true
            end
        end
        Screen.say(view, "MEND THE FAULT FIRST", ms)
    end
    return false
end
