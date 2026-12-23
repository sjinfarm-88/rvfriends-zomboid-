local Catalog = require("RVFGuns/Catalog")

local roundsInBurst = 0
local triggerHeld = nil

-- Runs only while a burst is under way: from its first round until the trigger is let go.
local function waitForRelease()
    if triggerHeld:isAttackButtonDown() then return end
    triggerHeld:setBannedAttacking(false)
    triggerHeld, roundsInBurst = nil, 0
    Events.OnTick.Remove(waitForRelease)
end

local function countBurst(player, gun)
    if not instanceof(player, "IsoPlayer") or not player:isLocalPlayer() then return end
    local info = Catalog.of(gun:getFullType())
    if not info or not info.burst or gun:getFireMode() ~= "Auto" then return end
    if not triggerHeld then
        triggerHeld = player
        Events.OnTick.Add(waitForRelease)
    end
    roundsInBurst = roundsInBurst + 1
    if roundsInBurst >= info.burst then triggerHeld:setBannedAttacking(true) end
end

Events.OnWeaponSwingHitPoint.Add(countBurst)
