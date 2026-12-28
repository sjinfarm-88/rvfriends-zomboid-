if isClient() then return end
require "RVFLimbs/Slots"
require "RVFLimbs_Server"

local L = RVFLimbs
local B = RVFBody
local S = L.Server

-- Forced by the game: a stitched foot limps steadily and shows as no wound; 50 is fully healed and stays.
local LIMP = 50
local AFTER_NO_MS, OPEN_MS = 10000, 60000
local BANDAGE_HOURS = 24
local LONGEST_JUMP = 3

local WORN_ON = {
    arm_l = { "HANDS_LEFT", "LEFT_WRIST", "LEFT_RING_FINGER", "LEFT_MIDDLE_FINGER", "FORE_ARM_LEFT" },
    arm_r = { "HANDS_RIGHT", "RIGHT_WRIST", "RIGHT_RING_FINGER", "RIGHT_MIDDLE_FINGER", "FORE_ARM_RIGHT" },
    leg_l = { "CALF_LEFT", "GAITER_LEFT", "ANKLE_HOLSTER" },
    leg_r = { "CALF_RIGHT", "GAITER_RIGHT", "ANKLE_HOLSTER" },
}
local WORN_ON_BOTH = {
    arm_l = { place = "HANDS", other = "arm_r" }, arm_r = { place = "HANDS", other = "arm_l" },
    leg_l = { place = "SHOES", other = "leg_r" }, leg_r = { place = "SHOES", other = "leg_l" },
}
local WORN_ON_JOINT = { arm_l = "ELBOW_LEFT", arm_r = "ELBOW_RIGHT", leg_l = "KNEE_LEFT", leg_r = "KNEE_RIGHT" }

local asked, handsDue, tended, questions = {}, {}, {}, 0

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

local function give(doctor, fullType, condition)
    local item = instanceItem(fullType)
    if not item then return end
    if condition then item:setConditionNoSound(condition) end
    doctor:getInventory():AddItem(item)
    if isServer() then sendAddItemToContainer(doctor:getInventory(), item) end
end

function S.isOnline(patient)
    for _, player in ipairs(S.players()) do
        if player == patient then return true end
    end
    return false
end

function S.canTreat(doctor, patient) return S.isOnline(patient) and L.inReach(doctor, patient) end

function S.strap(doctor, patient, slot, band, stick)
    local strap = { at = now(), held = {}, band = band:getFullType(), bandCondition = band:getCondition(),
        stick = stick:getFullType(), stickCondition = stick:getCondition() }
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
    give(doctor, strap.band, strap.bandCondition)
    give(doctor, strap.stick, strap.stickCondition)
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

-- Forced by the game: SetBitten with one argument sets the infection.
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

local function isBare(player, slotId)
    local record = B.Server.record(player)
    return record.gone and record.gone[slotId] and not (record.slots and record.slots[slotId])
end

local function takeOffWhatHung(player, slot)
    local gone = {}
    for _, name in ipairs(WORN_ON[slot.id]) do
        if ItemBodyLocation[name] then gone[ItemBodyLocation[name]] = true end
    end
    local joint = ItemBodyLocation[WORN_ON_JOINT[slot.id]]
    if joint and L.cutHigh(player, slot) then gone[joint] = true end
    local pair = WORN_ON_BOTH[slot.id]
    if isBare(player, pair.other) then gone[ItemBodyLocation[pair.place]] = true end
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

function S.cut(doctor, patient, slot, withAxe, began)
    began = began or { numb = L.numb(patient) }
    local plan, chance = L.cutPlan(doctor, patient, slot, withAxe), L.cureChance(patient, slot, began.biteAge)
    local parts = L.parts(patient, slot)
    local cured = chance ~= nil and ZombRand(100) < chance
    change(patient, "high", slot.id, plan.high or nil)
    if plan.high then parts.upper:RestoreToFullHealth() end
    parts.tip:RestoreToFullHealth()
    parts.lower:RestoreToFullHealth()
    if cured then S.cure(patient) end

    local wound = L.stumpPart(patient, slot)
    wound:generateDeepWound()
    wound:setAdditionalPain(began.numb and 40 or 80)
    local clean = B.findTools(doctor).sterile
    if ZombRand(100) < (clean and plan.dirt / 5 or plan.dirt) then wound:setInfectedWound(true) end
    local strap = L.strapped(patient, slot)
    if strap then
        strap.held = {}
        holdAll(patient, slot, strap)
    end

    local days = L.option("StumpDays", 10)
    change(patient, "stump", slot.id, days > 0 and days * 24 or nil)
    change(patient, "wound", slot.id, nil)
    change(patient, "allow", nil, nil)
    B.Server.setGone(patient, slot.id, true)
    B.Server.loseBlood(patient, plan.blood)
    if ZombRand(100) < L.faintChance(began.numb) then B.Server.blackout(patient, B.Server.record(patient), "a limb cut off") end
    addXp(doctor, Perks.Doctor, 25)
    if patient:getSquare() then addBloodSplat(patient:getSquare(), plan.strapped and 8 or 20) end
    takeOffWhatHung(patient, slot)
    S.handsSoon(patient)
    S.tend(patient)
    sendBody(patient)
    print("[RVFLimbs] " .. patient:getUsername() .. " lost " .. slot.id .. ", blood " .. plan.blood .. " ml, infection " .. (chance and (cured and "stopped" or "stays") or "none"))
end

