if isClient() then return end

local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")
local Jobs = require("RVFGuns/Jobs")
local MagazineLook = require("RVFGuns/MagazineLook")
local Places = require("RVFGuns/Places")
require("TimedActions/ISReloadWeaponAction")
require("TimedActions/ISRackFirearm")
require("TimedActions/ISInsertMagazine")
require("TimedActions/ISEjectMagazine")
require("TimedActions/ISUnloadBulletsFromFirearm")
require("TimedActions/ISTransferAction")
require("TimedActions/ISUpgradeWeapon")
require("TimedActions/ISRemoveWeaponUpgrade")

local OIL_LASTS_FROM_SKILL, OIL_LASTS = 4, 1.5

local Server = {}

-- The game's own weapon sync leaves out the look and goes to the owner only, so everyone gets the picture's number.
function Server.showLook(player, gun)
    local index = Gun.updateLook(gun)
    if not index then return end
    if isServer() then
        sendServerCommand("RVFGuns", "look", { player = player:getOnlineID(), item = gun:getID(), index = index })
    else
        RVFGuns.loadAhead(gun)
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
    if isNew then
        syncItemFields(player, gun)
        syncHandWeaponFields(player, gun)
    end
    return care
end

local function maybeJam(player, gun, info, care)
    if ZombRandFloat(0, 1) >= Care.jamChance(care, info, Gun.jamHarshness()) then return false end
    gun:setJammed(true)
    care.jam = Care.jamKind(care, info, ZombRandFloat(0, 1))
    tellJam(player, care)
    return true
end

local function isHeldOpen(gun, info)
    local stays = info.holdsOpen
    if stays == nil then stays = gun:isContainsClip() end
    return stays and not gun:isRoundChambered() and gun:getCurrentAmmoCount() == 0
end

-- The M1 Garand throws its clip out with the last case.
local function throwClip(player, gun)
    gun:setContainsClip(false)
    local clip, square = instanceItem(gun:getMagazineType()), player:getCurrentSquare()
    if MagazineLook.isOurs(clip) then MagazineLook.show(clip, MagazineLook.inGun(gun)) end
    MagazineLook.forget(gun)
    if square and not player:getVehicle() then
        local x, y, z = ISTransferAction.GetDropItemOffset(player, square, clip)
        square:AddWorldInventoryItem(clip, x, y, z)
    else
        sendAddItemToContainer(player:getInventory(), player:getInventory():AddItem(clip))
    end
end

local function roundWasFired(player, gun)
    local info = Gun.info(gun)
    if not info then return end
    local care = startCare(player, gun)
    Care.fire(care, info, { oilLasts = player:getPerkLevel(Perks.Maintenance) >= OIL_LASTS_FROM_SKILL and OIL_LASTS or 1 })
    care.open = isHeldOpen(gun, info)
    if info.clipJumpsOut and care.open and gun:isContainsClip() then throwClip(player, gun) end

    local nextRoundIsIn = gun:isRoundChambered()
        or not gun:haveChamber() and info.action ~= "break" and gun:getCurrentAmmoCount() > 0
    local jammed = nextRoundIsIn and maybeJam(player, gun, info, care)
    if Gun.updateCondition(gun) then syncItemFields(player, gun) end
    Gun.updateHitChance(gun)
    if jammed or care.open then syncHandWeaponFields(player, gun) end
    Server.showLook(player, gun)
end

local function slideWasMoved(player, gun)
    local info = Gun.info(gun)
    if not info then return end
    local care = startCare(player, gun)
    if info.action then
        care.open = true
        if gun:isRoundChambered() then maybeJam(player, gun, info, care) end
    elseif gun:haveChamber() then
        care.open = isHeldOpen(gun, info)
    end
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
    local wasBound = self.gun:isJammed() and not self.gun:haveChamber()
    if Gun.info(self.gun) and not jamGivesWay(self.character, self.gun) then return end
    if not wasBound then rackBullet(self) end
    slideWasMoved(self.character, self.gun)
end

local removeBullet = ISRackFirearm.removeBullet
function ISRackFirearm:removeBullet()
    local square = self.character:getCurrentSquare()
    if not Gun.info(self.gun) or not self.gun:haveChamber() or not square or self.character:getVehicle() then return removeBullet(self) end
    local x, y, z = ISTransferAction.GetDropItemOffset(self.character, square, self.gun)
    square:AddWorldInventoryItem(instanceItem(self.gun:getAmmoType():getItemKey()), x, y, z)
end

