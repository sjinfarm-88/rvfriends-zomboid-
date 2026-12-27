local Gun = require("RVFGuns/Gun")
require("TimedActions/ISReloadWeaponAction")
require("TimedActions/ISRackFirearm")
require("TimedActions/ISUnloadBulletsFromFirearm")

local function showLook(args)
    local player = getPlayerByOnlineID(args.player)
    if not player then return end
    local gun = player:getPrimaryHandItem()
    if not gun or gun:getID() ~= args.item then gun = player:getInventory():getItemById(args.item) end
    if not gun then return end
    gun:setModelIndex(args.index)
    if player:isLocalPlayer() then RVFGuns.loadAhead(gun) end
    player:resetEquippedHandsModels()
end

function RVFGuns.showJam(player, kind)
    HaloTextHelper.addBadText(player, getText("IGUI_RVFGuns_Jam_" .. kind))
end

-- The game's reload animations swap in its own models by name; our guns have their pictures for that.
for _, action in ipairs({ ISReloadWeaponAction, ISRackFirearm, ISUnloadBulletsFromFirearm }) do
    local animEvent = action.animEvent
    function action:animEvent(event, parameter)
        if event == "changeWeaponSprite" and Gun.info(self.gun) then return end
        animEvent(self, event, parameter)
    end
end

local function onServerCommand(module, command, args)
    if module == "RVFGuns" and command == "look" then showLook(args) end
    if module == "RVFGuns" and command == "magazine" then
        local player = getPlayerByOnlineID(args.player)
        local magazine = player and player:getInventory():getItemById(args.item)
        if magazine then magazine:setModelIndex(args.index) end
    end
    if module == "RVFGuns" and command == "jam" then RVFGuns.showJam(getPlayerByOnlineID(args.player), args.kind) end
end

Events.OnServerCommand.Add(onServerCommand)
