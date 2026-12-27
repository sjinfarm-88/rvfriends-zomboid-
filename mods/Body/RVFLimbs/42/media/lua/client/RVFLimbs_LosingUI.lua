require "RVFLimbs/Slots"
require "TimedActions/RVFLimbsActions"
require "XpSystem/ISUI/ISHealthPanel"
require "ISUI/ISModalDialog"
require "ISUI/ISInventoryPaneContextMenu"

local L = RVFLimbs

local function limbName(slot) return getText("UI_RVFLimbs_" .. slot.id) end
local function nameOf(player) return isClient() and player:getUsername() or player:getDescriptor():getForename() end

local function ask(player, text, answer)
    local dialog = ISModalDialog:new(0, 0, 460, 180, text, true, nil, function(_, button) answer(button.internal == "YES") end, player:getPlayerNum())
    dialog:initialise()
    dialog:addToUIManager()
    if JoypadState.players[player:getPlayerNum() + 1] then setJoypadFocus(player:getPlayerNum(), dialog) end
end

local function fetch(doctor, item)
    if item then ISInventoryPaneContextMenu.transferIfNeeded(doctor, item) end
end

local function wounded(patient, slot)
    for _, part in pairs(L.parts(patient, slot)) do
        if part:HasInjury() or part:isInfectedWound() then return true end
    end
    return false
end

local function bleeding(patient, slot)
    for _, part in pairs(L.parts(patient, slot)) do
        if part:getBleedingTime() > 0 and not part:bandaged() then return true end
    end
    return false
end