local function after(action, method, react)
    local original = action[method]
    action[method] = function(self, ...)
        local result = original and original(self, ...)
        react(self.character, self.gun)
        return result
    end
end

local function setOpen(player, gun, open)
    startCare(player, gun).open = open
    Server.showLook(player, gun)
end

local function openToLoad(player, gun)
    local info = Gun.info(gun)
    if info and (info.kind == "revolver" or info.action == "bolt" or info.action == "break" or info.loadsOpen) then setOpen(player, gun, true) end
end

local function closeAgain(player, gun)
    local info = Gun.info(gun)
    if info and (info.kind == "revolver" or info.action or info.loadsOpen) then setOpen(player, gun, isHeldOpen(gun, info)) end
end

for _, action in ipairs({ ISReloadWeaponAction, ISUnloadBulletsFromFirearm, ISRackFirearm }) do
    after(action, isServer() and "serverStart" or "start", openToLoad)
    after(action, isServer() and "serverStop" or "stop", closeAgain)
    after(action, "complete", closeAgain)
end

after(ISReloadWeaponAction, "loadAmmo", magazineWasMoved)
-- Not loadAmmo and unloadAmmo: other mods put their own in place of those once the game has started.
after(ISInsertMagazine, "complete", magazineWasMoved)
after(ISEjectMagazine, "complete", magazineWasMoved)

for _, action in ipairs({ ISUpgradeWeapon, ISRemoveWeaponUpgrade }) do
    local complete = action.complete
    function action.complete(self)
        local done = complete(self)
        if Gun.info(self.weapon) then Server.showLook(self.character, self.weapon) end
        return done
    end
end

-- A LAW is folded up while it is carried and pulled out when it comes into the hands.
local lastTube = {}
local function foldOrPullOut(player, item)
    if not instanceof(player, "IsoPlayer") then return end
    local key, info = isServer() and player:getOnlineID() or player:getPlayerNum(), Gun.info(item)
    local before = lastTube[key]
    lastTube[key] = info and info.singleUse and item or nil
    if before and before ~= item then Server.showLook(player, before) end
    if lastTube[key] then Server.showLook(player, item) end
end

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
    if not job or not Gun.info(gun) or Gun.info(gun).singleUse or Jobs.skill(player, Gun.info(gun)) < job.skill then return end
    if job.onTable and not Jobs.isAtTable(player) then return end
    local items = Jobs.gather(job, inventory, gun)
    if not items then return end
    local care = startCare(player, gun)
    local donorParts
    for i, need in ipairs(job.needs) do
        if Gun.info(items[i]) then
            donorParts = Jobs.partsOf(items[i])
            sendAddItemToContainer(inventory, inventory:AddItem("Base.ScrapMetal"))
        end
        useUp(items[i]:getContainer() or inventory, items[i], need)
    end
    if job.id == "clean" then MagazineLook.clean(gun) end
    job.finish(care, donorParts)
    Gun.updateCondition(gun)
    Gun.updateHitChance(gun)
    syncItemFields(player, gun)
    syncHandWeaponFields(player, gun)
    Server.showLook(player, gun)
end

-- For bags the game sometimes passes its loot table here and not the bag's contents.
local function containerWasFilled(roomName, containerType, container)
    if not instanceof(container, "ItemContainer") then return end
    local items, wear = container:getItems(), nil
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local isGun = Gun.info(item)
        if isGun or MagazineLook.isOurs(item) then
            wear = wear or Places.wear[Places.of(roomName, containerType, SuburbsDistributions)]
            if isGun then Gun.startFound(item, wear) else MagazineLook.startFound(item, wear) end
        end
    end
end

-- The game's own function drops the old gun's data, and with it the wear.
local shotgunSawnoff = RecipeCodeOnCreate.shotgunSawnoff
function RecipeCodeOnCreate.shotgunSawnoff(recipe, character)
    shotgunSawnoff(recipe, character)
    local sawnOff, used = recipe:getFirstCreatedItem(), recipe:getAllConsumedItems()
    if not Gun.info(sawnOff) then return end
    for i = 0, used:size() - 1 do
        if Gun.info(used:get(i)) then Gun.passCareOn(used:get(i), sawnOff) end
    end
end

Events.OnWeaponSwingHitPoint.Add(roundWasFired)
Events.OnFillContainer.Add(containerWasFilled)
Events.OnEquipPrimary.Add(foldOrPullOut)

RVFGuns.Server = Server
print("[RVFGuns] rules ready")
return Server
