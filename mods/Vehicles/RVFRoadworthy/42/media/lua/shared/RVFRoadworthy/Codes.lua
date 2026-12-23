require "RVFRoadworthy/State"

local R = RVFRoadworthy
local State = R.State
local Codes = {}
R.Codes = Codes

Codes.READER = "RVFRoadworthy.CodeReader"
Codes.FLASH_SKILL = 2

-- The reader works from the driver's seat, out of the driver's things or the glove box
function Codes.hasReader(player, vehicle)
    if player:getInventory():containsTypeRecurse(Codes.READER) then return true end
    local box = vehicle:getPartById("GloveBox")
    local inside = box and box:getItemContainer()
    return inside ~= nil and inside:containsTypeRecurse(Codes.READER)
end

-- What still goes wrong keeps its code. Returns how many were cleared
function Codes.clear(state, running, now)
    local kept, cleared = {}, 0
    for _, code in ipairs(State.codeList(state, running, now)) do
        local pid = tostring(code.pid)
        if code.active then kept[pid] = state.codes[pid] else cleared = cleared + 1 end
    end
    state.codes = kept
    return cleared
end

function Codes.understands(player, kind)
    return player:getPerkLevel(Perks.Electricity) >= Codes.FLASH_SKILL
        or R.Jobs.hasRead(player, R.KINDS[kind].petrol and "petrol" or "diesel")
end
