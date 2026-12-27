local Gun = require("RVFGuns/Gun")
local Launcher = require("RVFGuns/Launcher")

local function wasFired(player, gun)
    local info = Gun.info(gun)
    if not info or not info.throws or not player:isLocalPlayer() then return end
    local x, y = Launcher.way(player)
    Launcher.shoot(player, gun, x, y)
    if isClient() then sendClientCommand(player, "RVFGuns", "launch", { x = x, y = y }) end
end

Events.OnWeaponSwingHitPoint.Add(wasFired)
