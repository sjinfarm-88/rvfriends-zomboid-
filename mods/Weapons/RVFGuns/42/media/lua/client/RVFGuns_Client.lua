require("RVFGuns/Gun")

local function showLook(args)
    local player = getPlayerByOnlineID(args.player)
    local gun = player and player:getPrimaryHandItem()
    if not gun or gun:getID() ~= args.item then return end
    gun:setModelIndex(args.index)
    player:resetEquippedHandsModels()
end

local function onServerCommand(module, command, args)
    if module == "RVFGuns" and command == "look" then showLook(args) end
end

Events.OnServerCommand.Add(onServerCommand)
