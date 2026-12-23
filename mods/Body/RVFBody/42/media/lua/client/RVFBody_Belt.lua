require "RVFBody/Belts"
require "RVFBody_Client"
require "TimedActions/ISBaseTimedAction"

local B = RVFBody
local C = B.Client
local T = { options = { key = Keyboard.KEY_B } }
C.Belt = T

local BUCKLE_MS = 1100
local PROMPT_MS = 6000
local HOLD_MS = 400
local RESEND_MS = 2000
local UNBUCKLE_TICKS, PANIC_TICKS = 25, 12

local function seated()
    local p = getPlayer()
    local v = p and not p:isDead() and p:getVehicle()
    if not v then return p end
    local seat = v:getSeat(p)
    return p, v, seat, B.beltFor(v, seat)
end

function T.worn(p)
    return B.beltWorn(p, C.get(p)) ~= nil
end

local function send(p, on)
    sendClientCommand(p, B.MODULE, "belt", { on = on })
end

local function stopChime()
    if T.chime then getSoundManager():stopUISound(T.chime) end
    T.chime = nil
end

function T.unbuckle(p)
    if not T.worn(p) then return end
    getSoundManager():playUISound("RVFBodyBeltOpen")
    send(p, false)
end

function T.toggle(p)
    local _, v, seat, kind = seated()
    if not v then return end
    if not kind then
        HaloTextHelper.addBadText(p, getText("UI_rvfbody_beltNone"))
    elseif T.worn(p) then
        T.unbuckle(p)
    elseif not T.buckling then
        T.buckling = { at = getTimestampMs(), vehicle = v, seat = seat }
    end
end

local function watch()
    local p, v, seat, kind = seated()
    if not v then
        if T.vehicle then
            stopChime()
            T.vehicle, T.buckling, T.promptUntil, T.engine = nil, nil, nil, nil
            local rec = p and C.get(p)
            if rec and rec.belt then send(p, false) end
        end
        return
    end
    local now = getTimestampMs()
    if v ~= T.vehicle or seat ~= T.seat then
        T.vehicle, T.seat, T.buckling, T.engine = v, seat, nil, nil
        T.promptUntil = now + PROMPT_MS
    end
    local rec = C.get(p)
    if rec and rec.belt and rec.belt.seat ~= seat and now - (T.sentAt or 0) > RESEND_MS then
        T.sentAt = now
        send(p, false)
    end
    local worn = T.worn(p)
    if T.buckling and now - T.buckling.at >= BUCKLE_MS then
        T.buckling = nil
        getSoundManager():playUISound("RVFBodyBeltClick")
        send(p, true)
    end
    local running = v:isEngineRunning()
    if seat == 0 and kind and running and not T.engine and not worn then
        T.chime = getSoundManager():playUISound("RVFBodyBeltChime")
    elseif T.chime and (worn or not running) then
        stopChime()
    end
    T.engine = running
    if kind and not worn and (T.buckling or now < T.promptUntil) then T.showPrompt() end
end

RVFBodyBeltPrompt = ISUIElement:derive("RVFBodyBeltPrompt")

function T.promptWanted()
    local p, v, _, kind = seated()
    return v and kind and not T.worn(p) and (T.buckling or getTimestampMs() < (T.promptUntil or 0))
end

function RVFBodyBeltPrompt:render()
    if not T.promptWanted() then
        self:removeFromUIManager()
        T.prompt = nil
        return
    end
    local tm, font = getTextManager(), UIFont.Medium
    local key = getKeyName(T.options.key)
    local text = getText(T.buckling and "UI_rvfbody_beltBuckling" or "UI_rvfbody_beltPrompt")
    local keyW, h = tm:MeasureStringX(font, key) + 14, tm:getFontHeight(font) + 14
    local w = keyW + tm:MeasureStringX(font, text) + 34
    self:setX((getCore():getScreenWidth() - w) / 2)
    self:setY(getCore():getScreenHeight() * 0.55)
    self:drawRect(0, 0, w, h, 0.8, 0.08, 0.09, 0.1)
    self:drawRectBorder(0, 0, w, h, 0.9, 0.3, 0.32, 0.34)
    self:drawRectBorder(10, 5, keyW, h - 10, 0.9, 0.65, 0.66, 0.67)
    self:drawText(key, 17, 7, 1, 1, 1, 1, font)
    self:drawText(text, keyW + 20, 7, 1, 1, 1, 1, font)
    if T.buckling then
        local done = math.min(1, (getTimestampMs() - T.buckling.at) / BUCKLE_MS)
        self:drawRect(0, h - 3, w * done, 3, 1, 0.85, 0.15, 0.13)
    end
end

function T.showPrompt()
    if T.prompt then return end
    T.prompt = RVFBodyBeltPrompt:new(0, 0, 10, 10)
    T.prompt:initialise()
    T.prompt:addToUIManager()
    if T.prompt.javaObject then T.prompt.javaObject:setConsumeMouseEvents(false) end
end

