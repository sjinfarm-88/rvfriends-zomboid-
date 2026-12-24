if isClient() then return end
require "RVFLimbs/Slots"
require "RVFLimbs_Server"

local L = RVFLimbs
local B = RVFBody
local S = L.Server

-- A stitched foot is the game's own way to a steady limp that shows as no wound; 50 is fully healed and stays.
local LIMP = 50
local ASK_AGAIN_MS = 10000

local WORN_ON = {
    arm_l = { "HANDS_LEFT", "LEFT_WRIST", "LEFT_RING_FINGER", "LEFT_MIDDLE_FINGER", "FORE_ARM_LEFT" },
    arm_r = { "HANDS_RIGHT", "RIGHT_WRIST", "RIGHT_RING_FINGER", "RIGHT_MIDDLE_FINGER", "FORE_ARM_RIGHT" },
    leg_l = { "CALF_LEFT", "ANKLE_HOLSTER" },
    leg_r = { "CALF_RIGHT", "ANKLE_HOLSTER" },
}

local asked, handsDue = {}, {}

local function now() return getGameTime():getWorldAgeHours() end
local function states() return ModData.getOrCreate(L.MODULE) end

local function tell(username)
    if isServer() then sendServerCommand(L.MODULE, "state", { username = username, state = states()[username] }) end
end

local function change(player, kind, key, value)
    local username = player:getUsername()
    local state = states()[username] or {}
    states()[username] = state
    if key then
        state[kind] = state[kind] or {}
        state[kind][key] = value
    else
        state[kind] = value
    end
    tell(username)
end

local function forget(player)
    local username = player:getUsername()
    if not states()[username] then return end
    states()[username] = nil
    tell(username)
end

local function sendBody(player)
    if isServer() then
        sendDamage(player)
        syncPlayerStats(player, -1)
    end
end

local function hold(strap, name, part)
    if part:getBleedingTime() <= 0 or part:bandaged() then return false end
    strap.held[name] = math.max(strap.held[name] or 0, part:getBleedingTime())
    part:setBleedingTime(0)
    return true
end

local function holdAll(player, slot, strap)
    local held = false
    for name, part in pairs(L.parts(player, slot)) do held = hold(strap, name, part) or held end
    return held
end

local function use(doctor, item)
    local container = item:getContainer()
    if not container then return end
    doctor:removeFromHands(item)
    container:Remove(item)
    if isServer() then
        sendRemoveItemFromContainer(container, item)
        sendEquip(doctor)
    end
end

local function give(doctor, fullType)
    local item = instanceItem(fullType)
    if not item then return end
    doctor:getInventory():AddItem(item)
    if isServer() then sendAddItemToContainer(doctor:getInventory(), item) end
end

function S.strap(doctor, patient, slot, band, stick)
    local strap = { at = now(), band = band:getFullType(), stick = stick:getFullType(), held = {} }
    use(doctor, band)
    use(doctor, stick)
    holdAll(patient, slot, strap)
    change(patient, "strap", slot.id, strap)
    sendBody(patient)
end

function S.unstrap(doctor, patient, slot)
    local strap = L.strapped(patient, slot)
    for name, part in pairs(L.parts(patient, slot)) do
        local open = part:deepWounded() or part:getCutTime() > 0 or part:getScratchTime() > 0 or part:getBiteTime() > 0
        if strap.held[name] and open then part:setBleedingTime(strap.held[name]) end
    end
    change(patient, "strap", slot.id, nil)
    give(doctor, strap.band)
    give(doctor, strap.stick)
    sendBody(patient)
end

function S.botch(patient, slot)
    local part = L.parts(patient, slot)[L.cutPlan(patient, patient, slot, false).high and "upper" or "lower"]
    if not part:deepWounded() then part:generateDeepWound() end
    part:setAdditionalPain(math.max(part:getAdditionalPain(), 50))
    local strap = L.strapped(patient, slot)
    if strap then holdAll(patient, slot, strap) end
    sendBody(patient)
end

-- SetBitten with one argument would set the infection, so both are given.
function S.cure(player)
    local body = player:getBodyDamage()
    for i = 0, body:getBodyParts():size() - 1 do
        local part = body:getBodyParts():get(i)
        if part:IsInfected() then part:SetBitten(false, false) end
        part:SetInfected(false)
        part:SetFakeInfected(false)
    end
    body:setInfected(false)
    body:setIsFakeInfected(false)
    body:setInfectionTime(-1)
    body:setInfectionMortalityDuration(-1)
    player:getStats():set(CharacterStat.ZOMBIE_INFECTION, 0)
    player:getStats():set(CharacterStat.ZOMBIE_FEVER, 0)
end

