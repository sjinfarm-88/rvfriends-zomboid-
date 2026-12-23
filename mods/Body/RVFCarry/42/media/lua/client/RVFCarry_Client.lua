-- In a hosted game the server works out the stop and each player's own game copies it
local told = {}

local function keepStop()
    if not isClient() then return end
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and not player:isDead() then
            local known = told[i]
            if not known or known.player ~= player then
                sendClientCommand(player, "RVFCarry", "ask", {})
            elseif player:getInventory():getCapacity() ~= known.stop then
                player:getInventory():setCapacity(known.stop)
            end
        end
    end
end

Events.EveryOneMinute.Add(keepStop)
Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "RVFCarry" or command ~= "stop" then return end
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and player:getOnlineID() == args.id then told[i] = { player = player, stop = args.stop } end
    end
    keepStop()
end)
