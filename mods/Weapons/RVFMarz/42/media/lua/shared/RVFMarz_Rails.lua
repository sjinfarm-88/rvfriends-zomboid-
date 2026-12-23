-- Lets Guns of Marz rails and optics mount on the long guns other mods made. Each gun's model gets a rail point on
-- its receiver, measured on the model, and the parts list the gun the way they list Marz's own guns.
local okUtils, GunworksUtils = pcall(require, "GunworksUtils/itemAdjustments")
local okUniversal, Universal = pcall(require, "WeaponSystems/Utils/UniversalAttachment")
if not okUtils or type(GunworksUtils) ~= "table" or not GunworksUtils.AddWeaponsToMountOn then return end
local Guns = require("RVFMarz/Guns")

local RAIL = "MarzGuns.Picatinny_Rail_Up"
local GENERIC_RAIL = "MarzGuns.Picatinny_Rail"
local OPTIC_ABOVE_RAIL = 0.002

local function setPoint(modelScript, id, y, z)
    local point = modelScript:getAttachmentById(id) or modelScript:addAttachment(ModelAttachment.new(id))
    point:getOffset():set(0, y, z)
    point:getRotate():set(0, 0, 0)
end

local fitted
local function fitRails()
    local scripts = getScriptManager()
    if fitted or not scripts:getItem(RAIL) then return end
    fitted = {}
    local optics = {}
    for _, optic in ipairs(Guns.RAIL_OPTICS) do
        if scripts:getItem(optic) then optics[#optics + 1] = optic end
    end
    for fullType, rail in pairs(Guns.RAILS) do
        if scripts:getItem(fullType) then
            for _, modelName in ipairs(rail.models) do
                local modelScript = scripts:getModelScript(modelName)
                if modelScript then
                    setPoint(modelScript, "rail_up", rail.y, rail.z)
                    setPoint(modelScript, "scope", rail.y, rail.z + OPTIC_ABOVE_RAIL)
                end
            end
            GunworksUtils.AddToModelWeaponPart(fullType, { RAIL, RAIL, "rail_up", "rail_up" })
            for _, optic in ipairs(optics) do
                GunworksUtils.AddToModelWeaponPart(fullType, { optic, optic, "scope", "scope" })
            end
            if okUniversal and type(Universal) == "table" and Universal.RegisterWeapon then
                Universal.RegisterWeapon(fullType, { [GENERIC_RAIL] = Guns.railSides(fullType) })
            end
            fitted[#fitted + 1] = fullType
        end
    end
    if #fitted == 0 then return end
    GunworksUtils.AddWeaponsToMountOn(RAIL, fitted)
    for _, optic in ipairs(optics) do GunworksUtils.AddWeaponsToMountOn(optic, fitted) end
    print("[RVFMarz] guns that now take Guns of Marz rails and optics: " .. #fitted)
end

Events.OnInitGlobalModData.Add(fitRails)
Events.OnGameStart.Add(fitRails)
