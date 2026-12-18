-- The game only treats "Auto" specially, so a gun with no fire mode already fires one shot per pull; it just shows
-- no "Fire mode" line and Gunworks never applies the fire rate its author registered for it.
local GUN_MODULES_WITH_OWN_FIRE_MODES = { MarzGuns = true, GunsOfTien = true, GunsOfTienPost93 = true }

local given = 0
local all = getScriptManager():getAllItems()
for i = 0, all:size() - 1 do
    local script = all:get(i)
    if script:isRanged() and not GUN_MODULES_WITH_OWN_FIRE_MODES[script:getModuleName()] then
        local gun = instanceItem(script:getFullName())
        if gun and gun.getFireMode and gun:getAmmoType() and not gun:getFireMode() and not gun:getFireModePossibilities() then
            script:DoParam("FireMode = Single")
            given = given + 1
        end
    end
end
print("[RVFriendsGunTooltips] fire mode Single given to guns that had none: " .. given)
