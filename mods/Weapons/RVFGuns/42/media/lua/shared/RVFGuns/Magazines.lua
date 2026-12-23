require("TimedActions/ISInsertMagazine")
require("TimedActions/ISEjectMagazine")

local Magazines = {}

local KEY = "RVFGunsMagazine"

-- The first of each list is the one the gun is found with.
Magazines.accepts = {
    ["Base.AssaultRifle"] = { "Base.556Clip", "RVFGuns.Mag_STANAG_20" },
    ["RVFGuns.AR15"] = { "RVFGuns.Mag_STANAG_20", "Base.556Clip" },
    ["RVFGuns.M16A1"] = { "RVFGuns.Mag_STANAG_20", "Base.556Clip" },
}

local ROUNDS = { ["Base.556Clip"] = 30, ["RVFGuns.Mag_STANAG_20"] = 20 }

local function setKind(gun, magazineType)
    gun:setMagazineType(magazineType)
    gun:setMaxAmmo(ROUNDS[magazineType])
end

function Magazines.accepted(gun)
    return Magazines.accepts[gun:getFullType()]
end

function Magazines.takes(gun, magazineType)
    for _, accepted in ipairs(Magazines.accepted(gun) or {}) do
        if accepted == magazineType then return true end
    end
    return false
end

-- The game saves neither the magazine's kind nor its size with the gun, so both are set again from the gun's data.
function Magazines.fit(gun)
    local accepted = Magazines.accepted(gun)
    if not accepted then return end
    local inGun = gun:isContainsClip() and gun:hasModData() and gun:getModData()[KEY] or accepted[1]
    setKind(gun, inGun)
end

function Magazines.remember(gun, magazineType)
    if not Magazines.takes(gun, magazineType) then return end
    gun:getModData()[KEY] = magazineType
    setKind(gun, magazineType)
end

local function isBetter(magazine, best)
    if not best then return true end
    local rounds, bestRounds = magazine:getCurrentAmmoCount(), best:getCurrentAmmoCount()
    return rounds > bestRounds or rounds == bestRounds and magazine:getMaxAmmo() > best:getMaxAmmo()
end

-- Points the gun at the fullest magazine the player carries, so the game's own menus and reload pick it.
function Magazines.choose(player, gun)
    local accepted = Magazines.accepted(gun)
    if not accepted then return end
    local best
    for _, magazineType in ipairs(accepted) do
        gun:setMagazineType(magazineType)
        local magazine = gun:getBestMagazine(player)
        if magazine and isBetter(magazine, best) then best = magazine end
    end
    gun:setMagazineType(best and best:getFullType() or accepted[1])
end

local loadAmmo = ISInsertMagazine.loadAmmo
function ISInsertMagazine:loadAmmo()
    Magazines.remember(self.gun, self.magazine:getFullType())
    loadAmmo(self)
end

local perform = ISInsertMagazine.perform
function ISInsertMagazine:perform()
    if isClient() then Magazines.remember(self.gun, self.magazine:getFullType()) end
    perform(self)
end

local unloadAmmo = ISEjectMagazine.unloadAmmo
function ISEjectMagazine:unloadAmmo()
    Magazines.fit(self.gun)
    unloadAmmo(self)
end

return Magazines