local function takeOffWhatHung(player, slot)
    local gone = {}
    for _, name in ipairs(WORN_ON[slot.id]) do
        if ItemBodyLocation[name] then gone[ItemBodyLocation[name]] = true end
    end
    local worn, off = player:getWornItems(), {}
    for i = 0, worn:size() - 1 do
        local item = worn:getItemByIndex(i)
        if item and gone[item:getBodyLocation()] then off[#off + 1] = item end
    end
    for _, item in ipairs(off) do
        local location = item:getBodyLocation()
        player:removeWornItem(item, false)
        if isServer() then sendClothing(player, location, nil) end
    end
    if #off > 0 and not isServer() then triggerEvent("OnClothingUpdated", player) end
end

function S.cut(doctor, patient, slot, withAxe)
    local plan = L.cutPlan(doctor, patient, slot, withAxe)
    local parts = L.parts(patient, slot)
    local cured = plan.cure ~= nil and ZombRand(100) < plan.cure
    change(patient, "high", slot.id, plan.high or nil)
    if plan.high then parts.upper:RestoreToFullHealth() end
    parts.tip:RestoreToFullHealth()
    parts.lower:RestoreToFullHealth()
    if cured then S.cure(patient) end

    local wound = L.stumpPart(patient, slot)
    wound:generateDeepWound()
    wound:setAdditionalPain(patient:getPainEffect() > 0 and 40 or 80)
    local clean = B.findTools(doctor).sterile
    if ZombRand(100) < (clean and plan.dirt / 5 or plan.dirt) then wound:setInfectedWound(true) end
    local strap = L.strapped(patient, slot)
    if strap then
        strap.held = {}
        holdAll(patient, slot, strap)
    end

    change(patient, "stump", slot.id, L.option("StumpDays", 10) * 24)
    change(patient, "allow", nil, nil)
    B.Server.setGone(patient, slot.id, true)
    B.Server.loseBlood(patient, plan.blood)
    if ZombRand(100) < plan.faint then B.Server.blackout(patient, B.Server.record(patient), "a limb cut off") end
    addXp(doctor, Perks.Doctor, 25)
    if patient:getSquare() then addBloodSplat(patient:getSquare(), plan.strapped and 8 or 20) end
    takeOffWhatHung(patient, slot)
    S.handsSoon(patient)
    S.tend(patient)
    sendBody(patient)
    print("[RVFLimbs] " .. patient:getUsername() .. " lost " .. slot.id .. ", blood " .. plan.blood .. " ml, infection " .. (plan.cure and (cured and "stopped" or "stays") or "none"))
end

local function hurt(part)
    return part:HasInjury() or part:IsInfected() or part:isInfectedWound() or part:getBleedingTime() > 0 or part:getHealth() < 100
end

-- Metal and air can't be bitten: a wound there goes, and an infection that came in through it as well.
local function clearLostParts(player, slot, record)
    local fitted = record.slots and record.slots[slot.id]
    local parts, cleared, bite = L.parts(player, slot), false, false
    local shin = fitted or L.cutHigh(player, slot)
    for _, part in ipairs(shin and { parts.lower, parts.tip } or { parts.tip }) do
        if hurt(part) then
            local stitches = part:getStitchTime()
            bite = bite or part:IsInfected()
            part:RestoreToFullHealth()
            part:setStitchTime(stitches)
            cleared = true
        end
    end
    return cleared, bite
end

local function freshAndNowhereElse(player)
    local body = player:getBodyDamage()
    for i = 0, body:getBodyParts():size() - 1 do
        if body:getBodyParts():get(i):IsInfected() then return false end
    end
    return body:isInfected() and L.infectionAge(player) < 0.1
end

local function limp(player, slot, record)
    if slot.kind ~= "Leg" then return false end
    local foot, lame = L.parts(player, slot).tip, not L.works(record, slot)
    if lame == (foot:getStitchTime() == LIMP) then return false end
    if not lame and L.isOwn(record, slot) then return false end
    foot:setStitchTime(lame and LIMP or 0)
    return true
end

local function strapHurts(player, slot, strap)
    local hours = now() - strap.at
    if hours < 2 then return false end
    local part = L.stumpPart(player, slot)
    if part:getAdditionalPain() >= 40 then return false end
    part:setAdditionalPain(math.min(40, part:getAdditionalPain() + 1))
    return true
end

-- Ten days with a clean bandage; slower when it is dirty, open or festering.
local function heal(player, slot, hours)
    local part = L.stumpPart(player, slot)
    local pace = 1
    if part:isInfectedWound() then
        pace = 0.25
    elseif part:HasInjury() and not (part:bandaged() and part:getBandageLife() > 0) then
        pace = 0.4
    end
    local before, left = math.ceil(hours / 24), hours - pace / 60
    states()[player:getUsername()].stump[slot.id] = left > 0 and left or nil
    if left <= 0 then part:RestoreToFullHealth() end
    if math.ceil(left / 24) ~= before then tell(player:getUsername()) end
    return left <= 0
end

function S.tend(player)
    if player:isDead() then return forget(player) end
    local record = B.Server.record(player)
    if not record or record.dead then return end
    local changed, bite = false, false
    for _, slot in ipairs(L.SLOTS) do
        if not L.isOwn(record, slot) then
            local cleared, bitten = clearLostParts(player, slot, record)
            changed, bite = cleared or changed, bitten or bite
            if not (record.slots and record.slots[slot.id]) then takeOffWhatHung(player, slot) end
            local design = L.designIn(slot, record.slots and record.slots[slot.id])
            if design and not L.DESIGNS[design].half and not L.cutHigh(player, slot) then
                change(player, "high", slot.id, true)
            end
        else
            if L.healing(player, slot) then change(player, "stump", slot.id, nil) end
            if L.cutHigh(player, slot) then change(player, "high", slot.id, nil) end
        end
        changed = limp(player, slot, record) or changed
        local strap = L.strapped(player, slot)
        if strap then
            changed = holdAll(player, slot, strap) or changed
            changed = strapHurts(player, slot, strap) or changed
        end
        local hours = L.healing(player, slot)
        if hours then changed = heal(player, slot, hours) or changed end
    end
    if bite and freshAndNowhereElse(player) then S.cure(player) end
    if changed then sendBody(player) end
end

local function needsBoth(item) return item ~= nil and item:isRequiresEquippedBothHands() end

function S.freeHands(player)
    local record = not player:isDead() and B.Server.record(player)
    if not record then return end
    local hands = L.workingHands(record)
    if hands == 2 then return end
    local first, second = player:getPrimaryHandItem(), player:getSecondaryHandItem()
    if not first and not second then return end
    if needsBoth(first) then forceDropHeavyItems(player) end
    if first and (hands == 0 or needsBoth(first)) then player:setPrimaryHandItem(nil) end
    if second and (hands == 0 or needsBoth(second) or player:getPrimaryHandItem()) then player:setSecondaryHandItem(nil) end
    if isServer() and (first ~= player:getPrimaryHandItem() or second ~= player:getSecondaryHandItem()) then sendEquip(player) end
end

function S.handsSoon(player) handsDue[player] = true end

local function handsChanged(character)
    if instanceof(character, "IsoPlayer") then S.handsSoon(character) end
end

local commands = {}

function commands.hello(player)
    for username, state in pairs(states()) do
        sendServerCommand(player, L.MODULE, "state", { username = username, state = state })
    end
end

function commands.ask(player, args)
    local patient, slot = getPlayerByOnlineID(args.patient), L.slot(args.slot)
    if not patient or not slot or patient == player or L.cutProblem(player, patient, slot) then return end
    if patient:DistToSquared(player) > 9 then return end
    local before = asked[patient:getUsername()]
    if before and getTimestampMs() - before.at < ASK_AGAIN_MS then return end
    asked[patient:getUsername()] = { by = player:getUsername(), slot = slot.id, at = getTimestampMs() }
    sendServerCommand(patient, L.MODULE, "asked", { by = player:getUsername(), slot = slot.id })
end

function commands.answer(player, args)
    local question = asked[player:getUsername()]
    if not question then return end
    asked[player:getUsername()] = nil
    if args.yes == true then change(player, "allow", nil, { by = question.by, slot = question.slot, till = now() + 1 }) end
    local doctor = getPlayerFromUsername(question.by)
    if not doctor then return end
    local cure = L.cureChance(player, L.slot(question.slot))
    sendServerCommand(doctor, L.MODULE, "answered", { by = player:getUsername(), slot = question.slot, yes = args.yes == true, cure = cure })
end

Events.OnEquipPrimary.Add(handsChanged)
Events.OnEquipSecondary.Add(handsChanged)
Events.OnCharacterDeath.Add(function(character)
    if instanceof(character, "IsoPlayer") then forget(character) end
end)
Events.EveryOneMinute.Add(function()
    for _, player in ipairs(S.players()) do
        S.tend(player)
        S.handsSoon(player)
    end
end)
Events.OnTick.Add(function()
    for player in pairs(handsDue) do
        handsDue[player] = nil
        S.freeHands(player)
    end
end)
Events.OnClientCommand.Add(function(module, command, player, args)
    if module == L.MODULE and commands[command] then commands[command](player, args) end
end)

return S
