require "Vehicles/ISUI/ISVehicleMenu"

RVFWiperMenu = RVFWiperMenu or {}
local M = RVFWiperMenu

local WIPER_MOD = "VPWindshield"
local MODE_NAMES = { [0] = "Off", [1] = "Auto", [2] = "Slow", [3] = "Fast" }
local WIPER_ICON = "media/ui/vehicles/vehicle_windowCLOSED.png"
local WASH_ICON = "Item_WaterDrop"

function M.currentMode(vehicle)
    local mode = vehicle:getModData().VPW_mode
    if mode == 0 or mode == 2 or mode == 3 then
        return mode
    end
    return 1
end

function M.hasWipers(vehicle)
    local wipers = VPWindshield
    if not wipers or not wipers.bodyOf or not wipers.WIPERS then
        return false
    end
    local body = wipers.bodyOf(vehicle:getScript())
    if not body or not body.glass then
        return false
    end
    return vehicle:getPartById(wipers.WIPERS[1]) ~= nil or vehicle:getPartById(wipers.WIPERS[2]) ~= nil
end

function M.windshieldGone(vehicle)
    local windshield = vehicle:getPartById("Windshield")
    if not windshield then
        return false
    end
    if windshield:isInventoryItemUninstalled() then
        return true
    end
    local window = windshield:getWindow()
    return window ~= nil and window:isDestroyed()
end

local function sendToWipers(player, vehicle, command, args)
    args.id = vehicle:getId()
    if isClient() then
        sendClientCommand(player, WIPER_MOD, command, args)
    else
        triggerEvent("OnServerCommand", WIPER_MOD, command, args)
    end
end

local function say(player, text)
    pcall(HaloTextHelper.addText, player, text)
end

function M.nextMode(player, vehicle)
    if player:getVehicle() ~= vehicle then
        return
    end
    local mode = (M.currentMode(vehicle) + 1) % 4
    sendToWipers(player, vehicle, "mode", { mode = mode })
    say(player, "Wipers: " .. MODE_NAMES[mode])
end

function M.wash(player, vehicle)
    if player:getVehicle() ~= vehicle then
        return
    end
    sendToWipers(player, vehicle, "wash", {})
    say(player, "Washing windshield")
end

function M.addSlices(menu, player, vehicle)
    if not M.hasWipers(vehicle) then
        return
    end
    local wiperIcon, washIcon = getTexture(WIPER_ICON), getTexture(WASH_ICON)
    if M.windshieldGone(vehicle) then
        menu:addSlice("Wipers: windshield missing or broken", wiperIcon, nil, player, vehicle)
        return
    end
    menu:addSlice("Wipers: " .. MODE_NAMES[M.currentMode(vehicle)], wiperIcon, M.nextMode, player, vehicle)
    menu:addSlice("Wash windshield", washIcon, M.wash, player, vehicle)
end

function M.install()
    if ISVehicleMenu.showRadialMenu == M.radialMenu then
        return
    end
    local previous = ISVehicleMenu.showRadialMenu
    M.radialMenu = function(player, ...)
        local menu = getPlayerRadialMenu(player:getPlayerNum())
        local slicesBefore = menu.slices
        local wasOpen = menu:isReallyVisible()
        local result = previous(player, ...)
        local vehicle = player:getVehicle()
        if not wasOpen and vehicle and menu.slices ~= slicesBefore then
            local ok, err = pcall(M.addSlices, menu, player, vehicle)
            if not ok then
                print("[RVFWiperMenu] could not add the wiper slices: " .. tostring(err))
            end
        end
        return result
    end
    ISVehicleMenu.showRadialMenu = M.radialMenu
end

M.install()

local info = getModInfoByID("RVFWiperMenu")
print("[RVFWiperMenu] " .. tostring(info and info:getModVersion()) .. " ready")
