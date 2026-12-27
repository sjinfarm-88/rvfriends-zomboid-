require "ISUI/ISPanel"
require "ISUI/ISButton"
require "RVFBody/Content"
require "RVFBody/Autodoc"
require "RVFBody_Client"
require "TimedActions/RVFBodyLieOnTable"

local B = RVFBody
local A, C = B.Autodoc, B.Client
local K = { ops = {} }
C.Autodoc = K

local HEARING_RANGE = 20
local BLACK = 0.97

local function registerPack()
    if K.packed or type(Viewpoint) ~= "table" or type(Viewpoint.ModelPacks) ~= "table" then return end
    local ok, res = pcall(function() return Viewpoint.ModelPacks.register("RVFBody", "media/rvf_autodoc_3d/package.properties") end)
    K.packed = ok and res and true or false
    print("[RVFBody] Autodoc 3D models " .. (K.packed and "handed to Viewpoint" or "not taken by Viewpoint: " .. tostring(res)))
end

local BLUE = { back = { 0.02, 0.06, 0.12 }, frame = { 0.62, 0.60, 0.54 }, line = { 0.32, 0.72, 0.86 }, dim = { 0.18, 0.36, 0.46 }, warm = { 0.95, 0.72, 0.30 } }
local ARMY_GREEN = { back = { 0.01, 0.05, 0.02 }, frame = { 0.24, 0.26, 0.16 }, line = { 0.30, 0.85, 0.40 }, dim = { 0.12, 0.36, 0.17 }, warm = { 0.78, 1.00, 0.58 } }
local BEAT = { { 0.00, 0 }, { 0.10, 0.12 }, { 0.16, 0 }, { 0.24, -0.12 }, { 0.28, 1 }, { 0.33, -0.3 }, { 0.38, 0 }, { 0.52, 0.22 }, { 0.62, 0 }, { 1.00, 0 } }

local function heartLine(t)
    t = t % 1
    for i = 2, #BEAT do
        local a, b = BEAT[i - 1], BEAT[i]
        if t <= b[1] then return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1]) end
    end
    return 0
end

local function rect(ui, x, y, w, h, c, a) ui:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end

function K.drawMonitor(ui, x, y, w, h, op, alpha)
    local colours = op.machine == "field" and ARMY_GREEN or BLUE
    rect(ui, x - 8, y - 8, w + 16, h + 16, colours.frame, alpha)
    rect(ui, x, y, w, h, colours.back, alpha)
    local small, medium = UIFont.Small, UIFont.Medium
    local line = getTextManager():getFontHeight(small) + 4
    local head = getText("UI_rvfbody_autodoc_screen_" .. op.mode, getItemNameFromFullType(op.implant))
    ui:drawText(head, x + 12, y + 8, colours.line[1], colours.line[2], colours.line[3], alpha, medium)
    local top = y + 16 + getTextManager():getFontHeight(medium)
    for i, ph in ipairs(A.PHASES) do
        local c = i == op.phase and colours.warm or i < op.phase and colours.line or colours.dim
        ui:drawText(getText("UI_rvfbody_autodoc_phase_" .. ph.id), x + 28, top + (i - 1) * line, c[1], c[2], c[3], alpha, small)
        if i <= op.phase then rect(ui, x + 14, top + (i - 1) * line + line / 2 - 4, 6, 6, c, alpha) end
    end
    local gx, gw, mid, tall = x + w * 0.46, w * 0.5, top + line * 2.2, line * 1.6
    local now = getTimestampMs() / 1000
    local step, last = 3, nil
    for px = 0, gw - step, step do
        local v = mid - heartLine((now - (gw - px) / 90) * 0.95) * tall
        local from = last or v
        rect(ui, gx + px, math.min(from, v), step, math.abs(v - from) + 2, colours.line, alpha)
        last = v
    end
    local ph = A.PHASES[op.phase]
    local done = ph and math.min(1, (now - op.at) / ph.secs) or 1
    local by = y + h - 22
    rect(ui, gx, by, gw, 8, colours.dim, alpha * 0.6)
    rect(ui, gx, by, gw * done, 8, colours.warm, alpha)
end

RVFBodyAutodocSleep = ISUIElement:derive("RVFBodyAutodocSleep")

function RVFBodyAutodocSleep:darkness()
    local now = getTimestampMs() / 1000
    if self.endedAt then return math.max(0, self.level * (1 - (now - self.endedAt) / 1.2)) end
    local ph, t = A.PHASES[self.op.phase], now - self.op.at
    if ph.id == "sleep" then return math.min(BLACK, math.max(0, (t - 1.5) / 3.5) * BLACK) end
    if ph.id == "wake" then return math.max(0.05, BLACK * (1 - t / ph.secs)) end
    return BLACK
end

