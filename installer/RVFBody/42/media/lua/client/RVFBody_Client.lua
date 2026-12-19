require "RVFBody/Content"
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

local function onServerCommand(module, command, args)
    if module ~= B.MODULE or command ~= "msg" then return end
    local p = getPlayer()
    if not p then return end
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
            if item:getType() == "Battery" then
                local rec = C.get(player)
                for _, e in pairs(rec and rec.slots or {}) do
                    local d = B.implants[e.item]
                    if d and d.kind == "cyber" then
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

function C.open(player)
    if B.UI and B.UI.open then B.UI.open(player) end
end

Events.OnReceiveGlobalModData.Add(onReceive)
Events.OnCreatePlayer.Add(hello)
Events.OnServerCommand.Add(onServerCommand)
Events.OnFillInventoryObjectContextMenu.Add(onInventoryMenu)
Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)
