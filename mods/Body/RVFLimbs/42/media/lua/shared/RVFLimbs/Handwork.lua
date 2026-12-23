require "TimedActions/ISBaseTimedAction"
require "RVFLimbs/Losing"

local L = RVFLimbs
local PACE = { [0] = 2.5, [1] = 1.5, [2] = 1 }

function L.handworkPace(character)
    local record = instanceof(character, "IsoPlayer") and not character:isDead() and L.record(character)
    return record and PACE[L.workingHands(record)] or 1
end

local adjust = ISBaseTimedAction.adjustMaxTime
function ISBaseTimedAction:adjustMaxTime(maxTime)
    local time = adjust(self, maxTime)
    return time > 1 and time * L.handworkPace(self.character) or time
end

return L
