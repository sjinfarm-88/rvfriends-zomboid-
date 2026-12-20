require "RVFBody/Content"
require "RVFBody/ElvenArms"
require "TimedActions/RVFBodySurgery"

local B = RVFBody
local C = {}
B.Client = C
C.cache = {}

function C.get(player)
    if not player then return nil end
    local key = B.key(player:getUsername())
    if B.isSingle() then return ModData.get(key) end
    return C.cache[key]
end

local function onReceive(key, data)
    if type(key) == "string" and key:sub(1, 8) == "RVFBody_" then
        C.cache[key] = type(data) == "table" and data or nil
    end
end

local function hello(playerIndex, player)
    if B.isSingle() or not player then return end
    sendClientCommand(player, B.MODULE, "hello", {})
    ModData.request(B.key(player:getUsername()))
end

RVFBodyBlackout = ISUIElement:derive("RVFBodyBlackout")

function RVFBodyBlackout:render()
    local t = (getTimestampMs() - self.start) / 1000
    local fade = 2
    local a = math.min(1, t / fade, (self.secs - t) / fade)
    self:drawRect(0, 0, self.width, self.height, math.max(0, math.min(0.97, a)), 0, 0, 0)
    if t >= self.secs then
        self.player:setBlockMovement(false)
        self:removeFromUIManager()
        C.blackoutUI = nil
    end
end

function C.blackout(player, secs)
    if not player or player:isDead() or C.blackoutUI then return end
    if not player:getVehicle() then
        player:setBumpType("stagger")
        player:setVariable("BumpDone", false)
        player:setVariable("BumpFall", true)
        player:setVariable("BumpFallType", "pushedFront")
    end
    player:setBlockMovement(true)
    local ui = RVFBodyBlackout:new(0, 0, getCore():getScreenWidth(), getCore():getScreenHeight())
    ui.player, ui.secs, ui.start = player, math.max(5, secs or 60), getTimestampMs()
    ui:initialise()
    ui:addToUIManager()
    C.blackoutUI = ui
    HaloTextHelper.addBadText(player, getText("UI_rvfbody_blackout"))
end

local function onServerCommand(module, command, args)
    if module ~= B.MODULE then return end
    local p = getPlayer()
    if not p then return end
    if command == "blackout" then
        C.blackout(p, args and args.secs)
        return
    end
    if command ~= "msg" then return end
    local text = getText(args.key, args.arg)
    if args.good then HaloTextHelper.addGoodText(p, text) else HaloTextHelper.addBadText(p, text) end
end

function C.nearbyPatients(player)
    local out = { player }
    if B.isSingle() then return out end
    local list = getOnlinePlayers()
    for i = 0, (list and list:size() or 0) - 1 do
        local o = list:get(i)
        if o and o ~= player and not o:isDead() and o:getZ() == player:getZ() and player:DistTo(o) <= 2.5 then
            table.insert(out, o)
        end
    end
    return out
end

local function patientName(player, patient)
    if patient == player then return getText("UI_rvfbody_yourself") end
    return patient:getDisplayName() or patient:getUsername()
end

function C.queueSurgery(player, patient, item, slotId, mode)
    if item then ISInventoryPaneContextMenu.transferIfNeeded(player, item) end
    if patient ~= player then
        ISTimedActionQueue.add(ISWalkToTimedAction:new(player, patient:getCurrentSquare()))
    end
    ISTimedActionQueue.add(RVFBodySurgery:new(player, patient, item, slotId, mode))
end

local function toolTip(option, text)
    local tip = ISInventoryPaneContextMenu.addToolTip()
    tip.description = text
    option.toolTip = tip
end

local function surgeryOption(menu, player, patient, item, slotId, mode, label)
    local tools = B.findTools(player)
    local rec = C.get(patient) or B.newRecord()
    local implantType = item and item:getFullType() or (rec.slots[slotId] and rec.slots[slotId].item)
    local opt = menu:addOption(label, player, C.queueSurgery, patient, item, slotId, mode)
    if not tools.ok then
        opt.notAvailable = true
        toolTip(opt, getText("UI_rvfbody_needTools"))
        return
    end
    if mode == "install" then
        local can, why = B.canInstall(rec, implantType)
        if not can then
            opt.notAvailable = true
            toolTip(opt, getText(why))
            return
        end
    end
    local chance = B.chance(player, patient, slotId, implantType, tools)
    local text = getText("UI_rvfbody_chance", tostring(chance)) .. (tools.sterile and "" or (" <LINE> " .. getText("UI_rvfbody_noSterile")))
    if mode == "install" then text = text .. " <LINE> " .. C.installNote(patient, rec, item) end
    toolTip(opt, text)
