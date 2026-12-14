-- Goldman's Fallout Firearms load only the game's own rounds, which Guns of Marz swaps for its own as they spawn.
-- Joining Marz's calibre families lets them load what the world gives.
local okAmmo, Ammo = pcall(require, "WeaponSystems/Utils/Ammo")
if not okAmmo or type(Ammo) ~= "table" or not Ammo.AmmoFamilies or not Ammo.AmmoFamilies["5.56x45mm"] then return end
if not ScriptManager.instance:getItem("Base.GFF_AK112") then return end

local FAMILY_ITEMS = {
    ["5.56x45mm"] = { "Base.AK112Mag24", "Base.R91Mag24", "Base.DKS501Mag6", "Base.XL70E3Mag30",
        "Base.ServiceRifleMag20", "Base.LMGMag90", "Base.CARMag24", "Base.GFF_556Pistol" },
    ["7.62x51mm"] = { "Base.SniperRifleMag5", "Base.FNFALMag20", "Base.W700Mag5", "Base.AutomaticRifleMag20" },
    ["9x19mm"] = { "Base.GreasegunMag30", "Base.UZIMag25", "Base.StenMag32", "Base.9mmPistolMag13",
        "Base.GFF_MauserPistol" },
    [".45 ACP"] = { "Base.ThompsonMag30" },
    [".44 Magnum"] = { "Base.127PistolMag7", "Base.GFF_SAA" },
    [".38 .357"] = { "Base.GFF_PoliceRevolver" },
    ["12Gauge"] = { "Base.CombatShotgunMag12", "Base.RiotShotgunMag12", "Base.GFF_LeverActionShotgun",
        "Base.GFF_CaravanShotgun", "Base.GFF_SingleShotgun" },
    [".45-70 Government"] = { "Base.GFF_BrushRifle", "Base.GFF_HuntingRevolver" },
}

local registered = 0
for family, items in pairs(FAMILY_ITEMS) do
    if Ammo.AmmoFamilies[family] then
        for _, fullType in ipairs(items) do
            if ScriptManager.instance:getItem(fullType) then
                Ammo.RegisterItemWithFamily(family, fullType)
                registered = registered + 1
            end
        end
    end
end

local brushRifle = ScriptManager.instance:getItem("Base.GFF_BrushRifle")
local falloutRound4570 = brushRifle and brushRifle:getAmmoType()
if falloutRound4570 and Ammo.AmmoFamilies[".45-70 Government"] then
    Ammo.RegisterAmmoFamily(".45-70 Government", {
        { type = "Base.Bullets4570", enum = falloutRound4570, profile = "4570GovernmentAmmo" },
    })
end

print("[RVFriendsGunBalance] Fallout guns and magazines joined Guns of Marz calibres: " .. registered)