function RVFBodyAutodocSleep:render()
    local a = self:darkness()
    self.level = self.endedAt and self.level or a
    if self.endedAt and a <= 0 or self.player:isDead() then
        self:removeFromUIManager()
        if K.sleep == self then K.sleep = nil end
        return
    end
    self:drawRect(0, 0, self.width, self.height, a, 0, 0, 0)
    if self.endedAt or a < 0.5 then return end
    local w, h = 460, 210
    K.drawMonitor(self, (self.width - w) / 2, self.height * 0.6, w, h, self.op, (a - 0.5) * 1.6)
end

RVFBodyAutodocWindow = ISPanel:derive("RVFBodyAutodocWindow")

function RVFBodyAutodocWindow:createChildren()
    local y = self.height - 38
    self.stop = ISButton:new(14, y, 180, 26, getText("UI_rvfbody_autodoc_stop"), self, RVFBodyAutodocWindow.onStop)
    self.stop:initialise()
    self.stop.backgroundColor = { r = 0.55, g = 0.08, b = 0.06, a = 0.95 }
    self:addChild(self.stop)
    self.away = ISButton:new(self.width - 114, y, 100, 26, getText("UI_rvfbody_autodoc_close"), self, RVFBodyAutodocWindow.close)
    self.away:initialise()
    self:addChild(self.away)
end

function RVFBodyAutodocWindow:onStop()
    K.stop(self.player, self.op.key)
end

function RVFBodyAutodocWindow:close()
    self:removeFromUIManager()
    if K.window == self then K.window = nil end
end

function RVFBodyAutodocWindow:prerender()
    ISPanel.prerender(self)
    if K.ops[self.op.key] ~= self.op or self.player:isDead() or not K.near(self.player, self.op) then return self:close() end
    K.drawMonitor(self, 22, 22, self.width - 44, self.height - 84, self.op, 1)
end

function K.near(player, op)
    return math.abs(player:getX() - op.x) <= A.REACH + 1 and math.abs(player:getY() - op.y) <= A.REACH + 1 and math.floor(player:getZ()) == op.z
end

function K.watch(player, op)
    if K.window then K.window:close() end
    local w, h = 504, 300
    local ui = RVFBodyAutodocWindow:new((getCore():getScreenWidth() - w) / 2, getCore():getScreenHeight() - h - 160, w, h)
    ui.player, ui.op, ui.moveWithMouse = player, op, true
    ui.backgroundColor = { r = 0.10, g = 0.10, b = 0.11, a = 0.95 }
    ui:initialise()
    ui:addToUIManager()
    K.window = ui
end

function K.stop(player, key)
    if B.isSingle() then
        B.Server.Autodoc.stopBy(player, key)
    else
        sendClientCommand(player, B.MODULE, "autodocStop", { key = key })
    end
end

local function patientOf(op)
    if B.isSingle() then return getSpecificPlayer(op.seat or 0) end
    local me = getPlayer()
    if me and me:getOnlineID() == op.id then return me end
    return getPlayerByOnlineID(op.id)
end

local function isHere(p) return p ~= nil and (B.isSingle() or p == getPlayer()) end

local function hold(p, op)
    p:setCollidable(false)
    p:setIgnoreMovement(true)
    p:setIgnoreAimingInput(true)
    p:setBlockMovement(true)
    p:setX(op.x)
    p:setY(op.y)
    p:setTargetAndCurrentDirection(op.dx, op.dy)
end

local function letGo(p, op)
    p:setX(op.bx)
    p:setY(op.by)
    p:setLastX(op.bx)
    p:setLastY(op.by)
    p:setIgnoreMovement(false)
    p:setIgnoreAimingInput(false)
    p:setBlockMovement(false)
    p:setCollidable(true)
end

local function begin(op)
    if not isHere(op.patient) then return end
    hold(op.patient, op)
    op.patient:setLastX(op.x)
    op.patient:setLastY(op.y)
    local seat = op.patient:getPlayerNum()
    local ui = RVFBodyAutodocSleep:new(getPlayerScreenLeft(seat), getPlayerScreenTop(seat), getPlayerScreenWidth(seat), getPlayerScreenHeight(seat))
    ui.player, ui.op, ui.level = op.patient, op, 0
    ui:initialise()
    ui:addToUIManager()
    K.sleep, op.sleep = ui, ui
end

local function finish(op)
    K.ops[op.key] = nil
    if op.patient then op.patient:clearVariable("RVFAutodoc") end
    if not isHere(op.patient) then return end
    letGo(op.patient, op)
    if op.sleep then op.sleep.endedAt = getTimestampMs() / 1000 end
end

function C.onAutodoc(args)
    local op = K.ops[args.key]
    if args.phase == 0 then
        if op then finish(op) end
        return
    end
    local fresh = op == nil
    op = op or { key = args.key }
    for k, v in pairs(args) do op[k] = v end
    op.at, op.patient = getTimestampMs() / 1000, patientOf(op)
    K.ops[args.key] = op
    if fresh then begin(op) end
end

local SOUNDS = {
    { name = "RVFBodyAutodocBeep", every = 1.05 },
    { name = "RVFBodyAutodocBreath", every = 4.2 },
    { name = "RVFBodyAutodocMotor", every = 1.6, phases = { scan = true, cut = true, set = true, close = true } },
    { name = "RVFBodyAutodocSaw", every = 2.4, phases = { cut = true } },
}