local function hurt(part)
    return part:HasInjury() or part:IsInfected() or part:isInfectedWound() or part:getBleedingTime() > 0
end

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
    local pain, part = math.min(40, (now() - strap.at - 2) * 10), L.stumpPart(player, slot)
    if part:getAdditionalPain() >= pain then return false end
    part:setAdditionalPain(pain)
    return true
end

-- Forced by the game: a bandage on a deep wound counts as dirty after a few hours.
local function cleanBandage(state, slot, part)
    state.bandage = state.bandage or {}
    local seen, life = state.bandage[slot.id], part:getBandageLife()
    if not part:bandaged() or (part:getBandageType() or "Dirty"):find("Dirty") then
        seen = nil
    elseif not seen or life > seen.life then
        seen = { at = now() }
    end
    state.bandage[slot.id] = seen
    if not seen then return false end
    seen.life = life
    return life > 0 or now() - seen.at < BANDAGE_HOURS
end

-- Forced by the game: stitches taken out before 40 leave the wound open again.
local function closed(part)
    local stitches = part:getStitchTime()
    return not part:HasInjury() and part:getDeepWoundTime() <= 0 and (stitches <= 0 or stitches >= 40)
end

local function heal(player, slot, left, passed)
    local state, part = states()[player:getUsername()], L.stumpPart(player, slot)
    local pace = 0.4
    if cleanBandage(state, slot, part) or closed(part) then
        pace = 1
    elseif part:isInfectedWound() then
        pace = 0.25
    elseif part:bandaged() then
        pace = 0.6
    end
    local before = math.ceil(left / 24)
    left = left - pace * passed
    local healed = left <= 0
    state.stump[slot.id] = not healed and left or nil
    if healed then
        state.bandage[slot.id] = nil
        part:RestoreToFullHealth()
    end
    if math.ceil(left / 24) ~= before then tell(player:getUsername()) end
    return healed
end

local function noteWound(player, slot, passed)
    local old, new = (L.state(player).wound or {})[slot.id], L.wound(player, slot)
    if not old and not new then return end
    if new then
        -- Forced by the game: a player's infection stands still while they are offline, the world's clock doesn't.
        new.age = old and old.age and old.bitten == new.bitten and old.age + passed or now() - new.at
        new.at = now() - new.age
        if old then old.age = new.age end
    end
    if old and new and old.bitten == new.bitten and old.high == new.high and old.late == new.late and math.abs(old.at - new.at) < 0.02 then return end
    change(player, "wound", slot.id, new)
end

local function hoursSinceLastTend(player)
    local before = tended[player] or now()
    tended[player] = now()
    return math.max(0, math.min(LONGEST_JUMP, now() - before))
end

function S.tend(player)
    if player:isDead() then return forget(player) end
    local passed, record = hoursSinceLastTend(player), B.Server.record(player)
    if not record or record.dead then return end
    local changed, bite, numb = false, false, player:getPainEffect() > 0 or nil
    if numb ~= L.state(player).numb then change(player, "numb", nil, numb) end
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
            noteWound(player, slot, passed)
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
        if hours then changed = heal(player, slot, hours, passed) or changed end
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
    if needsBoth(first) and forceDropHeavyItems then forceDropHeavyItems(player) end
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
    sendServerCommand(player, L.MODULE, "hello", {})
end

local function online(username)
    for _, player in ipairs(S.players()) do
        if player:getUsername() == username then return player end
    end
end

local function mayAsk(before)
    if not before then return true end
    local passed = getTimestampMs() - before.at
    if before.saidNo then return passed >= AFTER_NO_MS end
    return before.answered or passed >= OPEN_MS
end

function commands.ask(player, args)
    local patient, slot = type(args.patient) == "number" and getPlayerByOnlineID(args.patient), L.slot(args.slot)
    if not patient or not slot or patient == player or L.cutProblem(player, patient, slot) then return end
    local username = patient:getUsername()
    if not L.inReach(player, patient) then return end
    if not mayAsk(asked[username]) then return sendServerCommand(player, L.MODULE, "busy", { to = player:getUsername(), by = username }) end
    questions = questions + 1
    asked[username] = { id = questions, by = player:getUsername(), slot = slot.id, at = getTimestampMs() }
    sendServerCommand(patient, L.MODULE, "asked", { id = questions, to = username, by = player:getUsername(), slot = slot.id })
end

function S.allow(patient, doctorName, slotId)
    change(patient, "allow", nil, { by = doctorName, slot = slotId, till = now() + 1 })
end

function commands.answer(player, args)
    local question = asked[player:getUsername()]
    if not question or player:isDead() or question.answered or args.id and args.id ~= question.id then return end
    question.answered, question.saidNo, question.at = true, args.yes ~= true, getTimestampMs()
    if args.yes == true then S.allow(player, question.by, question.slot) end
    local doctor = online(question.by)
    if not doctor then return end
    sendServerCommand(doctor, L.MODULE, "answered", { to = question.by, by = player:getUsername(), slot = question.slot, yes = args.yes == true })
end

Events.OnEquipPrimary.Add(handsChanged)
Events.OnEquipSecondary.Add(handsChanged)
Events.OnCharacterDeath.Add(function(character)
    if instanceof(character, "IsoPlayer") then forget(character) end
end)
Events.EveryOneMinute.Add(function()
    local before = tended
    tended = {}
    for _, player in ipairs(S.players()) do
        tended[player] = before[player]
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
    if module == L.MODULE and commands[command] then commands[command](player, args or {}) end
end)

return S