end

function C.installNote(patient, rec, item)
    local def = B.implants[item:getFullType()]
    local tier = B.itemTier(item)
    local used, cap = B.load(rec, B.tocLimbs(patient)), B.capacity(patient)
    local text = getText("UI_rvfbody_tierLine", getText("UI_rvfbody_tier_" .. tier), tostring(math.floor(B.TIERS[tier].eff * 100 + 0.5)) .. "%")
        .. " <LINE> " .. getText("UI_rvfbody_capacityInstall", tostring(def.load or 0), tostring(used), tostring(cap))
    if used + (def.load or 0) > cap then text = text .. " <LINE> <RED> " .. getText("UI_rvfbody_capacityWarn") end
    local fault = item:getModData()[B.FAULT_ITEM_KEY]
    if fault then text = text .. " <LINE> <RED> " .. getText("UI_rvfbody_fault_" .. fault) end
    return text
end

local function onInventoryMenu(playerIndex, context, items)
    local player = getSpecificPlayer(playerIndex)
    if not player then return end
    for _, entry in ipairs(items) do
        local item = type(entry) == "table" and entry.items and entry.items[1] or entry
        if instanceof(item, "InventoryItem") then
            local def = B.implants[item:getFullType()]
            if def then
                local parent = context:addOption(getText("UI_rvfbody_install"))
                local sub = ISContextMenu:getNew(context)
                context:addSubMenu(parent, sub)
                for _, patient in ipairs(C.nearbyPatients(player)) do
                    surgeryOption(sub, player, patient, item, def.slot, "install", patientName(player, patient))
                end
                return
            end
            if item:getType() == B.BLOOD_BAG_EMPTY_TYPE or item:getFullType() == B.BLOOD_BAG_FULL_TYPE then
                local draw = item:getType() == B.BLOOD_BAG_EMPTY_TYPE
                local parent = context:addOption(getText(draw and "UI_rvfbody_drawBlood" or "UI_rvfbody_giveBlood"))
                local sub = ISContextMenu:getNew(context)
                context:addSubMenu(parent, sub)
                for _, patient in ipairs(C.nearbyPatients(player)) do
                    sub:addOption(patientName(player, patient), player, C.queueSurgery, patient, item, "blood", draw and "draw" or "transfuse")
                end
                return
            end
            if B.ELVEN_STAVES[item:getFullType()] then
                local F = B.fletcher()
                for _, wood in ipairs(F and B.songsOf(C.get(player)) or {}) do
                    if F.woodOf(item) ~= wood then
                        context:addOption(getText("UI_rvfbody_singStave", F.woodName(wood)), player, C.sing, item, wood)
                    end
                end
            end
            if item:getType() == "Battery" then
                local rec = C.get(player)
                for _, e in pairs(rec and rec.slots or {}) do
                    local d = B.implants[e.item]
                    if B.needsPower(d) then
                        context:addOption(getText("UI_rvfbody_charge"), player, C.charge)
                        return
                    end
                end
            end
        end
    end
end

function C.charge(player)
    if B.isSingle() then
        B.Server.charge(player)
    else
        sendClientCommand(player, B.MODULE, "charge", {})
    end
end

function C.sing(player, item, wood)
    if B.isSingle() then
        B.Server.singStave(player, item:getID(), wood)
    else
        sendClientCommand(player, B.MODULE, "sing", { item = item:getID(), wood = wood })
    end
end

function C.reverie(player)
    if not player:isSitOnGround() then player:reportEvent("EventSitOnGround") end
    if B.isSingle() then
        B.Server.startReverie(player)
    else
        sendClientCommand(player, B.MODULE, "reverie", {})
    end
end

function C.toggle(player, slotId)
    if B.isSingle() then
        B.Server.toggle(player, slotId)
    else
        sendClientCommand(player, B.MODULE, "toggle", { slot = slotId })
    end