function L.cutText(doctor, patient, slot, withAxe)
    local plan = L.cutPlan(doctor, patient, slot, withAxe)
    local lines = {
        getText("UI_RVFLimbs_Ask" .. slot.kind .. (plan.high and "High" or ""), limbName(slot)),
        "",
        getText("UI_RVFLimbs_Time", tostring(math.ceil(plan.minutes))),
        getText("UI_RVFLimbs_Blood", string.format("%.1f", plan.blood / 1000)),
        getText("UI_RVFLimbs_Faint", tostring(plan.faint)),
    }
    if plan.cure then lines[#lines + 1] = getText("UI_RVFLimbs_Cure", tostring(plan.cure)) end
    if not plan.strapped then lines[#lines + 1] = getText("UI_RVFLimbs_NoStrap") end
    lines[#lines + 1] = ""
    lines[#lines + 1] = getText("UI_RVFLimbs_Forever")
    return table.concat(lines, "\n")
end

local function askPatient(patient, doctorName, slot, answer)
    local text = getText("UI_RVFLimbs_FriendAsks", doctorName, limbName(slot))
    ask(patient, text .. "\n\n" .. getText("UI_RVFLimbs_Forever"), answer)
end

local function askToCut(doctor, patient, slot)
    if isClient() then return sendClientCommand(doctor, L.MODULE, "ask", { patient = patient:getOnlineID(), slot = slot.id }) end
    askPatient(patient, nameOf(doctor), slot, function(yes)
        if yes then L.Server.allow(patient, doctor:getUsername(), slot.id) end
    end)
end

local function cutOption(doctor, patient, slot, tools, withAxe)
    local problem = L.cutProblem(doctor, patient, slot)
    if not problem and not withAxe and not (tools.saw and tools.blade) then problem = "UI_RVFLimbs_NeedTools" end
    local text = getText(withAxe and "UI_RVFLimbs_CutAxe" or "UI_RVFLimbs_Cut", limbName(slot))
    if problem then return { id = "cut", text = text, why = getText(problem) } end
    if not L.mayCut(doctor, patient, slot) then
        return { id = "ask", text = getText("UI_RVFLimbs_AskFriend", nameOf(patient), limbName(slot)), run = function() askToCut(doctor, patient, slot) end }
    end
    return { id = withAxe and "cutAxe" or "cut", text = text, why = L.cutText(doctor, patient, slot, withAxe), run = function()
        ask(doctor, L.cutText(doctor, patient, slot, withAxe), function(yes)
            if not yes then return end
            local saw, blade, axe = tools.saw, tools.blade, nil
            if withAxe then saw, blade, axe = nil, nil, tools.axe end
            fetch(doctor, saw)
            fetch(doctor, blade)
            fetch(doctor, axe)
            ISTimedActionQueue.add(RVFLimbsCutAction:new(doctor, patient, slot.id, saw, blade, axe))
        end)
    end }
end

local function strapOption(doctor, patient, slot, tools)
    local text = getText("UI_RVFLimbs_Strap", limbName(slot))
    local problem = L.strapProblem(doctor, patient, slot)
    if not problem and not (tools.band and tools.stick) then problem = "UI_RVFLimbs_NeedStrap" end
    if problem then return { id = "strap", text = text, why = getText(problem) } end
    return { id = "strap", text = text, why = getText("UI_RVFLimbs_StrapHelp"), run = function()
        fetch(doctor, tools.band)
        fetch(doctor, tools.stick)
        ISTimedActionQueue.add(RVFLimbsStrapAction:new(doctor, patient, slot.id, tools.band, tools.stick))
    end }
end

-- What can be done to a limb now, for any page that wants to offer it: { id, text, why, run }, without run when it can't be done.
function L.limbOptions(doctor, patient, slotId)
    local slot, out = L.slot(slotId), {}
    local record = slot and L.record(patient)
    if not record then return out end
    local hours = L.healing(patient, slot)
    if hours then out[#out + 1] = { id = "stump", text = getText("UI_RVFLimbs_StumpDays", tostring(math.ceil(hours / 24))), why = getText("UI_RVFLimbs_StumpHelp") } end
    local tools = L.tools(doctor)
    local own, hurt = L.isOwn(record, slot), wounded(patient, slot)
    if L.strapped(patient, slot) then
        out[#out + 1] = { id = "unstrap", text = getText("UI_RVFLimbs_Unstrap", limbName(slot)), why = getText("UI_RVFLimbs_UnstrapHelp"), run = function()
            ISTimedActionQueue.add(RVFLimbsUnstrapAction:new(doctor, patient, slot.id))
        end }
    elseif bleeding(patient, slot) or own and (hurt or tools.saw and tools.blade) then
        out[#out + 1] = strapOption(doctor, patient, slot, tools)
    end
    if own and (hurt or tools.saw and tools.blade) then
        out[#out + 1] = cutOption(doctor, patient, slot, tools, false)
        if tools.axe then out[#out + 1] = cutOption(doctor, patient, slot, tools, true) end
    end
    return out
end

local function addTo(menu, options)
    for _, option in ipairs(options) do
        local line = menu:addOption(option.text, nil, option.run or function() end)
        line.notAvailable = option.run == nil
        local tip = ISWorldObjectContextMenu.addToolTip()
        tip.description = option.why
        line.toolTip = tip
    end
end

local openMenu = ISHealthPanel.doBodyPartContextMenu
function ISHealthPanel:doBodyPartContextMenu(bodyPart, x, y)
    openMenu(self, bodyPart, x, y)
    if self.blockingMessage then return end
    local doctor, patient = self.otherPlayer or self.character, self.character
    local slot = L.slotOfPart(bodyPart)
    local menu = slot and getPlayerContextMenu(doctor:getPlayerNum())
    if not menu then return end
    local options = L.limbOptions(doctor, patient, slot.id)
    if #options == 0 then return end
    addTo(menu, options)
    menu:setVisible(true)
    local joypad = JoypadState.players[doctor:getPlayerNum() + 1]
    if not joypad then return end
    menu.mouseOver, menu.origin, joypad.focus = 1, self, menu
    updateJoypadFocus(joypad)
end

local function isSaw(item)
    for _, name in ipairs({ "SAW", "SMALL_SAW", "METAL_SAW", "CRUDE_SAW" }) do
        if item:hasTag(ItemTag[name]) then return true end
    end
    return false
end

local function near(doctor)
    local out, list = { doctor }, isClient() and getOnlinePlayers() or nil
    for i = 0, (list and list:size() or 0) - 1 do
        local other = list:get(i)
        if other ~= doctor and not other:isDead() and other:DistToSquared(doctor) < 4 then out[#out + 1] = other end
    end
    return out
end

Events.OnFillInventoryObjectContextMenu.Add(function(playerNum, context, items)
    local doctor, found = getSpecificPlayer(playerNum), false
    for _, item in ipairs(ISInventoryPane.getActualItems(items)) do found = found or isSaw(item) end
    if not found or not L.option("AllowCutting", true) then return end
    local line = context:addOption(getText("UI_RVFLimbs_SawMenu"), nil, nil)
    local menu = context:getNew(context)
    context:addSubMenu(line, menu)
    for _, patient in ipairs(near(doctor)) do
        local target = menu
        if patient ~= doctor then
            local name = menu:addOption(nameOf(patient), nil, nil)
            target = menu:getNew(menu)
            menu:addSubMenu(name, target)
        end
        for _, slot in ipairs(L.SLOTS) do
            local record = L.record(patient)
            if record and L.isOwn(record, slot) then addTo(target, { cutOption(doctor, patient, slot, L.tools(doctor), false) }) end
        end
    end
end)

local function legsWork(record)
    for _, slot in ipairs(L.SLOTS) do
        if slot.kind == "Leg" and not L.works(record, slot) then return false end
    end
    return true
end

local function checkLegs(player)
    local record = not player:isDead() and L.record(player)
    if not record then return end
    local data, able = player:getModData(), legsWork(record)
    if able and not data.RVFLimbsNoRun then return end
    data.RVFLimbsNoRun = not able or nil
    player:setAllowRun(able)
    player:setAllowSprint(able)
end

local function checkAllLegs()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player then checkLegs(player) end
    end
end

RVFBody.onSlotChange(checkAllLegs)
Events.EveryOneMinute.Add(checkAllLegs)

if not isClient() then return end

local commands, greeted, askedAt = {}, false, nil

local function playerAt(username)
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and player:getUsername() == username then return player end
    end
    return getPlayer()
end

function commands.state(args) L.fromServer[args.username] = args.state end
function commands.hello() greeted = true end

function commands.asked(args)
    local player = playerAt(args.to)
    askPatient(player, args.by, L.slot(args.slot), function(yes)
        sendClientCommand(player, L.MODULE, "answer", { id = args.id, yes = yes })
    end)
end

function commands.answered(args)
    playerAt(args.to):setHaloNote(getText(args.yes and "UI_RVFLimbs_SaysYes" or "UI_RVFLimbs_SaysNo", args.by))
end

function commands.busy(args) playerAt(args.to):setHaloNote(getText("UI_RVFLimbs_AskedAlready", args.by)) end

Events.OnServerCommand.Add(function(module, command, args)
    if module == L.MODULE and commands[command] then commands[command](args) end
end)

-- The game drops what a client sends before it is in the world, so this asks until the server has answered.
Events.OnTick.Add(function()
    if greeted or askedAt and getTimestampMs() - askedAt < 3000 then return end
    askedAt = getTimestampMs()
    sendClientCommand(getPlayer(), L.MODULE, "hello", {})
end)
