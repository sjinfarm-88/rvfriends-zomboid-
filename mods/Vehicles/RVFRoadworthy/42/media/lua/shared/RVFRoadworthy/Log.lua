require "RVFRoadworthy/Schedule"

-- The service log that stays with the vehicle. Days are counted from 1 March of year 0, so that a date is one number
local R = RVFRoadworthy
local Log = {}
R.Log = Log

local floor = math.floor

function Log.dayNumber(year, month, day)
    if month <= 2 then year, month = year - 1, month + 12 end
    return year * 365 + floor(year / 4) - floor(year / 100) + floor(year / 400) + floor((153 * (month - 3) + 2) / 5) + day - 1
end

function Log.date(number)
    local year = floor((number + 0.5) / 365.2425)
    if Log.dayNumber(year, 3, 1) > number then year = year - 1 end
    local rest = number - Log.dayNumber(year, 3, 1)
    local month = floor((5 * rest + 2) / 153)
    local day = rest - floor((153 * month + 2) / 5) + 1
    month = month + 3
    if month > 12 then year, month = year + 1, month - 12 end
    return year, month, day
end

function Log.short(number)
    local year, month, day = Log.date(number)
    return string.format("%d/%02d/%02d", month, day, year - floor(year / 100) * 100)
end

function Log.today()
    local time = getGameTime()
    return Log.dayNumber(time:getYear(), time:getMonth() + 1, time:getDayPlusOne())
end

function Log.write(state, id, by, parts)
    state.log = state.log or {}
    local log = state.log
    log[#log + 1] = { day = Log.today(), miles = floor(state.miles + 0.5), id = id, by = by, parts = parts }
    while #log > R.LOG_LINES do table.remove(log, 1) end
    state.logged = (state.logged or 0) + 1
end

local LETTERS = "ABCDEFGHJKLMNPRSTW"

local function initial()
    local at = 1 + floor(ZombRandFloat(0, #LETTERS - 0.01))
    return string.sub(LETTERS, at, at) .. "."
end

-- What the last owner wrote down: the services this vehicle really had, none later than the day the world ended
function Log.found(state, now)
    if ZombRandFloat(0, 1) >= R.FOUND_WITH_A_LOG then return end
    local by, last = initial() .. initial(), Log.today() - floor(now / 24)
    local log = {}
    for id, done in pairs(state.done) do
        local plan = R.SERVICES[id].on[state.kind]
        local ago = math.max((now - done.at) / 24, (state.miles - done.miles) / R.FOUND_MILES_A_DAY[state.kind])
        if plan then log[#log + 1] = { day = math.min(last, Log.today() - floor(ago)), miles = floor(done.miles + 0.5), id = id, by = by } end
    end
    table.sort(log, function(a, b)
        if a.miles ~= b.miles then return a.miles < b.miles end
        return a.id < b.id
    end)
    for i = 2, #log do log[i].day = math.max(log[i].day, log[i - 1].day) end
    state.log, state.logged = log, #log
end
