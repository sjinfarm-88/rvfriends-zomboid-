if isClient() then return end
require "RVFBody/Worn"
require "RVFBody_Server"

local B = RVFBody
local S = B.Server

function S.showParts(p)
    if p:isDead() then return end
    local rec, wanted = S.record(p), {}
    for slotId in pairs(B.WORN_KINDS) do
        local itemType = B.wornPart(rec, slotId, p)
        if itemType then wanted[itemType] = true end
    end
    if not B.wearParts(p:getHumanVisual(), wanted) then return end
    if isServer() then sendHumanVisual(p) else p:resetModelNextFrame() end
end

B.onSlotChange(function(username, slotId)
    if not B.WORN_KINDS[slotId] then return end
    for _, p in ipairs(S.players()) do
        if S.user(p) == username then S.showParts(p) end
    end
end)

Events.EveryOneMinute.Add(function()
    for _, p in ipairs(S.players()) do S.showParts(p) end
end)

Events.OnClothingUpdated.Add(function(character)
    if instanceof(character, "IsoPlayer") and S.isPlayer(character) then S.showParts(character) end
end)
