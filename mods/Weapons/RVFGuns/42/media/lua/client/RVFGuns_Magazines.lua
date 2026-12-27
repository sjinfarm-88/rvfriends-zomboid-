local Magazines = require("RVFGuns/Magazines")
require("TimedActions/ISReloadWeaponAction")
require("ISUI/ISFirearmRadialMenu")
require("ISUI/ISInventoryPaneContextMenu")
require("ISUI/ISToolTipInv")

local reloadBest = ISReloadWeaponAction.ReloadBestMagazine
function ISReloadWeaponAction.ReloadBestMagazine(player, gun)
    Magazines.choose(player, gun)
    reloadBest(player, gun)
end

local beginReload = ISReloadWeaponAction.BeginAutomaticReload
function ISReloadWeaponAction.BeginAutomaticReload(player, gun)
    Magazines.fit(gun)
    Magazines.choose(player, gun)
    beginReload(player, gun)
    Magazines.fit(gun)
end

local fillMenu = ISFirearmRadialMenu.fillMenu
function ISFirearmRadialMenu:fillMenu(...)
    local gun = self:getWeapon()
    if gun then
        Magazines.fit(gun)
        Magazines.choose(self.character, gun)
    end
    return fillMenu(self, ...)
end

local menuForWeapon = ISInventoryPaneContextMenu.doReloadMenuForWeapon
function ISInventoryPaneContextMenu.doReloadMenuForWeapon(player, gun, context)
    if not gun:isContainsClip() then Magazines.choose(player, gun) end
    menuForWeapon(player, gun, context)
end

local menuForMagazine = ISInventoryPaneContextMenu.doReloadMenuForMagazine
function ISInventoryPaneContextMenu.doReloadMenuForMagazine(player, magazine, context)
    local weapons = player:getInventory():getItemsFromCategory("Weapon")
    for i = 0, weapons:size() - 1 do
        local gun = weapons:get(i)
        if not gun:isContainsClip() and Magazines.takes(gun, magazine:getFullType()) then
            gun:setMagazineType(magazine:getFullType())
        end
    end
    menuForMagazine(player, magazine, context)
end

local render = ISToolTipInv.render
function ISToolTipInv:render()
    if self.item and instanceof(self.item, "HandWeapon") and self.item:isContainsClip() then Magazines.fit(self.item) end
    render(self)
end

local function fitInHand(_, item)
    if item and instanceof(item, "HandWeapon") then Magazines.fit(item) end
end

Events.OnEquipPrimary.Add(fitInHand)
Events.OnCreatePlayer.Add(function(_, player) fitInHand(player, player:getPrimaryHandItem()) end)