local function hum(op, now)
    local me = getPlayer()
    if not me or me:DistToSquared(op.x, op.y) > HEARING_RANGE * HEARING_RANGE then return end
    op.next = op.next or {}
    local ph = A.PHASES[op.phase]
    for i, s in ipairs(SOUNDS) do
        if (not s.phases or s.phases[ph.id]) and now >= (op.next[i] or 0) then
            op.next[i] = now + s.every
            getWorld():getFreeEmitter(op.x, op.y, op.z):playSound(s.name)
        end
    end
end

function K.tick()
    if table.isempty(K.ops) then return end
    local now = getTimestampMs() / 1000
    for _, op in pairs(K.ops) do
        op.patient = op.patient or patientOf(op)
        if op.patient then op.patient:setVariable("RVFAutodoc", "lie") end
        if isHere(op.patient) then
            if not op.settled then ISTimedActionQueue.clear(op.patient) end
            op.settled = true
            hold(op.patient, op)
        end
        hum(op, now)
    end
end

local function offTable()
    local p = getPlayer()
    local sq = p and p:getCurrentSquare()
    if not sq or not A.pieceOn(sq, "table") then return end
    local set = A.find(sq)
    if set and set.step then letGo(p, { bx = set.step:getX() + 0.5, by = set.step:getY() + 0.5 }) end
end

function K.lieDown(player, set, item, slotId, mode)
    if item then ISInventoryPaneContextMenu.transferIfNeeded(player, item) end
    if player:getCurrentSquare() ~= set.step then ISTimedActionQueue.add(ISWalkToTimedAction:new(player, set.step)) end
    ISTimedActionQueue.add(RVFBodyLieOnTable:new(player, set.robot, item, slotId, mode))
end

local function option(menu, label, player, rec, set, item, slotId, mode)
    local implantType = item and item:getFullType() or rec.slots[slotId].item
    local opt = menu:addOption(label, player, K.lieDown, set, item, slotId, mode)
    local why = A.refuses(player, rec, set, implantType, mode)
    opt.notAvailable = why ~= nil
    local about = getText("UI_rvfbody_autodoc_about", tostring(A.odds(set.machine)))
    if not why and not A.powered(set.robotSquare) then about = about .. " " .. getText("UI_rvfbody_autodoc_onBattery") end
    C.toolTip(opt, why and getText(why) or about)
end

local function clickedSet(worldobjects)
    for _, o in ipairs(worldobjects) do
        local sq = o:getSquare()
        local _, piece = A.pieceOn(sq)
        if piece then return sq, piece.machine end
    end
end

local function onWorldMenu(playerIndex, context, worldobjects, test)
    if test and ISWorldObjectContextMenu.Test then return true end
    local player = getSpecificPlayer(playerIndex)
    if not player or player:isDead() then return end
    local sq, clicked = clickedSet(worldobjects)
    if not sq then return end
    local set, why = A.find(sq)
    local parent = context:addOption(getText("UI_rvfbody_autodoc_" .. (set and set.machine or clicked)))
    local op = set and set.head and K.ops[A.key(set.head)]
    if why and not op then
        parent.notAvailable = true
        C.toolTip(parent, getText(why))
        return
    end
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    if op then
        sub:addOption(getText("UI_rvfbody_autodoc_watch"), player, K.watch, op)
        sub:addOption(getText("UI_rvfbody_autodoc_stop"), player, K.stop, op.key)
        return
    end
    local rec = C.get(player) or B.newRecord()
    local any, listed = false, {}
    local items = player:getInventory():getAllEvalRecurse(function(it) return B.implants[it:getFullType()] ~= nil end)
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local def = B.implants[item:getFullType()]
        if def.kind ~= "bio" and not listed[item:getName()] then
            listed[item:getName()], any = true, true
            option(sub, getText("UI_rvfbody_autodoc_install", item:getName()), player, rec, set, item, def.slot, "install")
        end
    end
    for _, slotId in ipairs(B.slotOrder) do
        local e = rec.slots[slotId]
        local def = e and B.implants[e.item]
        if def and def.kind ~= "bio" then
            any = true
            option(sub, getText("UI_rvfbody_autodoc_remove", getItemNameFromFullType(e.item)), player, rec, set, nil, slotId, "remove")
        end
    end
    if not any then
        local none = sub:addOption(getText("UI_rvfbody_autodoc_nothing"))
        none.notAvailable = true
        C.toolTip(none, getText("UI_rvfbody_autodoc_nothingTip"))
    end
end

registerPack()
Events.OnGameBoot.Add(registerPack)
Events.OnGameStart.Add(registerPack)
Events.OnGameStart.Add(offTable)
Events.OnTick.Add(K.tick)
Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)
Events.OnServerCommand.Add(function(module, command, args)
    if module == B.MODULE and command == "autodoc" and type(args) == "table" then C.onAutodoc(args) end
end)
