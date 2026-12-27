if not isServer() then return end

local Gun = require("RVFGuns/Gun")
local Launcher = require("RVFGuns/Launcher")
require("TimedActions/ISReloadWeaponAction")

local SECONDS_FOR_THE_AIM = 5
local hasThrown, firedAt = {}, {}

local function isLauncher(gun)
    local info = Gun.info(gun)
    return info and info.throws
end

-- The shot and its aim come in two messages, in any order, and the shot takes the round out of the gun.
local function hadRound(gun)
    return gun:getCurrentAmmoCount() > 0 or getTimestamp() - (firedAt[gun:getID()] or 0) <= SECONDS_FOR_THE_AIM
end

local function wasFired(_, gun)
    if isLauncher(gun) then firedAt[gun:getID()] = getTimestamp() end
end

-- On a client the grenade only flies; the server's own is the one that explodes.
local function onClientCommand(module, command, player, args)
    if module ~= "RVFGuns" or command ~= "launch" then return end
    local gun = player:getPrimaryHandItem()
    if not isLauncher(gun) or hasThrown[gun:getID()] or not hadRound(gun) then return end
    local x, y = args and args.x, args and args.y
    if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then return end
    hasThrown[gun:getID()] = true
    Launcher.shoot(player, gun, Launcher.within(x, y))
end

local loadAmmo = ISReloadWeaponAction.loadAmmo
function ISReloadWeaponAction:loadAmmo(...)
    if isLauncher(self.gun) then hasThrown[self.gun:getID()], firedAt[self.gun:getID()] = nil, nil end
    return loadAmmo(self, ...)
end

Events.OnClientCommand.Add(onClientCommand)
Events.OnWeaponSwingHitPoint.Add(wasFired)
