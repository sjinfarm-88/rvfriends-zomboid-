require "RVFRadial/Core"
require "RVFRadial/Gather"
require "RVFRadial/Menu"

local R = RVFRadial
local Input = {}
R.Input = Input

local RIGHT_CLICK_MS = 600
local RIGHT_CLICK_MOVE = 14

local function viewOn()
    local bridge = ViewpointUI and ViewpointUI.Bridge
    if bridge and bridge.viewOn then
        local ok, on = pcall(bridge.viewOn)
        if ok then return on == true end
    end
    return VFA_VpView == true
end
Input.viewOn = viewOn

local function cursorFree()
    return VFA_VpMouse == true
end

local function ready(player)
    if not player or player:isDead() or player:isAsleep() then return false end
    local speed = UIManager.getSpeedControls()
    return not (speed and speed:getCurrentGameSpeed() == 0)
end

local function squareOf(object)
    if not object then return nil end
    if instanceof(object, "IsoMovingObject") then return object:getCurrentSquare() end
    return object.getSquare and object:getSquare() or nil
end

function Input.crosshairTarget(player)
    local T = ViewpointUI and ViewpointUI.Interaction and ViewpointUI.Interaction.Target
    local t = T and (T.get() or T.update())
    if t and (t.object or t.square) then
        return { viewpoint = true, object = t.object, square = t.square or squareOf(t.object), ground = t.kind == 0 }
    end
    return { viewpoint = true, square = player:getCurrentSquare(), ground = true }
end

local PICKS = { "PickWindow", "PickWindowFrame", "PickThumpable", "PickHoppable", "PickTree", "PickCorpse" }

local function pickAt(picker, x, y)
    local ok, found = pcall(picker.PickDoor, picker, x, y, true)
    if ok and found then return found end
    for _, name in ipairs(PICKS) do
        ok, found = pcall(picker[name], picker, x, y)
        if ok and found then return found end
    end
    ok, found = pcall(picker.PickVehicle, picker, x, y)
    if ok and found then return found end
    return nil
end

function Input.mouseTarget(player, object, x, y)
    local inView = viewOn()
    x, y = x or getMouseX(), y or getMouseY()
    local picker = IsoObjectPicker.Instance
    if not object and picker then
        object = pickAt(picker, x, y)
    end
    local square = squareOf(object)
    if not square then
        local wx, wy, wz
        local mouse = inView and Viewpoint and Viewpoint.Mouse
        if mouse then wx, wy, wz = mouse.worldX(), mouse.worldY(), mouse.worldZ() end
        if not (wx and wy) then
            wz = player:getZ()
            wx = screenToIsoX(player:getPlayerNum(), x, y, wz)
            wy = screenToIsoY(player:getPlayerNum(), x, y, wz)
        end
        square = getCell():getGridSquare(math.floor(wx), math.floor(wy), math.floor(wz or player:getZ()))
    end
    return { viewpoint = inView, object = object, square = square }
end

local press = nil
local lastOpen = -100000
local SHUT_GAME_MENU_MS = 1000

function Input.open(player, target, cx, cy, holdKey)
    if holdKey == nil or holdKey >= 10000 then lastOpen = getTimestampMs() end
    local ok, page = pcall(R.Gather.page, player, target)
    if not ok then
        R.log("could not build the menu: " .. tostring(page))
        return nil
    end
    if page.why then R.once("why:" .. page.why, "menu for " .. tostring(page.title) .. ": " .. page.why) end
    return R.show(player, page, cx, cy, holdKey)
end

function Input.targetNow(player)
    if player:getVehicle() then return { seated = true, viewpoint = viewOn() } end
    if viewOn() and not cursorFree() then return Input.crosshairTarget(player), nil, nil end
    return Input.mouseTarget(player), getMouseX(), getMouseY()
end

local function blocked()
    local ui = ViewpointUI
    if ui and ui.Hub and ui.Hub.isOpen and ui.Hub.isOpen() then return true end
    if MainScreen and MainScreen.instance and MainScreen.instance:isVisible() then return true end
    return ISWorldMap_instance ~= nil and ISWorldMap_instance:isVisible()
end

local function onKey(key)
    if key == 0 or key ~= R.options.key then return end
    if getTimestampMs() - (R.closedAt or -100000) < 200 then return end
    if R.isOpen() then
        R.close("key pressed again")
        return
    end
    local player = getSpecificPlayer(0)
    if not ready(player) or getCell():getDrag(0) or blocked() then return end
    local target, x, y = Input.targetNow(player)
    Input.open(player, target, x, y, key)
end

local function onNumber(key)
    if not R.isOpen() then return end
    local slice = key - Keyboard.KEY_1 + 1
    if slice < 1 or slice > 10 then return end
    local hotbar = getPlayerHotbar and getPlayerHotbar(R.current.playerNum)
    if hotbar then hotbar.radialWasVisible = true end
    R.current:numberKey(key)
end

local function gunInHand(player)
    local item = player:getPrimaryHandItem()
    return item ~= nil and instanceof(item, "HandWeapon") and item:isRanged()
end
Input.gunInHand = gunInHand

local function claimsRightClick(player)
    if not ready(player) or player:getVehicle() then return false end
    if viewOn() then return R.options.rightClickFreeCursor and cursorFree() end
    return R.options.rightClickIsometric
end

local function claimsCrosshairClick(player)
    if not ready(player) or player:getVehicle() or not viewOn() or cursorFree() then return false end
    return R.options.rightClickCrosshair and not (R.options.gunsAim and gunInHand(player))
end

local function onRightDown(x, y)
    press = nil
    local player = getSpecificPlayer(0)
    if R.isOpen() or getCell():getDrag(0) or blocked() then return end
    if claimsCrosshairClick(player) then
        Input.open(player, Input.crosshairTarget(player), nil, nil, 10001)
        return
    end
    if not claimsRightClick(player) or player:isAiming() then return end
    press = { at = getTimestampMs(), x = x, y = y }
end

local function onObjectRightDown(object)
    if press then press.object = object end
end

local function onRightUp(x, y)
    local p = press
    press = nil
    if not p then return end
    if getTimestampMs() - p.at > RIGHT_CLICK_MS then return end
    if math.abs(x - p.x) + math.abs(y - p.y) > RIGHT_CLICK_MOVE then return end
    local player = getSpecificPlayer(0)
    if not claimsRightClick(player) then return end
    Input.open(player, Input.mouseTarget(player, p.object, p.x, p.y), x, y, nil)
end

local function wrapClickHandler()
    local H = ISObjectClickHandler
    if not H or H.rvfRadialWrapped then return end
    H.rvfRadialWrapped = true
    for _, name in ipairs({ "doRClick", "doRDoubleClick" }) do
        local original = H[name]
        if original then
            H[name] = function(...)
                if R.isOpen() or getTimestampMs() - lastOpen < SHUT_GAME_MENU_MS then return end
                return original(...)
            end
        end
    end
end

Events.OnKeyStartPressed.Add(onKey)
Events.OnKeyPressed.Add(onNumber)
Events.OnRightMouseDown.Add(onRightDown)
Events.OnObjectRightMouseButtonDown.Add(onObjectRightDown)
Events.OnRightMouseUp.Add(onRightUp)
Events.OnGameStart.Add(wrapClickHandler)
