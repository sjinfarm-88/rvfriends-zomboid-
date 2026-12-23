-- Guns that fall back to the game's plain reload borrow their Guns of Marz twin's (Guns.RELOAD_TWINS): the MAC-10,
-- which Marz left without one, and the Fallout pistols, whose mod gives reloads only to its long guns.
local okAnim, ReloadAnim = pcall(require, "WeaponSystems/ReloadAnim/HandlerFactory")
if not okAnim or type(ReloadAnim) ~= "table" or type(ReloadAnim.RegisterWeapon) ~= "function" then return end
pcall(require, "MarzWeapons/Registries/ReloadsAndAnims/ReloadAnims")
local Guns = require("RVFMarz/Guns")

local function profileFrom(handler)
    return {
        animId = handler.animId,
        archetype = handler.archetype,
        style = handler.style,
        customUnload = handler.customUnload,
        magItem = handler.magItem,
        shortRackAfterInsert = handler.shortRackAfterInsert,
        rules = handler.rules and #handler.rules > 0 and handler.rules or nil,
        durations = {
            load = handler.loadDuration,
            loadAim = handler.loadAimDuration,
            loadShort = handler.loadShortDuration,
            unload = handler.unloadDuration,
            unloadAim = handler.unloadAimDuration,
            rack = handler.rackDuration,
            rackAim = handler.rackAimDuration,
            vehicle = handler.vehicleDurations,
            rackOpen = handler.rackOpenDuration,
            rackOpenAim = handler.rackOpenAimDuration,
            rackClose = handler.rackCloseDuration,
            rackCloseAim = handler.rackCloseAimDuration,
            loadChamber = handler.loadChamberDuration,
            loadChamberAim = handler.loadChamberAimDuration,
            clip = handler.clipDuration,
            clipAim = handler.clipAimDuration,
        },
    }
end

local function borrowReloads()
    local borrowed = 0
    for fullType, twin in pairs(Guns.RELOAD_TWINS) do
        local twinHandler = ReloadAnim.byFullType[twin]
        if twinHandler and twinHandler.animId and not ReloadAnim.byFullType[fullType]
            and getScriptManager():getItem(fullType) then
            ReloadAnim.RegisterWeapon(fullType, profileFrom(twinHandler))
            if ReloadAnim.byFullType[fullType] then borrowed = borrowed + 1 end
        end
    end
    if borrowed > 0 then print("[RVFMarz] reload animations borrowed from Guns of Marz twins: " .. borrowed) end
end

borrowReloads()
Events.OnGameBoot.Add(borrowReloads)
