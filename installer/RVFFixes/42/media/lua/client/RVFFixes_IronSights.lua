-- Where the eye sits behind the iron sights of six Guns of Marz guns, set through Recoil & ADS's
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

-- Measuring the M4A1's irons on its mesh gives NaN and the gun vanishes in first person: rear aperture and front post
-- from M4A1.fbx (M4A1_BODY) as the game loads it.
if PVADS.RegisterWeaponProfile then
    PVADS.RegisterWeaponProfile("MarzGuns.M4A1", { rear = { 0.0, 0.0345, 0.0639 }, front = { 0.0, 0.2743, 0.0637 } })
end

print("[RVFFixes] iron sights: eye line set for the M16A1, M16A2, M16A3 and the 1873 rifle and carbine, sight points for the M4A1")
