-- Where the eye sits behind the iron sights of five Guns of Marz guns, set through Recoil & ADS's
-- own mod API. How the numbers were found: docs/MAINTAINING.md, "Iron sights".
if not (PVADS and PVADS.RegisterWeaponOpticOverride) then return end

local IRON_SIGHTS = ""

local function setIronSights(weapon, eyeRaise, eyeDistance)
    local eyeLine = { adjZ = eyeRaise, adjPitch = 0, relief = eyeDistance, minRelief = eyeDistance }
    PVADS.RegisterWeaponOpticOverride(weapon, IRON_SIGHTS, eyeLine)
end

setIronSights("MarzGuns.M16A1", -0.0066)
setIronSights("MarzGuns.M16A2", -0.0047)
setIronSights("MarzGuns.M16A3", -0.0047)
setIronSights("MarzGuns.W1873", 0.0045, 0.23)
setIronSights("MarzGuns.W1873_CARBINE", 0.0040, 0.23)

print("[RVFriendsFixes] iron sights: eye line set for the M16A1, M16A2, M16A3 and the 1873 rifle and carbine")