end

function C.repair(player, slotId)
    ISTimedActionQueue.add(RVFBodySurgery:new(player, player, nil, slotId, "repair"))
end

function C.chooseBranch(player, branchId)
    if B.isSingle() then
        B.Server.chooseBranch(player, branchId)
    else
        sendClientCommand(player, B.MODULE, "branch", { id = branchId })
    end
end

local function onWorldMenu(playerIndex, context, worldobjects, test)
    if test and ISWorldObjectContextMenu.Test then return true end
    local player = getSpecificPlayer(playerIndex)
    if not player or player:isDead() then return end
    local parent = context:addOption(getText("UI_rvfbody_menu"))
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    sub:addOption(getText("UI_rvfbody_open"), player, C.open)
    local own = C.get(player)
    local h = own and B.heritages[own.heritage]
    if h and h.reverie and not own.reverie then sub:addOption(getText("UI_rvfbody_reverie"), player, C.reverie) end
    for _, patient in ipairs(C.nearbyPatients(player)) do
        local rec = C.get(patient)
        for _, slotId in ipairs(B.slotOrder) do
            local e = rec and rec.slots[slotId]
            if e then
                surgeryOption(sub, player, patient, nil, slotId, "remove",
                    getText("UI_rvfbody_removeFrom", getItemNameFromFullType(e.item), patientName(player, patient)))
            end
        end
    end
end

function C.lookOf(player)
    local rec = C.get(player)
    return rec and rec.look or {}
end

function C.setLook(player, look)
    if B.isSingle() then
        B.Server.setLook(player, look)
    else
        sendClientCommand(player, B.MODULE, "look", look)
    end
end

local function requestOthers()
    if B.isSingle() then return end
    local list = getOnlinePlayers()
    for i = 0, (list and list:size() or 0) - 1 do
        local o = list:get(i)
        local key = o and B.key(o:getUsername())
        if key and not C.cache[key] then ModData.request(key) end
    end
end

local carryApplied = 0

local function clientCarry()
    local p = getPlayer()
    local rec = p and C.get(p)
    if B.isSingle() or not rec then return end
    local fx = B.collect(rec)
    local want = math.floor((fx.carry or 0) + 0.5)
    if want == carryApplied then return end
    p:setMaxWeightBase(math.max(1, p:getMaxWeightBase() - carryApplied + want))
    carryApplied = want
end

local LENS_RANGE = 8
local LENS_EVERY_MS = 4000
local LENS_BEHIND = -0.3
local lastLens = 0

function C.zombiesBehind(p)
    local zs = getCell():getZombieList()
    local fwd = p:getForwardDirection()
    local n = 0
    for i = 0, (zs and zs:size() or 0) - 1 do
        local z = zs:get(i)
        local dx, dy = z:getX() - p:getX(), z:getY() - p:getY()
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 0.5 and d <= LENS_RANGE and math.floor(z:getZ()) == math.floor(p:getZ()) and not z:isDead()
            and (dx * fwd:getX() + dy * fwd:getY()) / d < LENS_BEHIND then
            n = n + 1
        end
    end
    return n
end

local function threatLens()
    local now = getTimestampMs()
    if now - lastLens < LENS_EVERY_MS then return end
    lastLens = now
    local p = getPlayer()
    local rec = p and not p:isDead() and C.get(p)
    local e = rec and rec.slots.eyes
    local def = e and B.implants[e.item]
    if not (def and def.effects and def.effects.threatLens and not e.off and B.isWorking(e)) then return end
    local n = C.zombiesBehind(p)
    if n > 0 then HaloTextHelper.addBadText(p, getText("UI_rvfbody_threatBehind", tostring(n))) end
end

function C.open(player)
    if B.UI and B.UI.open then B.UI.open(player) end
end

Events.OnReceiveGlobalModData.Add(onReceive)
Events.OnCreatePlayer.Add(hello)
Events.OnServerCommand.Add(onServerCommand)
Events.OnFillInventoryObjectContextMenu.Add(onInventoryMenu)
Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)
Events.EveryOneMinute.Add(clientCarry)
Events.EveryTenMinutes.Add(requestOthers)
Events.OnTick.Add(threatLens)
