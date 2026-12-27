local Catalog = require("RVFGuns/Catalog")

local roundsInBurst = {}

local function waitForRelease()
    local anyoneFires = false
    for player in pairs(roundsInBurst) do
        if player:isAttackButtonDown() then
            anyoneFires = true
        else
            player:setBannedAttacking(false)
            roundsInBurst[player] = nil
        end
    end
    if not anyoneFires then Events.OnTick.Remove(waitForRelease) end
end

local function isEmpty(list)
    for _ in pairs(list) do return false end
    return true
end

local function countBurst(player, gun)
    if not instanceof(player, "IsoPlayer") or not player:isLocalPlayer() then return end
    local info = Catalog.of(gun:getFullType())
    if not info or not info.burst or gun:getFireMode() ~= "Auto" then return end
    if isEmpty(roundsInBurst) then Events.OnTick.Add(waitForRelease) end
    roundsInBurst[player] = (roundsInBurst[player] or 0) + 1
    if roundsInBurst[player] >= info.burst then player:setBannedAttacking(true) end
end

Events.OnWeaponSwingHitPoint.Add(countBurst)
