require "TimedActions/ISBaseTimedAction"
require "TimedActions/ISReloadWeaponAction"
require "TimedActions/ISLoadBulletsInMagazine"
require "RVFHandheld/Bonuses"

local H = RVFHandheld
local SELF_TREATMENT = 1.25

local BONUS_FOR = { ISReadABook = "read", ISBarricadeAction = "barricade", ISUnbarricadeAction = "barricade", ISBuildAction = "build",
    ISMultiStageBuild = "build" }
for _, name in ipairs({ "ISApplyBandage", "ISStitch", "ISSplint", "ISRemoveGlass", "ISRemoveBullet", "ISDisinfect", "ISCleanBurn",
    "ISComfreyCataplasm", "ISGarlicCataplasm", "ISPlantainCataplasm" }) do
    BONUS_FOR[name] = "treat"
end
for _, name in ipairs({ "ISInstallVehiclePart", "ISUninstallVehiclePart", "ISRepairEngine", "ISTakeEngineParts", "ISFixVehiclePartAction",
    "ISInflateTire", "ISDeflateTire", "ISRemoveBurntVehicle", "ISRepairLightbar" }) do
    BONUS_FOR[name] = "vehicleWork"
end
H.actionBonus = BONUS_FOR

function H.timeFactor(action)
    local key = BONUS_FOR[action.Type]
    if not key or not action.character then return 1 end
    local speed, slower = 1 + H.bonus(action.character, key), 1
    if key == "treat" and H.bonus(action.character, "combatMedic") > 0 then
        if action.otherPlayer and action.otherPlayer ~= action.character then
            speed = speed + 1
        else
            slower = SELF_TREATMENT
        end
    end
    return slower / speed
end

-- The game asks adjustMaxTime for the length of every timed action, on the player's side and on the server
local adjustMaxTime = ISBaseTimedAction.adjustMaxTime
function ISBaseTimedAction:adjustMaxTime(maxTime)
    local time = adjustMaxTime(self, maxTime)
    if time <= 1 then return time end
    return math.max(1, time * H.timeFactor(self))
end

local setReloadSpeed = ISReloadWeaponAction.setReloadSpeed
local fillingMagazine = false
function ISReloadWeaponAction.setReloadSpeed(character, rack)
    setReloadSpeed(character, rack)
    local faster = (rack and 0 or H.bonus(character, "reload")) + (fillingMagazine and H.bonus(character, "magazine") or 0)
    if faster > 0 then
        character:setVariable("ReloadSpeed", character:getVariableFloat("ReloadSpeed", 1) * (1 + faster))
    end
end

local initVars = ISLoadBulletsInMagazine.initVars
function ISLoadBulletsInMagazine:initVars()
    fillingMagazine = true
    initVars(self)
    fillingMagazine = false
end

local createAction = ISLoadBulletsInMagazine.create
function ISLoadBulletsInMagazine:create()
    if H.bonus(self.character, "magazine") > 0 then self.stopOnRun = false end
    createAction(self)
end
