require("RVFGuns/Gun")

local function showLook(args)
    local player = getPlayerByOnlineID(args.player)
    local gun = player and player:getPrimaryHandItem()
    if not gun or gun:getID() ~= args.item then return end
    gun:setModelIndex(args.index)
    player:resetEquippedHandsModels()
end

function RVFGuns.showJam(player, kind)
    HaloTextHelper.addBadText(player, getText("IGUI_RVFGuns_Jam_" .. kind))
end

local function onServerCommand(module, command, args)
    if module == "RVFGuns" and command == "look" then showLook(args) end
    if module == "RVFGuns" and command == "jam" then RVFGuns.showJam(getPlayer(), args.kind) end
end

Events.OnServerCommand.Add(onServerCommand)
