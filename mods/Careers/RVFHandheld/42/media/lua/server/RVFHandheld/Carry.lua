if isClient() then return end
require "RVFHandheld/Bonuses"

local H = RVFHandheld

if RVFCarry then
    RVFCarry.addSource(H.MODULE, function(player) return H.bonus(player, "carry") end)
end
