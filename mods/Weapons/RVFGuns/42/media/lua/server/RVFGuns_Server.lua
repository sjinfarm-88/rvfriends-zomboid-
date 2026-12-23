if isClient() then return end

local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")
local Jobs = require("RVFGuns/Jobs")
require("TimedActions/ISReloadWeaponAction")
require("TimedActions/ISRackFirearm")
require("TimedActions/ISInsertMagazine")
require("TimedActions/ISEjectMagazine")
require("TimedActions/ISTransferAction")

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

local function tellJam(player, care)
    if isServer() then
        sendServerCommand(player, "RVFGuns", "jam", { kind = care.jam })
    else
        RVFGuns.showJam(player, care.jam)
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
    if jammed then
        gun:setJammed(true)
        care.jam = Care.jamKind(care, ZombRandFloat(0, 1))
        tellJam(player, care)
    end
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

-- Returns whether this pull of the slide may go through.
local function jamGivesWay(player, gun)
    local care = Gun.careOf(gun)
    if not gun:isJammed() or not care then return true end
    if care.jam == "double" and gun:isContainsClip() then
        tellJam(player, care)
        return false
    end
    if care.jam == "eject" then
        care.jam = "feed"
        syncHandWeaponFields(player, gun)
        tellJam(player, care)
        return false
    end
    care.jam = nil
    gun:setJammed(false)
    return true
end

local rackBullet = ISRackFirearm.rackBullet
function ISRackFirearm:rackBullet()
    if Gun.info(self.gun) and not jamGivesWay(self.character, self.gun) then return end
    rackBullet(self)
    slideWasMoved(self.character, self.gun)
end

local removeBullet = ISRackFirearm.removeBullet
function ISRackFirearm:removeBullet()
    local square = self.character:getCurrentSquare()
    if not Gun.info(self.gun) or not square or self.character:getVehicle() then return removeBullet(self) end
    local x, y, z = ISTransferAction.GetDropItemOffset(self.character, square, self.gun)
    square:AddWorldInventoryItem(instanceItem(self.gun:getAmmoType():getItemKey()), x, y, z)
end

local function after(action, method, react)
    local original = action[method]
    action[method] = function(self, ...)
        local result = original(self, ...)
        react(self.character, self.gun)
        return result
    end
end

after(ISInsertMagazine, "loadAmmo", magazineWasMoved)
after(ISEjectMagazine, "unloadAmmo", magazineWasMoved)

local function useUp(inventory, item, need)
    if need.keep then return end
    if need.uses then
        for _ = 1, need.uses do item:UseAndSync() end
        return
    end
    inventory:Remove(item)
    sendRemoveItemFromContainer(inventory, item)
end

function Server.finishJob(player, gun, jobId)
    local job, inventory = Jobs.byId[jobId], player:getInventory()
    if not job or not Gun.info(gun) or player:getPerkLevel(Perks.Maintenance) < job.skill then return end
    local items = Jobs.gather(job, inventory)
    if not items then return end
    local care = startCare(player, gun)
    for i, need in ipairs(job.needs) do useUp(items[i]:getContainer() or inventory, items[i], need) end
    job.finish(care)
    Gun.updateCondition(gun)
    Gun.updateHitChance(gun)
    syncItemFields(player, gun)
    syncHandWeaponFields(player, gun)
    Server.showLook(player, gun)
end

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
