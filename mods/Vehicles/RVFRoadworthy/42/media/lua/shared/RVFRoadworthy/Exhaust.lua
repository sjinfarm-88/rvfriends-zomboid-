require "RVFRoadworthy/Kinds"

-- Exhaust fluid (DEF) for engines from 2010 on. state.def = how full its tank is, 0 to 1. Figures from Prevost's D13 manual, pages 45 and 49
local R = RVFRoadworthy
local Exhaust = {}
R.Exhaust = Exhaust

Exhaust.TANKS_OF_DIESEL = 2
Exhaust.SHARE_OF_FUEL = 0.04
Exhaust.LOW = 0.12
Exhaust.EMPTY_POWER = 0.75
Exhaust.STANDS_BEFORE_CRAWL = 20
Exhaust.FILLS_BEFORE_CRAWL = 0.15
Exhaust.CRAWL_KMH = 8
Exhaust.JUG_LITRES = 9.5
Exhaust.FULL_ENOUGH = 0.9

function Exhaust.fitted(state)
    return R.KINDS[state.kind].exhaustFluid == true
end

function Exhaust.level(state)
    return state.def or 1
end

local function holds(tankSize)
    return Exhaust.TANKS_OF_DIESEL * Exhaust.SHARE_OF_FUEL * tankSize
end

-- burnt and filled in litres of diesel since the last look, stood in minutes without moving
function Exhaust.step(state, burnt, filled, stood, tankSize)
    if not Exhaust.fitted(state) or tankSize <= 0 then return end
    state.defHolds = holds(tankSize)
    state.def = math.max(0, Exhaust.level(state) - burnt / Exhaust.TANKS_OF_DIESEL / tankSize)
    if state.def > 0 then
        state.defStood, state.crawls = nil, nil
        return
    end
    state.defStood = (state.defStood or 0) + stood
    if state.defStood >= Exhaust.STANDS_BEFORE_CRAWL or filled > Exhaust.FILLS_BEFORE_CRAWL * tankSize then state.crawls = true end
end

function Exhaust.power(state)
    return Exhaust.fitted(state) and Exhaust.level(state) <= 0 and Exhaust.EMPTY_POWER or 1
end

function Exhaust.isLow(state)
    return Exhaust.fitted(state) and Exhaust.level(state) <= Exhaust.LOW
end

function Exhaust.isEmpty(state)
    return Exhaust.fitted(state) and Exhaust.level(state) <= 0
end

function Exhaust.offered(state)
    return Exhaust.fitted(state) and Exhaust.level(state) < Exhaust.FULL_ENOUGH
end

function Exhaust.pressing(state)
    return Exhaust.isEmpty(state) and R.OVERDUE or Exhaust.isLow(state) and 1 or 0
end

function Exhaust.pour(state)
    state.def = math.min(1, Exhaust.level(state) + Exhaust.JUG_LITRES / (state.defHolds or 2 * Exhaust.JUG_LITRES))
    state.defStood, state.crawls = nil, nil
end

function Exhaust.view(state)
    if not Exhaust.fitted(state) then return nil end
    return { level = math.floor(Exhaust.level(state) * 100 + 0.5) / 100, low = Exhaust.isLow(state), empty = Exhaust.isEmpty(state), crawls = state.crawls == true }
end

function Exhaust.key(view)
    return view and view.level .. tostring(view.crawls) or ""
end
