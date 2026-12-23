require "RVFHandheld/Bonuses"

local H = RVFHandheld

-- The game does not save the carry base, so a player object made by a reload or relog starts from the plain value again
local given = {}

function H.applyCarry(player)
    local name = H.nameOf(player)
    local wanted = math.floor(H.bonus(player, "carry") + 0.5)
    local last = given[name]
    local had = last and last.player == player and last.amount or 0
    if wanted == had then return end
    player:setMaxWeightBase(math.max(1, player:getMaxWeightBase() - had + wanted))
    given[name] = { player = player, amount = wanted }
end