RVFBodyUnbuckle = ISBaseTimedAction:derive("RVFBodyUnbuckle")
function RVFBodyUnbuckle:isValid() return self.character:getVehicle() ~= nil end
function RVFBodyUnbuckle:perform()
    T.unbuckle(self.character)
    ISBaseTimedAction.perform(self)
end
function RVFBodyUnbuckle:new(character)
    local o = ISBaseTimedAction.new(self, character)
    o.stopOnWalk, o.stopOnRun, o.stopOnAim = false, false, false
    o.maxTime = UNBUCKLE_TICKS + PANIC_TICKS * character:getMoodles():getMoodleLevel(MoodleType.PANIC)
    return o
end

local function unbuckleFirst(p, needsStop)
    local v = p and p:getVehicle()
    if not v or p:isBlockMovement() or not T.worn(p) then return end
    if needsStop and not v:isDriver(p) and not v:isStopped() then return end
    ISTimedActionQueue.add(RVFBodyUnbuckle:new(p))
end

-- The belt shares its key with crafting: in a seat with a belt a tap is the belt, a hold is crafting.
local craftingArgs

local function sharesCrafting()
    return getCore():isKey(KeybindId.CRAFTING_UI, T.options.key)
end

local function craftingOpen()
    return ISEntityUI and ISEntityUI.IsWindowOpen(0, "HandcraftWindow")
end

local function keyDown(key)
    if key ~= T.options.key or T.downAt or craftingOpen() then return end
    local _, v, _, kind = seated()
    if v and kind then T.downAt = getTimestampMs() end
end

local function keyUp(key)
    if key ~= T.options.key or not T.downAt then return end
    local held = getTimestampMs() - T.downAt >= HOLD_MS
    T.downAt = nil
    T.upAt = getTimestampMs()
    if not held then return T.toggle(getPlayer()) end
    if sharesCrafting() then T.openCrafting = true end
end

local function finishHold()
    if not T.openCrafting or getTimestampMs() - T.upAt < 100 then return end
    T.openCrafting = nil
    if not craftingOpen() then T.craftingWindow(unpack(craftingArgs or { getPlayer(), nil }, 1, 6)) end
    craftingArgs = nil
end

local function hook()
    if T.hooked then return end
    T.hooked = true
    local exit, switch, radial = ISVehicleMenu.onExit, ISVehicleMenu.onSwitchSeat, ISVehicleMenu.showRadialMenu
    ISVehicleMenu.onExit = function(p, ...)
        unbuckleFirst(p, true)
        return exit(p, ...)
    end
    ISVehicleMenu.onSwitchSeat = function(p, ...)
        unbuckleFirst(p, false)
        return switch(p, ...)
    end
    ISVehicleMenu.showRadialMenu = function(p, ...)
        local result = radial(p, ...)
        local v = p and p:getVehicle()
        local menu = v and getPlayerRadialMenu(p:getPlayerNum())
        if menu and not menu:isEmpty() and B.beltFor(v, v:getSeat(p)) then
            menu:addSlice(getText(T.worn(p) and "UI_rvfbody_beltOff" or "UI_rvfbody_beltOn"), getTexture("media/ui/RVFBody/belt.png"), T.toggle, p)
        end
        return result
    end
    T.craftingWindow = ISEntityUI.OpenHandcraftWindow
    ISEntityUI.OpenHandcraftWindow = function(...)
        if sharesCrafting() and (T.downAt or T.openCrafting or getTimestampMs() - (T.upAt or 0) < 100) then
            craftingArgs = { ... }
            return
        end
        return T.craftingWindow(...)
    end
    local dash = ISVehicleDashboard.render
    ISVehicleDashboard.render = function(self, ...)
        if dash then dash(self, ...) end
        T.drawLamp(self)
    end
end

function T.lampOn()
    local p, v, _, kind = seated()
    return kind ~= nil and v ~= nil and (v:isEngineRunning() or v:isKeysInIgnition()) and not T.worn(p)
end

function T.drawLamp(dash)
    if not T.lampOn() then return end
    T.lamp = T.lamp or getTexture("media/ui/RVFBody/beltlamp.png")
    local gauge = dash.engineGauge or dash
    local size = math.floor(gauge:getWidth() * 0.32)
    dash:drawTextureScaled(T.lamp, gauge:getX() + gauge:getWidth() * 0.9, gauge:getY() - gauge:getWidth() * 0.15, size, size, 1, 1, 1, 1)
end

local function readOptions()
    local opts = PZAPI and PZAPI.ModOptions and PZAPI.ModOptions:getOptions("RVFBody")
    local key = opts and opts:getOption("belt")
    T.options.key = key and key:getValue() or T.options.key
end

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFBody", "RVF Body")
    opts:addKeyBind("belt", getText("UI_rvfbody_beltKey"), Keyboard.KEY_B)
    opts.apply = readOptions
end

Events.OnGameStart.Add(readOptions)
Events.OnGameStart.Add(hook)
Events.OnTick.Add(watch)
Events.OnTick.Add(finishHold)
Events.OnKeyStartPressed.Add(keyDown)
Events.OnKeyPressed.Add(keyUp)
