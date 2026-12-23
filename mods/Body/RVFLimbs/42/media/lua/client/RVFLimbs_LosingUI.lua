require "RVFLimbs/Slots"
require "TimedActions/RVFLimbsActions"
require "XpSystem/ISUI/ISHealthPanel"
require "ISUI/ISModalDialog"
require "ISUI/ISInventoryPaneContextMenu"

local L = RVFLimbs
local toldCure = {}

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

local function suspicious(patient, slot)
    for _, part in pairs(L.parts(patient, slot)) do
        if part:bitten() or part:scratched() or part:getCutTime() > 0 then return true end
    end
    return false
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

-- The patient's own game knows the infection best, so a friend goes by the number that came with the yes.
local function cureShown(doctor, patient, slot, plan)
    if not suspicious(patient, slot) and not plan.cure then return nil end
    if doctor ~= patient and isClient() then return toldCure[patient:getUsername() .. slot.id] or plan.cure end
    return plan.cure or L.cureByAge(0)
end

function L.cutText(doctor, patient, slot, withAxe)
    local plan = L.cutPlan(doctor, patient, slot, withAxe)
    local lines = {
        getText(slot.kind == "Arm" and "UI_RVFLimbs_AskArm" or "UI_RVFLimbs_AskLeg", limbName(slot)),
        "",
        getText("UI_RVFLimbs_Time", tostring(math.ceil(plan.minutes))),
        getText("UI_RVFLimbs_Blood", string.format("%.1f", plan.blood / 1000)),
        getText("UI_RVFLimbs_Faint", tostring(plan.faint)),
    }
    local cure = cureShown(doctor, patient, slot, plan)
    if cure then lines[#lines + 1] = getText("UI_RVFLimbs_Cure", tostring(cure)) end
    if not plan.strapped then lines[#lines + 1] = getText("UI_RVFLimbs_NoStrap") end
    lines[#lines + 1] = ""
    lines[#lines + 1] = getText("UI_RVFLimbs_Forever")
    return table.concat(lines, "\n")
end

local function cutOption(doctor, patient, slot, tools, withAxe)
    local problem = L.cutProblem(doctor, patient, slot)
    if not problem and not withAxe and not (tools.saw and tools.blade) then problem = "UI_RVFLimbs_NeedTools" end
    local text = getText(withAxe and "UI_RVFLimbs_CutAxe" or "UI_RVFLimbs_Cut", limbName(slot))
    if problem then return { id = "cut", text = text, why = getText(problem) } end
    if not L.mayCut(doctor, patient, slot) then
        return { id = "ask", text = getText("UI_RVFLimbs_AskFriend", nameOf(patient), limbName(slot)), run = function()
            sendClientCommand(doctor, L.MODULE, "ask", { patient = patient:getOnlineID(), slot = slot.id })
        end }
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
    local doctor, patient = self.otherPlayer or self.character, self.character
    local slot = L.slotOfPart(bodyPart)
    local menu = slot and getPlayerContextMenu(doctor:getPlayerNum())
    if not menu then return end
    local options = L.limbOptions(doctor, patient, slot.id)
    if #options == 0 then return end
    addTo(menu, options)
    menu:setVisible(true)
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

-- A healthy limb has no line on the health page, so the saw offers it too.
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

local commands = {}

function commands.state(args) L.fromServer[args.username] = args.state end

function commands.asked(args)
    local player = getPlayer()
    local text = getText("UI_RVFLimbs_FriendAsks", args.by, limbName(L.slot(args.slot)))
    ask(player, text .. "\n\n" .. getText("UI_RVFLimbs_Forever"), function(yes)
        sendClientCommand(player, L.MODULE, "answer", { yes = yes })
    end)
end

function commands.answered(args)
    toldCure[args.by .. args.slot] = args.cure
    getPlayer():setHaloNote(getText(args.yes and "UI_RVFLimbs_SaysYes" or "UI_RVFLimbs_SaysNo", args.by))
end

Events.OnServerCommand.Add(function(module, command, args)
    if module == L.MODULE and commands[command] then commands[command](args) end
end)
Events.OnCreatePlayer.Add(function(_, player) sendClientCommand(player, L.MODULE, "hello", {}) end)
