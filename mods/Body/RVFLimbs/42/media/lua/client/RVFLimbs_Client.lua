require "RVFLimbs/Slots"
require "RVFLimbs/Dress"

if not isClient() then return end

local L = RVFLimbs
local lastCovered = {}

local function coveredText(player)
    local pieces = {}
    for piece, how in pairs(L.coveredPieces(player:getWornItems())) do pieces[#pieces + 1] = piece .. how end
    table.sort(pieces)
    return table.concat(pieces, ",")
end

-- Forced by the game: a server doesn't fire OnClothingUpdated for a change of clothes.
Events.OnClothingUpdated.Add(function(character)
    if not instanceof(character, "IsoPlayer") or not character:isLocalPlayer() then return end
    local index, covered = character:getPlayerNum(), coveredText(character)
    if covered == lastCovered[index] then return end
    lastCovered[index] = covered
    sendClientCommand(character, L.MODULE, "clothes", {})
end)
