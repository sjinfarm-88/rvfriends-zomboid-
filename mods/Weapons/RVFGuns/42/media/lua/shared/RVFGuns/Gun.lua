local Care = require("RVFGuns/Care")
local Catalog = require("RVFGuns/Catalog")

local Gun = {}

local KEY = "RVFGuns"
local JAM_HARSHNESS = { 0, 1, 3 }

function Gun.info(item)
    return item and Catalog.of(item:getFullType())
end

local function careOf(item)
    return item:hasModData() and item:getModData()[KEY] or nil
end
Gun.careOf = careOf

local function giveOldGunItsMagazine(item)
    if not Gun.info(item).usedToHaveNoMagazine or item:isContainsClip() or item:getCurrentAmmoCount() == 0 then return end
    item:setContainsClip(true)
    item:setCurrentAmmoCount(math.min(item:getCurrentAmmoCount(), item:getMaxAmmo()))
end

function Gun.startCare(item)
    local care = careOf(item)
    if care then return care, false end
    care = Care.fromOldGun(item:getCondition(), item:getConditionMax())
    item:getModData()[KEY] = care
    giveOldGunItsMagazine(item)
    return care, true
end

function Gun.passCareOn(from, to)
    local care = {}
    for key, value in pairs(Gun.startCare(from)) do care[key] = value end
    care.open, care.jam, care.hitChanceLost = false, nil, nil
    to:getModData()[KEY] = care
    Gun.updateCondition(to)
    Gun.updateHitChance(to)
    Gun.updateLook(to)
end

function Gun.loadSingleUse(item)
    if Gun.info(item).singleUse then item:setCurrentAmmoCount(item:getMaxAmmo()) end
end

function Gun.startFound(item, wear)
    if careOf(item) then return end
    local care = Care.found(wear, ZombRandFloat)
    item:getModData()[KEY] = care
    Gun.loadSingleUse(item)
    Gun.updateCondition(item)
    Gun.updateHitChance(item)
    Gun.updateLook(item)
end

local function isInHand(item)
    local holder = item:getUser()
    return holder ~= nil and holder:getPrimaryHandItem() == item
end

-- A revolver shows its rounds in the cylinder, fired cases included, the Topper its cocked hammer and the LAW whether it is pulled out, where other guns show their magazine.
local function looksLoaded(item)
    local info = Gun.info(item)
    if info.singleUse then return isInHand(item) end
    if info.kind == "revolver" then
        return item:getCurrentAmmoCount() > 0 or item:getSpentRoundCount() > 0
    end
    if info.showsHammer then return item:getCurrentAmmoCount() > 0 end
    return item:isContainsClip()
end

-- An open bolt gun is ready with its bolt back and closes on the last round.
local function looksOpen(item, care)
    local info = Gun.info(item)
    if info.openBolt then return item:isRoundChambered() end
    if info.singleUse then return item:getCurrentAmmoCount() == 0 end
    return care ~= nil and care.open == true
end

-- Guns with folding sights have a second dozen pictures with the sights down, for use under a scope.
local function firstPicture(item)
    return Gun.info(item).foldsSights and item:getWeaponPart("Scope") and Care.PICTURES or 0
end

function Gun.wantedIndex(item)
    local care = careOf(item)
    return firstPicture(item)
        + Care.modelIndex(care and Care.look(care) or Care.LOOK_A, looksOpen(item, care), looksLoaded(item))
end

function Gun.updateLook(item)
    local wanted = Gun.wantedIndex(item)
    if item:getModelIndex() == wanted then return nil end
    item:setModelIndex(wanted)
    return wanted
end

-- Moves the gun's own hit chance by what the barrel lost since last time, so attachments keep their share.
function Gun.updateHitChance(item)
    local care = careOf(item)
    local lostBefore = care.hitChanceLost or 0
    local unworn = item:getHitChance() + lostBefore
    local lost = math.floor(unworn * (1 - Care.hitChanceFactor(care)) + 0.5)
    if lost ~= lostBefore then
        item:setHitChance(unworn - lost)
        care.hitChanceLost = lost
    end
end

function Gun.updateCondition(item)
    local wanted = Care.condition(careOf(item))
    if item:getCondition() == wanted then return false end
    item:setCondition(wanted)
    return true
end

function Gun.jamHarshness()
    local options = SandboxVars.RVFGuns
    return JAM_HARSHNESS[options and options.Jams or 2]
end

RVFGuns = RVFGuns or {}
function RVFGuns.onCreate(item)
    if not Gun.info(item) then return end
    Gun.loadSingleUse(item)
    Gun.updateLook(item)
end

return Gun
