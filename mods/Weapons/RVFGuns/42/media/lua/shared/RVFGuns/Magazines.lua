require("TimedActions/ISInsertMagazine")
require("TimedActions/ISEjectMagazine")

local Magazines = {}

local KEY = "RVFGunsMagazine"

Magazines.accepts = {
    ["Base.AssaultRifle"] = { "Base.556Clip", "RVFGuns.Mag_STANAG_20" },
    ["RVFGuns.AR15"] = { "RVFGuns.Mag_STANAG_20", "Base.556Clip" },
    ["RVFGuns.M16A1"] = { "RVFGuns.Mag_STANAG_20", "Base.556Clip" },
    ["RVFGuns.M16A3"] = { "Base.556Clip", "RVFGuns.Mag_STANAG_20" },
    ["RVFGuns.CAR15"] = { "Base.556Clip", "RVFGuns.Mag_STANAG_20" },
    ["RVFGuns.M4"] = { "Base.556Clip", "RVFGuns.Mag_STANAG_20" },
    ["RVFGuns.XM177"] = { "RVFGuns.Mag_STANAG_20", "Base.556Clip" },
    ["Base.JS14_Rifle"] = { "Base.JS14_Clip", "RVFGuns.Mag_MINI14_30" },
    ["RVFGuns.AC556"] = { "RVFGuns.Mag_MINI14_30", "Base.JS14_Clip" },
    ["RVFGuns.UZI"] = { "RVFGuns.Mag_UZI_32", "RVFGuns.Mag_UZI_20" },
    ["RVFGuns.MINIUZI"] = { "RVFGuns.Mag_UZI_32", "RVFGuns.Mag_UZI_20" },
    ["RVFGuns.MICROUZI"] = { "RVFGuns.Mag_UZI_20", "RVFGuns.Mag_UZI_32" },
    ["RVFGuns.MAK90"] = { "RVFGuns.Mag_AK762_30", "RVFGuns.Mag_AK762_40" },
    ["RVFGuns.AKM"] = { "RVFGuns.Mag_AK762_30", "RVFGuns.Mag_AK762_40" },
    ["RVFGuns.RPK"] = { "RVFGuns.Mag_AK762_40", "RVFGuns.Mag_AK762_30" },
    ["RVFGuns.AK74"] = { "RVFGuns.Mag_AK545_30", "RVFGuns.Mag_AK545_45" },
    ["RVFGuns.AKS74U"] = { "RVFGuns.Mag_AK545_30", "RVFGuns.Mag_AK545_45" },
    ["RVFGuns.RPK74"] = { "RVFGuns.Mag_AK545_45", "RVFGuns.Mag_AK545_30" },
}

local ROUNDS = {
    ["Base.556Clip"] = 30, ["RVFGuns.Mag_STANAG_20"] = 20,
    ["Base.JS14_Clip"] = 20, ["RVFGuns.Mag_MINI14_30"] = 30,
    ["RVFGuns.Mag_UZI_32"] = 32, ["RVFGuns.Mag_UZI_20"] = 20,
    ["RVFGuns.Mag_AK762_30"] = 30, ["RVFGuns.Mag_AK762_40"] = 40,
    ["RVFGuns.Mag_AK545_30"] = 30, ["RVFGuns.Mag_AK545_45"] = 45,
}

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

local function before(action, method, prepare)
    local original = action[method]
    action[method] = function(self, ...)
        prepare(self)
        return original(self, ...)
    end
end

local function rememberMagazine(self)
    if self.gun and self.magazine then Magazines.remember(self.gun, self.magazine:getFullType()) end
end

local function fitGun(self)
    if self.gun then Magazines.fit(self.gun) end
end

for _, method in ipairs({ "start", "serverStart" }) do
    before(ISInsertMagazine, method, rememberMagazine)
    before(ISEjectMagazine, method, fitGun)
end

return Magazines
