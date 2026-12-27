local Gun = require("RVFGuns/Gun")
require("TimedActions/ISReloadWeaponAction")
require("ISUI/ISFirearmRadialMenu")
require("ISUI/ISInventoryPaneContextMenu")

local function isSingleUse(gun)
    local info = Gun.info(gun)
    return info ~= nil and info.singleUse == true
end

local canRack = ISReloadWeaponAction.canRack
function ISReloadWeaponAction.canRack(gun)
    return not isSingleUse(gun) and canRack(gun)
end

local doReloadMenuForWeapon = ISInventoryPaneContextMenu.doReloadMenuForWeapon
function ISInventoryPaneContextMenu.doReloadMenuForWeapon(player, gun, context)
    if not isSingleUse(gun) then doReloadMenuForWeapon(player, gun, context) end
end

local fillMenu = ISFirearmRadialMenu.fillMenu
function ISFirearmRadialMenu:fillMenu()
    if isSingleUse(self:getWeapon()) then
        getPlayerRadialMenu(self.playerNum):clear()
    else
        fillMenu(self)
    end
end
