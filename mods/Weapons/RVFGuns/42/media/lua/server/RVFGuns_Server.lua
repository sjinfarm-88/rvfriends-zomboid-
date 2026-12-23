if isClient() then return end

local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")
require("TimedActions/ISReloadWeaponAction")
require("TimedActions/ISRackFirearm")
require("TimedActions/ISInsertMagazine")
require("TimedActions/ISEjectMagazine")

local Server = {}

-- The game's own weapon sync leaves out the look and goes to the owner only, so everyone gets the picture's number.
function Server.showLook(player, gun)
    local index = Gun.updateLook(gun)
    if not index then return end
    if isServer() then
        sendServerCommand("RVFGuns", "look", { player = player:getOnlineID(), item = gun:getID(), index = index })
    else
        player:resetEquippedHandsModels()
    end
end

local function startCare(player, gun)
    local care, isNew = Gun.startCare(gun)
    Care.takeOverCondition(care, gun:getCondition())
    if isNew then syncItemFields(player, gun) end
    return care
end

local function roundWasFired(player, gun)
    local info = Gun.info(gun)
    if not info then return end
    local care = startCare(player, gun)
    Care.fire(care, info, {})
    care.open = gun:isContainsClip() and not gun:isRoundChambered() and gun:getCurrentAmmoCount() == 0

    local jammed = gun:isRoundChambered() and ZombRandFloat(0, 1) < Care.jamChance(care, info, Gun.jamHarshness())
    if jammed then gun:setJammed(true) end
    if Gun.updateCondition(gun) then syncItemFields(player, gun) end
    Gun.updateHitChance(gun)
    if jammed or care.open then syncHandWeaponFields(player, gun) end
    Server.showLook(player, gun)
end

local function slideWasMoved(player, gun)
    if not Gun.info(gun) then return end
    local care = startCare(player, gun)
    care.open = gun:isContainsClip() and not gun:isRoundChambered() and gun:getCurrentAmmoCount() == 0
    syncHandWeaponFields(player, gun)
    Server.showLook(player, gun)
end

local function magazineWasMoved(player, gun)
    if not Gun.info(gun) then return end
    startCare(player, gun)
    Server.showLook(player, gun)
end

local function after(action, method, react)
    local original = action[method]
    action[method] = function(self, ...)
        local result = original(self, ...)
        react(self.character, self.gun)
        return result
    end
end

after(ISRackFirearm, "rackBullet", slideWasMoved)
after(ISInsertMagazine, "loadAmmo", magazineWasMoved)
after(ISEjectMagazine, "unloadAmmo", magazineWasMoved)

local function gunWasTakenInHand(character, item)
    if not instanceof(character, "IsoPlayer") or not Gun.info(item) then return end
    startCare(character, item)
    Server.showLook(character, item)
end

local function containerWasFilled(_, _, container)
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if Gun.info(item) then Gun.updateLook(item) end
    end
end

Events.OnWeaponSwingHitPoint.Add(roundWasFired)
Events.OnEquipPrimary.Add(gunWasTakenInHand)
Events.OnFillContainer.Add(containerWasFilled)

RVFGuns.Server = Server
print("[RVFGuns] rules ready")
return Server
