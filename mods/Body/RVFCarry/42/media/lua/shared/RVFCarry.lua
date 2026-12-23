RVFCarry = RVFCarry or {}
local C = RVFCarry

C.LOWEST_STOP, C.HIGHEST_STOP = 50, 100
C.sources = C.sources or {}

-- For other mods, from a file in media/lua/server: amountFor(player) is added to the game's base of 8, before Strength
function C.addSource(id, amountFor)
    C.sources[id] = amountFor
end

function C.bonus(player)
    local total = 0
    for id, amountFor in pairs(C.sources) do
        local ok, amount = pcall(amountFor, player)
        if ok then
            total = total + (tonumber(amount) or 0)
        else
            C.sources[id] = nil
            print("[RVFCarry] " .. id .. " failed and gives no carry bonus until the next start: " .. tostring(amount))
        end
    end
    return math.floor(total + 0.5)
end

-- What the game calls max weight, without the points it takes off for hunger, wounds and illness
function C.comfort(player)
    return math.floor(math.floor(player:getMaxWeightBase() * player:getWeightMod()) * player:getMaxWeightDelta())
end

function C.stopFor(player)
    local options = SandboxVars.RVFCarry
    local stop = math.floor(C.comfort(player) * (options and options.StopTimes or 2))
    return math.max(C.LOWEST_STOP, math.min(C.HIGHEST_STOP, stop))
end

-- The server file replaces this; on a client of a hosted game the server does the work
function C.refresh() end

local info = getModInfoByID("RVFCarry")
print("[RVFCarry] " .. tostring(info and info:getModVersion()) .. " ready")
