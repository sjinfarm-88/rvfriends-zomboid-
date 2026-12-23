if not isServer() then return end

local Gun = require("RVFGuns/Gun")
local Launcher = require("RVFGuns/Launcher")

local SECONDS_BETWEEN = 1
local lastShot = {}

-- On a client the grenade only flies; the server's own is the one that explodes.
local function onClientCommand(module, command, player, args)
    if module ~= "RVFGuns" or command ~= "launch" then return end
    local gun, now = player:getPrimaryHandItem(), getTimestamp()
    local info = Gun.info(gun)
    if not info or not info.throws or now - (lastShot[player:getOnlineID()] or 0) < SECONDS_BETWEEN then return end
    lastShot[player:getOnlineID()] = now
    Launcher.shoot(player, gun, Launcher.within(tonumber(args.x) or 0, tonumber(args.y) or 0))
end

Events.OnClientCommand.Add(onClientCommand)
