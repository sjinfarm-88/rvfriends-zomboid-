require "RVFSeatBelts/Belts"
require "TimedActions/ISBaseTimedAction"

local B = RVFSeatBelts
local T = { options = { key = Keyboard.KEY_B } }
B.Client = T

local BUCKLE_MS = 1100
local PROMPT_MS = 6000
local HOLD_MS = 400
local RESEND_MS, JOIN_MS, ASK_MS = 2000, 10000, 3000
local UNBUCKLE_TICKS, PANIC_TICKS = 25, 12

local function seated()
    local p = getPlayer()
    local v = p and not p:isDead() and p:getVehicle()
    if not v then return p end
    local seat = v:getSeat(p)
    return p, v, seat, B.beltFor(v, seat)
end

function T.worn(p)
    return B.worn(p) ~= nil
end

local function send(p, on)
    T.sentAt = getTimestampMs()
    sendClientCommand(p, B.MODULE, "belt", { on = on })
end

local function stopChime()
    if T.chime then getSoundManager():stopUISound(T.chime) end
    T.chime = nil
end

function T.unbuckle(p)
    if not T.worn(p) then return end
    getSoundManager():playUISound("RVFSeatBeltsOpen")
    send(p, false)
end

function T.toggle(p)
    local _, v, seat, kind = seated()
    if not v then return end
    if not kind then
        HaloTextHelper.addBadText(p, getText("UI_RVFSeatBelts_none"))
    elseif T.worn(p) then
        T.unbuckle(p)
    elseif not T.buckling then
        T.buckling = { at = getTimestampMs(), vehicle = v, seat = seat }
    end
end

-- A belt noted for another seat, or for someone on foot, is taken off; after joining, the vehicle may load late.
local function clearStale(p, seat, now)
    local rec = p and B.records[B.user(p)]
    if not rec or not rec.seat or rec.seat == seat or now - (T.sentAt or 0) <= RESEND_MS then return end
    if seat or now - (T.joinedAt or 0) > JOIN_MS then send(p, false) end
end

local function watch()
    local p, v, seat, kind = seated()
    local now = getTimestampMs()
    clearStale(p, seat, now)
    if not v then
        if T.vehicle then stopChime() end
        T.vehicle, T.buckling, T.promptUntil, T.engine = nil, nil, nil, nil
        return
    end
    if v ~= T.vehicle or seat ~= T.seat then
        T.vehicle, T.seat, T.buckling, T.engine = v, seat, nil, nil
        T.promptUntil = now + PROMPT_MS
    end
    local worn = T.worn(p)
    if T.buckling and now - T.buckling.at >= BUCKLE_MS then
        T.buckling = nil
        getSoundManager():playUISound("RVFSeatBeltsClick")
        send(p, true)
    end
    local running = v:isEngineRunning()
    if seat == 0 and kind and running and not T.engine and not worn then
        T.chime = getSoundManager():playUISound("RVFSeatBeltsChime")
    elseif T.chime and (worn or not running) then
        stopChime()
    end
    T.engine = running
    if kind and not worn and (T.buckling or now < T.promptUntil) then T.showPrompt() end
end

RVFSeatBeltsPrompt = ISUIElement:derive("RVFSeatBeltsPrompt")

function T.promptWanted()
    local p, v, _, kind = seated()
    return v and kind and not T.worn(p) and (T.buckling or getTimestampMs() < (T.promptUntil or 0))
end

function RVFSeatBeltsPrompt:render()
    if not T.promptWanted() then
        self:removeFromUIManager()
        T.prompt = nil
        return
    end
    local tm, font = getTextManager(), UIFont.Medium
    local key = getKeyName(T.options.key)
    local text = getText(T.buckling and "UI_RVFSeatBelts_buckling" or "UI_RVFSeatBelts_prompt")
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
    T.prompt = RVFSeatBeltsPrompt:new(0, 0, 10, 10)
    T.prompt:initialise()
    T.prompt:addToUIManager()
    if T.prompt.javaObject then T.prompt.javaObject:setConsumeMouseEvents(false) end
end

RVFSeatBeltsUnbuckle = ISBaseTimedAction:derive("RVFSeatBeltsUnbuckle")
function RVFSeatBeltsUnbuckle:isValid() return self.character:getVehicle() ~= nil end
function RVFSeatBeltsUnbuckle:perform()
    T.unbuckle(self.character)
    ISBaseTimedAction.perform(self)
end
function RVFSeatBeltsUnbuckle:new(character)
    local o = ISBaseTimedAction.new(self, character)
    o.stopOnWalk, o.stopOnRun, o.stopOnAim = false, false, false
    o.maxTime = UNBUCKLE_TICKS + PANIC_TICKS * character:getMoodles():getMoodleLevel(MoodleType.PANIC)
    return o
end

local function unbuckleFirst(p, needsStop)
    local v = p and p:getVehicle()
    if not v or p:isBlockMovement() or not T.worn(p) then return end
    if needsStop and not v:isDriver(p) and not v:isStopped() then return end
    ISTimedActionQueue.add(RVFSeatBeltsUnbuckle:new(p))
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
            menu:addSlice(getText(T.worn(p) and "UI_RVFSeatBelts_off" or "UI_RVFSeatBelts_on"), getTexture("media/ui/RVFSeatBelts/belt.png"), T.toggle, p)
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
    T.lamp = T.lamp or getTexture("media/ui/RVFSeatBelts/beltlamp.png")
    local gauge = dash.engineGauge or dash
    local size = math.floor(gauge:getWidth() * 0.32)
    dash:drawTextureScaled(T.lamp, gauge:getX() + gauge:getWidth() * 0.9, gauge:getY() - gauge:getWidth() * 0.15, size, size, 1, 1, 1, 1)
end

local function readOptions()
    local opts = PZAPI and PZAPI.ModOptions and PZAPI.ModOptions:getOptions("RVFSeatBelts")
    local key = opts and opts:getOption("belt")
    T.options.key = key and key:getValue() or T.options.key
end

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFSeatBelts", "RVF Seat Belts")
    opts:addKeyBind("belt", getText("UI_RVFSeatBelts_key"), Keyboard.KEY_B)
    opts.apply = readOptions
end

local function joined()
    T.joinedAt = getTimestampMs()
    T.unanswered = isClient()
end

local function askForMyBelt()
    local now = getTimestampMs()
    if not T.unanswered or now - (T.askedAt or 0) < ASK_MS then return end
    T.askedAt = now
    sendClientCommand(getPlayer(), B.MODULE, "hello", {})
end

local function onServerCommand(module, command, args)
    if module ~= B.MODULE then return end
    if command == "belt" then
        T.unanswered = false
        B.records[B.user(getPlayer())] = { seat = args and args.seat }
    elseif command == "msg" then
        HaloTextHelper.addBadText(getPlayer(), getText(args.key))
    end
end

Events.OnServerCommand.Add(onServerCommand)
Events.OnGameStart.Add(joined)
Events.OnGameStart.Add(readOptions)
Events.OnGameStart.Add(hook)
Events.OnTick.Add(askForMyBelt)
Events.OnTick.Add(watch)
Events.OnTick.Add(finishHold)
Events.OnKeyStartPressed.Add(keyDown)
Events.OnKeyPressed.Add(keyUp)
