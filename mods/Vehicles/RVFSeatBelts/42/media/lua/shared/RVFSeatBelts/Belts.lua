RVFSeatBelts = RVFSeatBelts or {}
local B = RVFSeatBelts

B.MODULE = "RVFSeatBelts"
B.records = {}

B.YEARS = { front = 1968, frontLap = 1964, rear = 1990 }

local NO_BELTS = { "burnt", "smashed", "motorc", "motorb", "dirtb", "bicycle", "trailer", "ford8n", "ferret", "commando" }
local DRIVER_LAP_ONLY = { "tourcoach", "bus$", "bus_", "fhqb10m" }
local LAP_CABS = { "semitruck", "w900", "ws4900", "petyarbuilt", "isuzubox", "oshkosh", "m911", "mankat", "amgeneral" }
local HOMES = { "motorhome", "dashroamer", "whennyago", "rollingrefuge", "gridrv", "chieftain" }

-- Share of the injury a belt prevents, by where the crash came from. Front seats: NHTSA 809199; lap belts: NHTSA 808945.
B.CUT = {
    shoulder = { any = 0.5, front = 0.5, side = 0.21, roof = 0.74, rear = 0.56 },
    lap = { any = 0.32, front = 0.05, side = 0.2, roof = 0.6, rear = 0.35 },
}
-- Share of the concussion risk that is left.
B.CONCUSSION = {
    shoulder = { any = 0.33, front = 0.33, side = 0.75, roof = 0.25, rear = 0.4 },
    lap = { any = 0.7, front = 0.95, side = 0.8, roof = 0.4, rear = 0.6 },
}

local function matches(name, patterns)
    for _, pattern in ipairs(patterns) do
        if name:find(pattern) then return true end
    end
    return false
end

local own = {}
function B.setBelts(scriptName, seats)
    own[scriptName] = seats
end

function B.beltOfSeat(scriptName, seatId, seat)
    local listed = own[scriptName]
    if listed then return listed[seatId] or nil end
    local name = scriptName:lower():gsub("^.*%.", "")
    if matches(name, NO_BELTS) then return nil end
    if matches(name, DRIVER_LAP_ONLY) then return seat == 0 and "lap" or nil end
    local front = seatId:find("Front") ~= nil or seat == 0
    if matches(name, LAP_CABS) then return front and "lap" or nil end
    if seatId == "Middle" or seatId:find("FrontMiddle") or seatId:find("MiddleFront") then return "lap" end
    if matches(name, HOMES) then return front and "shoulder" or "lap" end
    local year = tonumber(name:match("^fhq(%d%d)%a") or name:match("^kg(%d%d)%a") or name:match("^(%d%d)%a"))
    if not year or year < 30 then return "shoulder" end
    year = 1900 + year
    if front then
        return year >= B.YEARS.front and "shoulder" or year >= B.YEARS.frontLap and "lap" or nil
    end
    return year >= B.YEARS.rear and "shoulder" or year >= B.YEARS.front and "lap" or nil
end

function B.beltFor(vehicle, seat)
    local script = vehicle and seat and seat >= 0 and vehicle:getScript()
    if not script or seat >= script:getPassengerCount() then return nil end
    return B.beltOfSeat(script:getName(), tostring(script:getPassenger(seat):getId()), seat)
end

function B.user(player)
    return tostring(player:getUsername() or "")
end

function B.worn(player)
    local rec = B.records[B.user(player)]
    local vehicle = rec and rec.seat and player:getVehicle()
    if not vehicle then return nil end
    local seat = vehicle:getSeat(player)
    return seat == rec.seat and B.beltFor(vehicle, seat) or nil
end

function B.zone(zone)
    local crash = RVFCrash and RVFCrash.now
    zone = zone or crash and crash.zone
    if not zone or zone == "underbody" then return "any" end
    if zone:find("^front") then return "front" elseif zone:find("^rear") then return "rear" elseif zone == "roof" then return "roof" end
    return "side"
end

function B.concussionShare(player)
    local belt = B.worn(player)
    return belt and B.CONCUSSION[belt][B.zone()] or 1
end
