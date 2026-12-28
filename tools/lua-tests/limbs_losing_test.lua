local GAME = dofile("tools/lua-tests/game.lua")
local same, check = GAME.same, GAME.check
local LUA = "mods/Body/RVFLimbs/42/media/lua/"

local NAMES = { "Hand_L", "Hand_R", "ForeArm_L", "ForeArm_R", "UpperArm_L", "UpperArm_R", "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R" }
BodyPartType, ItemTag, ItemBodyLocation, CharacterStat, Perks = {}, {}, { LEFT_WRIST = "wrist", CALF_LEFT = "calf", GAITER_LEFT = "gaiter", KNEE_LEFT = "knee", ELBOW_LEFT = "elbow", HANDS = "hands", SHOES = "shoes" }, { ZOMBIE_INFECTION = "zi", ZOMBIE_FEVER = "zf" }, { Doctor = "Doctor" }
for _, name in ipairs(NAMES) do BodyPartType[name] = name end
for _, name in ipairs({ "SAW", "SMALL_SAW", "METAL_SAW", "CRUDE_SAW", "SHARP_KNIFE", "MEAT_CLEAVER", "CHOP_TREE" }) do ItemTag[name] = name end

local Part = {}
Part.__index = Part
local function field(name, get, set)
    Part[get] = function(self) return self[name] end
    if set then Part[set] = function(self, value) self[name] = value end end
end
field("infected", "IsInfected", "SetInfected")
field("bite", "bitten")
field("scratch", "scratched")
field("fake", "IsFakeInfected", "SetFakeInfected")
field("deep", "deepWounded")
field("bandage", "bandaged")
field("life", "getBandageLife")
field("bleed", "getBleedingTime", "setBleedingTime")
field("pain", "getAdditionalPain", "setAdditionalPain")
field("stitch", "getStitchTime", "setStitchTime")
field("festers", "isInfectedWound", "setInfectedWound")
field("cutTime", "getCutTime")
field("scratchTime", "getScratchTime")
field("deepTime", "getDeepWoundTime")
field("sewn", "stitched")
field("bandageType", "getBandageType")
field("biteTime", "getBiteTime")
field("health", "getHealth")
field("kind", "getType")
function Part:RestoreToFullHealth()
    self.infected, self.bite, self.fake, self.deep, self.bandage, self.festers, self.scratch, self.sewn = false, false, false, false, false, false, false, false
    self.life, self.bleed, self.pain, self.stitch, self.cutTime, self.scratchTime, self.biteTime, self.deepTime, self.health = 0, 0, 0, 0, 0, 0, 0, 0, 100
end
function Part:SetBitten(bitten, infected)
    assert(infected ~= nil, "SetBitten with one argument sets the infection")
    self.bite = bitten
end
-- Forced by the game: BodyPart.java takes the flags away with a bandage and keeps the times, and HasInjury doesn't look at a deep wound's time.
function Part:HasInjury()
    return self.bite or self.deep or self.scratch or self.bleed > 0 and not self.bandage or self.cutTime > 0 or self.scratchTime > 0 or self.biteTime > 0
end
function Part:generateDeepWound() self.deep, self.deepTime, self.bleed, self.bandage, self.sewn = true, 17, 15, false, false end
function Part:setBandaged(on, life, _, type)
    self.bandage, self.life, self.bandageType = on, life, type
    if on then
        self.bite, self.scratch, self.deep, self.sewn = false, false, false, false
    else
        self.bite, self.scratch = self.bite or self.biteTime > 0, self.scratch or self.scratchTime > 0
        self.deep, self.sewn = self.deep or self.deepTime > 0, self.sewn or self.stitch > 0
    end
end
function Part:setWoundInfectionLevel(level) self.festers = level > 0 end
function Part:setStitched(on)
    if on then self.bleed, self.deep, self.deepTime = 0, false, 0 end
    self.sewn = on
end

local function item(type, tag, both)
    return { type = type, tag = tag, condition = 10, getCondition = function(self) return self.condition end,
        setConditionNoSound = function(self, value) self.condition = value end, getFullType = function() return type end, isBroken = function(self) return self.condition <= 0 end,
        isRequiresEquippedBothHands = function() return both == true end, getContainer = function(self) return self.container end,
        getBodyLocation = function(self) return self.location end }
end
function instanceItem(type) return item(type) end

local function newPlayer(name)
    local p = { name = name, class = "IsoPlayer", items = {}, worn = {}, parts = {}, stats = {}, painkiller = 0, hours = 100, doctor = 0 }
    for i, part in ipairs(NAMES) do p.parts[i] = setmetatable({ kind = part }, Part); p.parts[i]:RestoreToFullHealth() end
    local body = { infected = false, time = -1 }
    function body:getBodyPart(kind) for _, part in ipairs(p.parts) do if part.kind == kind then return part end end end
    function body:getBodyParts() return GAME.list(p.parts) end
    function body:isInfected() return self.infected end
    function body:setInfected(value) self.infected = value end
    function body:setIsFakeInfected() end
    function body:getInfectionTime() return self.time end
    function body:setInfectionTime(value) self.time = value end
    function body:setInfectionMortalityDuration() end
    p.body = body
    local bag = {}
    local function find(key, value, f) for _, held in ipairs(p.items) do if held[key] == value and f(held) then return held end end end
    function bag:AddItem(thing) thing.container = self; table.insert(p.items, thing) end
    function bag:Remove(thing) for i, held in ipairs(p.items) do if held == thing then table.remove(p.items, i); thing.container = nil return end end end
    function bag:getFirstTagEvalRecurse(tag, f) return find("tag", tag, f) end
    function bag:getFirstTypeEvalRecurse(type, f) return find("type", type, f) end
    function p:getInventory() return bag end
    function p:getBodyDamage() return body end
    function p:getBodyDamageRemote() return self.remote.body end
    function p:isLocalPlayer() for _, here in ipairs(GAME.here) do if here == self then return true end end return false end
    function p:getPlayerNum() for i, here in ipairs(GAME.here) do if here == self then return i - 1 end end return -1 end
    function p:getVehicle() return self.vehicle end
    function p:isDriving() return false end
    function p:setAllowRun(able) self.runs = able end
    function p:setAllowSprint() end
    function p:setHaloNote(text) self.note = text end
    function p:getUsername() return name end
    function p:getDescriptor() return { getForename = function() return name end } end
    function p:isDead() return self.dead == true end
    function p:getHoursSurvived() return self.hours end
    function p:getPainEffect() return self.painkiller end
    function p:getPerkLevel() return self.doctor end
    function p:getStats() return { get = function(_, key) return p.stats[key] or 0 end, set = function(_, key, value) p.stats[key] = value end } end
    function p:isEquippedClothing(thing) return self.belted == thing end
    function p:removeFromHands() end
    function p:getSquare() return "square" end
    function p:getX() return self.x or 1 end
    function p:getY() return 1 end
    function p:DistToSquared(other) return (self:getX() - other:getX()) ^ 2 end
    function p:isTimedActionInstant() return false end
    function p:getWornItems() local list = GAME.list(self.worn); list.getItemByIndex = list.get; return list end
    function p:removeWornItem(thing) for i, held in ipairs(self.worn) do if held == thing then table.remove(self.worn, i) return end end end
    function p:getModData() self.data = self.data or {}; return self.data end
    function p:getPrimaryHandItem() return self.first end
    function p:getSecondaryHandItem() return self.second end
    function p:setPrimaryHandItem(thing) self.first = thing; GAME.fire("OnEquipPrimary", self, thing) end
    function p:setSecondaryHandItem(thing) self.second = thing; GAME.fire("OnEquipSecondary", self, thing) end
    return p
end

local clock, luck, lost, fainted, sent = 1000, 0, 0, 0, {}
function instanceof(o, class) return o ~= nil and o.class == class end
function getGameTime() return { getWorldAgeHours = function() return clock end, getMinutesPerDay = function() return 60 end } end
function getTimestampMs() return clock * 3600000 end
function ZombRand() return luck end
function sendServerCommand(...) sent[#sent + 1] = { ... } end
for _, name in ipairs({ "sendDamage", "syncPlayerStats", "sendEquip", "sendClothing", "sendAddItemToContainer", "sendRemoveItemFromContainer", "addXp", "addBloodSplat" }) do
    _G[name] = function() end
end
function isMultiplayer() return GAME.server end
-- Forced by the game: this method takes an int; anything else is an error.
function getPlayerByOnlineID(id) return GAME.players[id + 0] end
GAME.here = {}
function getNumActivePlayers() return #GAME.here end
function getSpecificPlayer(i) return GAME.here[i + 1] end
function getPlayer() return GAME.here[1] end

local records, slots = {}, {}
local function record(p) records[p] = records[p] or { slots = {}, gone = {} }; return records[p] end
RVFBody = {
    registerSlot = function(id, def) slots[id] = def end,
    registerImplant = function() end,
    onSlotChange = function() end,
    findTools = function() return { sterile = false } end,
    limbStrength = function(r, cap, side)
        local id = (cap == "moving" and "leg_" or "arm_") .. side:lower()
        return r.gone[id] and (r.slots[id] and 1.1 or 0) or nil
    end,
    Server = {
        record = record,
        setGone = function(p, slot, value) record(p).gone[slot] = value end,
        loseBlood = function(_, ml) lost = ml end,
        blackout = function() fainted = fainted + 1 end,
    },
}

ISBaseTimedAction = {}
ISBaseTimedAction.__index = ISBaseTimedAction
function ISBaseTimedAction:derive(name) local c = setmetatable({ Type = name }, self); c.__index = c; return c end
function ISBaseTimedAction.new(class, character) return setmetatable({ character = character }, class) end
function ISBaseTimedAction:adjustMaxTime(time) return time end

ISHealthPanel = { DidPatientMove = function(doctor, patient, x) return doctor ~= patient and patient:getX() ~= x end }
local loaded = {}
function require(name)
    if not name:find("RVFLimbs") or loaded[name] then return end
    loaded[name] = true
    dofile(LUA .. (name:find("_") and "server/" or "shared/") .. name .. ".lua")
end
function getScriptManager() return { FindItem = function() return nil end } end

GAME.server = true
require("RVFLimbs/Slots")
require("RVFLimbs_Losing")
require("TimedActions/RVFLimbsActions")
require("RVFLimbs/Handwork")
local L, S = RVFLimbs, RVFLimbs.Server
S.dress = function() end
local arm, leg = L.slot("arm_l"), L.slot("leg_r")
local saw, knife, axe, belt, stick

local function hold(p, ...)
    for _, thing in ipairs({ ... }) do p:getInventory():AddItem(thing) end
end
local function fresh(...)
    GAME.players, records, GAME.modData, sent = {}, {}, {}, {}
    for i, name in ipairs({ ... }) do GAME.players[i] = newPlayer(name) end
    GAME.here = GAME.players
    saw, knife, axe = item("Base.Saw", "SAW"), item("Base.KitchenKnife", "SHARP_KNIFE"), item("Base.Axe", "CHOP_TREE")
    belt, stick = item("Base.Belt2"), item("Base.WoodenStick2")
    return GAME.players[1], GAME.players[2]
end
local function part(p, slot, which) return L.parts(p, slot)[which] end
local function bite(p, where, hoursAgo) where.bite, where.infected, p.body.infected, p.body.time = true, true, true, p.hours - hoursAgo end
local function minutes(p, n) for _ = 1, n do clock = clock + 1 / 60; S.tend(p) end end

for _, case in ipairs({ { 0, 95 }, { 0.25, 95 }, { 0.5, 85 }, { 1, 65 }, { 2, 48 }, { 3, 30 }, { 20, 5 } }) do
    same(L.cureByAge(case[1]), case[2], "cure " .. case[1] .. " hours after the bite")
end

local me = fresh("me")
same(L.cureChance(me, arm), nil, "no bite, no word about infection")
bite(me, part(me, arm, "lower"), 1)
same(L.cureChance(me, arm), 65, "a bite an hour old")
same(L.cureChance(me, leg), 0, "cutting the wrong limb never helps")
me.stats.zi = 30
same(L.cureChance(me, arm), 0, "too late once the fever has started")
me.stats.zi = 5
part(me, leg, "tip").infected = true
same(L.cureChance(me, arm), 0, "no help when another part is infected too")
part(me, leg, "tip").infected = false
SandboxVars = { RVFLimbs = { CutStopsInfection = false } }
same(L.cureChance(me, arm), 0, "the world's setting can switch it off")
SandboxVars = nil

me = fresh("me")
hold(me, belt, stick)
me.belted = belt
same(L.tools(me).band, nil, "a belt that holds up the trousers is not taken")
me.belted = nil
part(me, arm, "lower").bleed, part(me, arm, "lower").cutTime = 12, 10
check(RVFLimbsStrapAction:new(me, me, "arm_l", belt, stick):complete(), "the strap goes on")
same(#me.items, 0, "belt and stick are used")
same(part(me, arm, "lower").bleed, 0, "it stops the bleeding")
same(L.strapProblem(me, me, arm), "UI_RVFLimbs_StrappedAlready", "not twice")
part(me, arm, "tip").bleed = 6
minutes(me, 1)
same(part(me, arm, "tip").bleed, 0, "a new wound below it doesn't bleed either")
same(part(me, arm, "lower").pain, 0, "no pain at first")
clock = clock + 2
minutes(me, 59)
same(math.floor(part(me, arm, "lower").pain + 0.5), 10, "after two hours it starts to hurt")
minutes(me, 60 * 5)
same(part(me, arm, "lower").pain, 40, "up to a limit after six")
hold(me, saw, knife)

local plan = L.cutPlan(me, me, arm, false)
same(plan.blood, 600, "strapped arm: 0.6 of 5 liters")
same(plan.minutes, 30, "alone 30 minutes")
same(RVFLimbsCutAction:new(me, me, "arm_l", saw, knife):getDuration(), 75 * 50, "75 seconds with an hour a day")
luck = 64
check(not RVFLimbsCutAction:new(me, me, "arm_l", saw):complete(), "a saw alone does nothing")
bite(me, part(me, arm, "lower"), 1)
check(RVFLimbsCutAction:new(me, me, "arm_l", saw, knife):complete(), "the cut")
check(record(me).gone.arm_l, "the arm is lost")
same(lost, 600, "with the blood that was shown")
check(not me.body.infected and me.body.time == -1, "a lucky cut stops the infection")
check(part(me, arm, "lower").deep and part(me, arm, "lower").bleed == 0, "a deep wound that the strap keeps from bleeding")
check(not part(me, arm, "lower").bite and not part(me, arm, "lower").infected, "the bite went with the arm")
same(slots.arm_l.notYet(nil, me), "UI_RVFLimbs_StumpHealing", "no new arm yet")
same(L.cutProblem(me, me, arm), "UI_RVFLimbs_NotFlesh", "it can't be cut twice")
check(RVFLimbsUnstrapAction:new(me, me, "arm_l"):complete(), "the strap comes off")
same(part(me, arm, "lower").bleed, 15, "and the open wound bleeds")
same(#me.items, 4, "belt and stick come back")
same(L.cutProblem(me, me, L.slot("arm_r")), "UI_RVFLimbs_NeedHand", "nobody cuts off their last hand")
check(L.cutProblem(me, me, leg) == nil, "a leg can go with one hand")

local stump = part(me, arm, "lower")
stump:setBandaged(true, 5, false, "Base.Bandage")
minutes(me, 60 * 24 * 9)
check(L.healing(me, arm) ~= nil, "nine days with a clean bandage: not healed")
minutes(me, 60 * 24 + 1)
same(L.healing(me, arm), nil, "ten days: healed")
check(not stump:HasInjury(), "and the wound is closed")
same(slots.arm_l.notYet(nil, me), nil, "a new arm can be fitted")

me = fresh("me")
bite(me, part(me, arm, "upper"), 1)
luck = 65
same(L.cutPlan(me, me, arm, true).blood, 3087, "no strap, an axe and a bite above the elbow cost most of the blood")
S.cut(me, me, arm, true)
check(me.body.infected, "an unlucky cut leaves the infection")
check(L.cutHigh(me, arm) and part(me, arm, "upper").deep and not part(me, arm, "lower").deep, "the stump ends above the elbow")
same(L.cureChance(me, leg), 0, "a second cut is no second chance")
minutes(me, 60)
check(me.body.infected, "and it doesn't leave by itself")
check(math.abs(L.healing(me, arm) - (240 - 0.4 * 61 / 60)) < 0.01, "an open stump heals slowly")

me = fresh("me")
record(me).gone.leg_r = true
minutes(me, 1)
local foot = part(me, leg, "tip")
same(foot.stitch, 50, "one leg limps")
check(not foot:HasInjury(), "without showing a wound")
bite(me, foot, 0)
minutes(me, 1)
check(not me.body.infected and not foot.bite, "a bite in the missing foot is no bite")
same(foot.stitch, 50, "and the limp stays")
record(me).slots.leg_r = { item = "RVFLimbs.ShellLeg_R" }
minutes(me, 1)
same(foot.stitch, 0, "with a new leg the limp is gone")
bite(me, part(me, leg, "lower"), 0)
bite(me, part(me, leg, "upper"), 0)
minutes(me, 1)
check(me.body.infected, "a bite in the own thigh above it stays a bite")
check(L.cutHigh(me, leg), "a whole leg leaves a high stump when it comes out")
record(me).slots.leg_r = nil
part(me, leg, "lower").bleed = 5
minutes(me, 1)
same(part(me, leg, "lower").bleed, 0, "a shin that is gone can't bleed")
record(me).gone.leg_r = nil
minutes(me, 1)
check(not L.cutHigh(me, leg), "a whole body has no stump")
record(me).gone.leg_r, record(me).slots.leg_r = true, { item = "RVFLimbs.PegLeg_R" }
minutes(me, 1)
check(not L.cutHigh(me, leg), "a peg leg leaves the knee")

me = fresh("me")
record(me).gone.arm_r = true
same(L.handworkPace(me), 1.5, "handwork takes half as long again")
same(ISBaseTimedAction.adjustMaxTime({ character = me }, 100), 150, "in every action")
same(ISBaseTimedAction.adjustMaxTime({ character = me }, -1), -1, "but endless ones stay endless")
local pistol, torch, plank = item("pistol"), item("torch"), item("plank", nil, true)
me:setPrimaryHandItem(pistol)
me:setSecondaryHandItem(torch)
GAME.fire("OnTick")
check(me.first == pistol and me.second == nil, "one hand holds one thing")
me:setPrimaryHandItem(plank)
me:setSecondaryHandItem(plank)
GAME.fire("OnTick")
check(me.first == nil and me.second == nil, "nothing that needs both hands")

me = fresh("me")
me.worn = { item("watch") }
me.worn[1].location = "wrist"
S.cut(me, me, arm, false)
same(#me.worn, 0, "the watch comes off with the arm")

local doc
me, doc = fresh("me", "doc")
hold(doc, saw, knife)
same(RVFLimbsCutAction:new(doc, me, "arm_l", saw, knife):problem(), "UI_RVFLimbs_NeedYes", "a friend needs a yes")
GAME.fire("OnClientCommand", "RVFLimbs", "answer", me, { yes = true })
check(not L.mayCut(doc, me, arm), "a yes nobody asked for counts for nothing")
me.x = 100
GAME.fire("OnClientCommand", "RVFLimbs", "ask", doc, { patient = 1, slot = "arm_l" })
same(#sent, 0, "nobody is asked from afar")
me.x = 1
GAME.fire("OnClientCommand", "RVFLimbs", "ask", doc, { patient = 1, slot = "arm_l" })
same(sent[#sent][3], "asked", "the patient is asked")
GAME.fire("OnClientCommand", "RVFLimbs", "answer", me, { yes = true })
check(L.mayCut(doc, me, arm) and not L.mayCut(doc, me, leg), "yes is for this limb only")
clock = clock + 1.1
check(not L.mayCut(doc, me, arm), "and for an hour")
same(L.cutPlan(doc, me, arm, false).minutes, 12, "a friend needs 12 minutes")

local action = RVFLimbsCutAction:new(me, me, "arm_l", saw, knife)
action:serverStart()
clock = clock + 0.01
action:serverStop()
check(part(me, arm, "lower").deep and not record(me).gone.arm_l, "stopping halfway leaves the arm and a deep wound")
bite(me, part(me, arm, "upper"), 1)
S.botch(me, arm)
check(part(me, arm, "upper").deep, "above the elbow when the bite is there")

S.strap(me, me, arm, belt, stick)
GAME.fire("OnCharacterDeath", me)
same(L.strapped(me, arm), nil, "death ends it all")

-- Forced by the game: BodyPart.java 266-470 counts wounds, a bandage's life and festering this way.
local STEP = 10
local function live(stump, dayMinutes, m)
    local units = 2 * dayMinutes * STEP
    local mayFester = stump.stitch > 0 and (stump.festers or m % 60 == 0)
    stump.festers = stump.deepTime > 0 or mayFester
    if stump.deepTime > 0 then
        if stump.bandage then stump.life = math.max(0, stump.life - 3e-4 * units) end
        stump.deepTime = stump.deepTime - (stump.bandage and 2e-5 or 2e-6) * units
        if stump.deepTime < 0 then stump.deep, stump.deepTime = false, 0 end
        if not stump.bandage then stump.deepTime = math.max(3, stump.deepTime) end
    end
end
-- Forced by the game: ISHealthPanel.lua BaseHandler:isInjured offers a bandage for a wound or stitches only.
local function bandage(stump, type)
    if stump.bandage then stump:setBandaged(false, 0) end
    if stump:HasInjury() or stump:stitched() then stump:setBandaged(true, type == "Base.Bandage" and 4.5 or 0, false, type) end
end
local function healingDays(dayMinutes, care)
    local p = fresh("me")
    S.strap(p, p, arm, belt, stick)
    S.cut(p, p, arm, false)
    local stump, m = part(p, arm, "lower"), 0
    while L.healing(p, arm) and m < 60 * 24 * 60 do
        care(stump, m)
        live(stump, dayMinutes, m)
        clock = clock + STEP / 60
        S.tend(p)
        m = m + STEP
    end
    return m / 1440
end
local function daily(type) return function(stump, m) if m % 1440 == 0 then bandage(stump, type) end end end
local function once(stump, m) if m == 0 then bandage(stump, "Base.Bandage") end end
for _, day in ipairs({ 60, 90, 120 }) do
    local days = healingDays(day, daily("Base.Bandage"))
    check(days >= 9.99 and days <= 11, "a fresh bandage every day heals in ten days, " .. day .. " minutes a day: " .. days)
    local dirty, lazy, none = healingDays(day, daily("Base.BandageDirty")), healingDays(day, once), healingDays(day, function() end)
    check(dirty > 11 and lazy > 11 and none > dirty and none > lazy, string.format("dirty %.1f, never changed %.1f and none %.1f are slower", dirty, lazy, none))
end
local function paceOf(change)
    local p = fresh("me")
    S.cut(p, p, arm, false)
    local stump = part(p, arm, "lower")
    stump.bleed = 0
    change(stump)
    local before = L.healing(p, arm)
    minutes(p, 600)
    return math.floor((before - L.healing(p, arm)) * 10 + 0.5) / 100
end
same(paceOf(function(s) s:setBandaged(true, 0, false, "Base.BandageDirty") end), 0.6, "a dirty bandage")
same(paceOf(function() end), 0.4, "no bandage")
same(paceOf(function(s) s.festers = true end), 0.25, "festering and open")
same(paceOf(function(s) s.festers = true; s:setBandaged(true, 0, false, "Base.Bandage") end), 1, "festering under a bandage that was clean an hour ago")
same(paceOf(function(s) s.deepTime = 0; s:setBandaged(true, 0, false, "Base.BandageDirty") end), 1, "a closed wound needs no more care")
same(paceOf(function(s) s:setStitched(true); s.stitch = 20 end), 0.4, "fresh stitches do")
same(paceOf(function(s) s:setBandaged(true, 4, false, "Base.Bandage"); minutes(GAME.players[1], 1); s:setBandaged(true, 0, false, "Base.BandageDirty") end), 0.6, "a dirty bandage over a clean one is dirty at once")
me = fresh("me")
S.cut(me, me, arm, false)
part(me, arm, "lower"):RestoreToFullHealth()
minutes(me, 1)
same(part(me, arm, "lower").stitch, 0, "a closed stump gets no stitches that could be taken out for experience")
local packets, sendDamageBefore = 0, sendDamage
function sendDamage() packets = packets + 1 end
part(me, arm, "tip").health = 90
minutes(me, 10)
same(packets, 0, "nothing is sent every minute for a hand that is gone")
sendDamage = sendDamageBefore

me = fresh("me")
S.cut(me, me, arm, false)
local left = L.healing(me, arm)
for _ = 1, 8 do clock = clock + 1; S.tend(me) end
check(math.abs(left - L.healing(me, arm) - 3.2) < 0.01, "eight hours of sleep in eight jumps heal eight hours")
left = L.healing(me, arm)
clock = clock + 100
S.tend(me)
check(math.abs(left - L.healing(me, arm) - 1.2) < 0.01, "one jump counts three hours at most")
left = L.healing(me, arm)
GAME.players = {}
clock = clock + 2
GAME.fire("EveryOneMinute")
GAME.players = { me }
GAME.fire("EveryOneMinute")
same(L.healing(me, arm), left, "time offline heals nothing")

me = fresh("me")
hold(me, belt, stick)
belt.condition, stick.condition = 2, 1
RVFLimbsStrapAction:new(me, me, "arm_l", belt, stick):complete()
RVFLimbsUnstrapAction:new(me, me, "arm_l"):complete()
same(me.items[1].condition .. " " .. me.items[2].condition, "2 1", "belt and stick come back as worn as they were")
GAME.modData.RVFLimbs.me.strap.arm_l = { at = clock, band = "Base.Belt2", stick = "Base.WoodenStick2", held = {} }
check(RVFLimbsUnstrapAction:new(me, me, "arm_l"):complete() and #me.items == 4, "a strap from an older save comes off too")

local function oddsAfter(delay, restart)
    me = fresh("me")
    hold(me, saw, knife)
    bite(me, part(me, arm, "lower"), 0.2)
    minutes(me, 1)
    local shown, cut = L.cutPlan(me, me, arm, false).cure, RVFLimbsCutAction:new(me, me, "arm_l", saw, knife)
    cut:serverStart()
    clock, me.hours = clock + delay, me.hours + delay
    if restart then cut:serverStart() end
    luck = shown - 1
    cut:complete()
    luck = 0
    return shown, not me.body.infected
end
local shownOdds, stopped = oddsAfter(1)
check(shownOdds == 95 and stopped, "the odds are those of the moment the sawing starts")
shownOdds, stopped = oddsAfter(1, true)
check(not stopped, "a cut that starts again starts afresh")
local function line(p, slot) return L.cutPlan(p, p, slot, false).cure end
local function scratched(infected, where)
    me = fresh("me")
    local wound = part(me, arm, where)
    wound.scratch, wound.scratchTime = true, 10
    if infected then wound.infected, me.body.infected, me.body.time = true, true, me.hours end
    minutes(me, 1)
    clock, me.hours = clock + 1, me.hours + 1
    local first = L.cutPlan(me, me, arm, false)
    return tostring(line(me, arm)) .. " " .. tostring(line(me, leg)) .. " " .. tostring(first.high)
end
for _, where in ipairs({ "lower", "upper" }) do
    same(scratched(true, where), scratched(false, where), "nothing tells an infected scratch from another: " .. where)
end
same(line(me, leg), nil, "a limb without a wound has no line")
me = fresh("me")
bite(me, part(me, arm, "lower"), 0)
bite(me, part(me, leg, "lower"), 0)
same(line(me, arm), 0, "bitten in two limbs: no help")
part(me, leg, "lower"):RestoreToFullHealth()
part(me, arm, "lower").biteTime = 60
part(me, arm, "lower"):setBandaged(true, 4)
same(line(me, arm), 95, "a bandage doesn't hide a bite")
SandboxVars = { RVFLimbs = { StumpDays = 0 } }
S.cut(me, me, arm, false)
SandboxVars = nil
check(part(me, arm, "lower").deep and not L.healing(me, arm), "StumpDays 0: a wound but no waiting")

local function biteAfterScratch(infected)
    me = fresh("me")
    local wound = part(me, leg, "lower")
    wound.scratch, wound.scratchTime = true, 10
    if infected then wound.infected, me.body.infected, me.body.time = true, true, me.hours end
    minutes(me, 1)
    clock, me.hours = clock + 5, me.hours + 5
    local bitten = part(me, arm, "lower")
    bitten.bite, bitten.infected = true, true
    if not infected then me.body.infected, me.body.time = true, me.hours end
    minutes(me, 1)
    return line(me, arm)
end
same(biteAfterScratch(true) .. " " .. biteAfterScratch(false), "95 95", "a new bite doesn't tell that an old scratch was infected")
me = fresh("me")
hold(me, saw, knife)
me.painkiller, luck, fainted = 1, 20, 0
local cut = RVFLimbsCutAction:new(me, me, "arm_l", saw, knife)
cut:serverStart()
me.painkiller = 0
cut:complete()
same(fainted, 0, "a painkiller that runs out during the cut still counts")
luck = 0
local oldTime = getGameTime
function getGameTime() return { getWorldAgeHours = function() return clock end, getMinutesPerDay = function() return 120 end } end
same(L.cutPlan(fresh("me"), GAME.players[1], arm, false).minutes, 15, "75 seconds are 15 minutes of a two hour day, and the question says so")
getGameTime = oldTime

me = fresh("me")
record(me).gone.leg_l, record(me).gone.arm_l = true, true
local function wear(...)
    me.worn = {}
    for i, place in ipairs({ ... }) do me.worn[i] = item(place); me.worn[i].location = place end
    S.tend(me)
    return #me.worn
end
same(wear("gaiter", "knee", "elbow"), 2, "a gaiter comes off, knee and elbow stay below them")
GAME.modData.RVFLimbs.me = { high = { leg_l = true, arm_l = true } }
same(wear("knee", "elbow"), 0, "a high cut takes them")

me = fresh("me")
record(me).gone.arm_l, record(me).gone.leg_r = true, true
same(wear("hands", "shoes"), 2, "with one hand and one foot left the gloves and shoes stay on them")
record(me).gone.arm_r = true
same(wear("hands", "shoes"), 1, "with both hands lost the gloves come off, the shoes stay")
record(me).gone.leg_l = true
same(wear("hands", "shoes"), 0, "with both feet lost the shoes come off too")
record(me).slots.arm_l, record(me).slots.leg_r = { item = "RVFLimbs.HookArm_L" }, { item = "RVFLimbs.PegLeg_R" }
same(wear("hands", "shoes"), 2, "a fitted arm or leg holds them again")

me, doc = fresh("me", "doc")
hold(doc, saw, knife, belt, stick)
local function command(player, name, args) GAME.fire("OnClientCommand", "RVFLimbs", name, player, args) end
local function lastTo(player, name)
    for i = #sent, 1, -1 do if sent[i][1] == player and sent[i][3] == name then return sent[i][4] end end
end
local function consent(slot)
    clock = clock + 1
    command(doc, "ask", { patient = 1, slot = slot })
    command(me, "answer", { id = lastTo(me, "asked").id, yes = true })
end
command(doc, "ask", { patient = 1, slot = "arm_l" })
me.dead = true
command(me, "answer", { yes = true })
me.dead = nil
check(not L.mayCut(doc, me, arm), "the dead allow nothing")
command(me, "answer", { yes = false })
consent("arm_l")
check(lastTo(doc, "answered") and lastTo(doc, "answered").yes, "the doctor hears the answer")
command(doc, "ask", { patient = 1, slot = "arm_l" })
local first = lastTo(me, "asked").id
clock = clock + 11 / 3600
command(doc, "ask", { patient = 1, slot = "leg_r" })
same(lastTo(me, "asked").id, first, "an open question isn't replaced")
clock = clock + 60 / 3600
command(doc, "ask", { patient = 1, slot = "leg_r" })
command(me, "answer", { id = first, yes = true })
check(not L.mayCut(doc, me, leg), "but after a minute, and the old answer doesn't count for the new one")
command(me, "answer", { id = lastTo(me, "asked").id, yes = false })
local questions = #sent
command(doc, "ask", { patient = 1, slot = "leg_r" })
check(#sent == questions + 1 and lastTo(doc, "busy"), "a no holds for ten seconds, and the doctor hears it")
for _, args in ipairs({ {}, { patient = "me", slot = "arm_l" }, { patient = 1 }, { patient = 1, slot = {} } }) do
    check(pcall(command, doc, "ask", args), "an odd question is no error")
end
check(pcall(command, doc, "ask") and pcall(command, doc, "answer"), "nor is an empty one")
check(RVFLimbsCutAction:new(doc, nil, "arm_l") == nil and RVFLimbsCutAction:new(doc, me, "head") == nil and RVFLimbsStrapAction:new("doc", me, "arm_l") == nil, "odd actions are refused")

local function tie(band, wood) return RVFLimbsStrapAction:new(doc, me, "arm_l", band, wood):complete() end
check(not tie(item("Base.Belt2"), stick), "not with a belt nobody holds")
check(not tie(saw, saw), "not with a saw")
stick.condition = 0
check(not tie(belt, stick), "not with a broken stick")
stick.condition = 10
me.x = 4
check(not tie(belt, stick) and not RVFLimbsStrapAction:new(doc, me, "arm_l", belt, stick):isValid(), "not from three squares away")
me.x = 3
check(tie(belt, stick), "two squares are fine, as on the game's health page")
me.x = 4
check(not RVFLimbsUnstrapAction:new(doc, me, "arm_l"):complete(), "nor does a strap come off from afar")
me.x = 1
consent("arm_l")
local left = RVFLimbsCutAction:new(doc, me, "arm_l", saw, knife)
left:serverStart()
clock = clock + 0.01
GAME.players = { doc }
left:serverStop()
check(not part(me, arm, "lower").deep, "no slip of the saw on somebody who left the server")
check(not RVFLimbsCutAction:new(doc, me, "arm_l", saw, knife):complete() and not record(me).gone.arm_l, "no cut on somebody who left the server")
check(not RVFLimbsUnstrapAction:new(doc, me, "arm_l"):complete(), "and no loosening")
GAME.players = { me, doc }
check(RVFLimbsCutAction:new(doc, me, "arm_l", saw, knife):complete(), "back again: the yes still counts")

GAME.server = false
local shown, queue, dialog = {}, {}, nil
local function menu() return { addOption = function(_, text) local line = { text = text }; shown[#shown + 1] = line; return line end, setVisible = function() end } end
function getText(key, ...) return table.concat({ key, ... }, " ") end
function getPlayerContextMenu() return menu() end
ISHealthPanel.doBodyPartContextMenu = function() shown = {} end
ISWorldObjectContextMenu = { addToolTip = function() return {} end }
ISInventoryPaneContextMenu = { transferIfNeeded = function(_, thing) queue[#queue + 1] = thing.type end }
ISTimedActionQueue = { add = function(thing) queue[#queue + 1] = thing.Type end }
JoypadState = { players = {} }
ISModalDialog = { new = function(_, _, _, _, _, text, _, _, answer, player)
    dialog = { text = text, answer = answer, player = player, initialise = function() end, addToUIManager = function() end }
    return dialog
end }
dofile(LUA .. "client/RVFLimbs_LosingUI.lua")
local function ids(p, slot)
    local out = {}
    for _, option in ipairs(L.limbOptions(p, p, slot)) do out[#out + 1] = option.id .. (option.run and "" or "?") end
    return table.concat(out, " ")
end
me = fresh("me")
same(ids(me, "arm_l"), "", "a healthy limb and empty hands: nothing to offer")
bite(me, part(me, arm, "lower"), 0.5)
same(ids(me, "arm_l"), "strap? cut?", "a bitten arm without tools: both greyed out")
hold(me, saw, knife, axe, belt, stick)
same(ids(me, "arm_l"), "strap cut cutAxe", "with tools all of them")
same(ids(me, "leg_l"), "strap cut cutAxe", "with a saw and a knife a healthy leg as well")
ISHealthPanel.doBodyPartContextMenu({ character = me }, part(me, arm, "tip"), 0, 0)
same(#shown, 3, "the health page shows them on the hand too")
check(not shown[1].notAvailable and shown[2].toolTip.description:find("UI_RVFLimbs_Cure 85", 1, true), "with the odds of the infection")
L.limbOptions(me, me, "arm_l")[2].run()
check(dialog.text:find("UI_RVFLimbs_NoStrap", 1, true), "the question warns of a cut without a strap")
dialog.answer(nil, { internal = "NO" })
same(#queue, 0, "no means no")
dialog.answer(nil, { internal = "YES" })
same(table.concat(queue, " "), "Base.Saw Base.KitchenKnife RVFLimbsCutAction", "yes fetches the tools and cuts")
local partner
me, partner = fresh("me", "partner")
hold(partner, saw, knife)
local asking = L.limbOptions(partner, me, "arm_l")[2]
same(asking.id, "ask", "a partner on the same screen has to ask as well")
asking.run()
same(dialog.player, 0, "on the half of the one who loses the arm")
dialog.answer(nil, { internal = "YES" })
check(L.mayCut(partner, me, arm) and not L.mayCut(partner, me, leg), "and may then cut that limb")
me = fresh("me")
hold(me, saw, knife)
GAME.fire("EveryOneMinute")
same(me.runs, nil, "two legs: running is left alone")
record(me).gone.leg_l = true
GAME.fire("EveryOneMinute")
same(me.runs, false, "one leg can't run")
record(me).slots.leg_l = { item = "RVFLimbs.ShellLeg_L" }
GAME.fire("EveryOneMinute")
same(me.runs, true, "a new leg can")

local pad = {}
local menuShown
local openedMenu = { addOption = function() return {} end, setVisible = function(_, on) menuShown = on end }
function getPlayerContextMenu() return openedMenu end
function updateJoypadFocus(joypad) joypad.told = joypad.focus end
JoypadState.players[1] = pad
menuShown = false
ISHealthPanel.doBodyPartContextMenu({ character = me, blockingMessage = "too far" }, part(me, arm, "tip"), 0, 0)
check(not menuShown and not pad.focus, "a menu the game hides stays hidden")
ISHealthPanel.doBodyPartContextMenu({ character = me }, part(me, arm, "tip"), 0, 0)
check(menuShown and pad.told == openedMenu, "the controller steers the menu")
JoypadState.players = {}

local second
me, doc = fresh("me", "doc")
second = newPlayer("second")
GAME.players[3], GAME.here = second, { doc, second }
me.remote = newPlayer("me")
RVFBody.Client = { get = record }
GAME.client = true
local up, ingame = {}, false
function sendClientCommand(player, _, name, args)
    if ingame then up[#up + 1] = { player = player, name = name, args = args } end
end
dofile(LUA .. "client/RVFLimbs_LosingUI.lua")
local function told(name, args) GAME.fire("OnServerCommand", "RVFLimbs", name, args) end
local function tick() clock = clock + 5 / 3600; GAME.fire("OnTick") end
tick()
ingame = true
tick()
tick()
same(#up, 2, "a client asks for the states until it is answered")
told("hello")
tick()
same(#up, 2, "and stops then")
hold(doc, saw, knife, belt, stick)
local shoulder = me.remote.body:getBodyPart("UpperArm_L")
bite(me.remote, shoulder, 0)
shoulder.bleed = 10
same(#L.limbOptions(doc, me, "arm_l"), 2, "a friend sees the wounds of the patient")
check(L.cutText(doc, me, arm, false):find("AskArmHigh", 1, true), "and where the cut will go")
me.remote = newPlayer("me")
told("state", { username = "me", state = { numb = true, wound = { arm_l = { at = clock - 1, bitten = true, high = true, late = false } } } })
local text = L.cutText(doc, me, arm, false)
check(text:find("AskArmHigh", 1, true) and text:find("Blood 2.5", 1, true) and text:find("Cure 65", 1, true) and text:find("Faint 8", 1, true), "also without the health page open, as the server counts")
told("asked", { id = 7, to = "second", by = "me", slot = "arm_l" })
same(dialog.player, 1, "a question opens on the half of the screen of the one who is asked")
dialog.answer(nil, { internal = "YES" })
local answer = up[#up]
check(answer.player == second and answer.name == "answer" and answer.args.id == 7 and answer.args.yes, "and the answer names the question")
told("answered", { to = "doc", by = "me", slot = "arm_l", yes = true })
check(doc.note:find("SaysYes", 1, true), "the doctor reads the answer")
local tying = RVFLimbsStrapAction:new(doc, me, "arm_l", nil, nil)
check(tying:isValid(), "tying off may start")
tying:serverStart()
told("state", { username = "me", state = { strap = { arm_l = { at = clock } } } })
check(tying:isValid() and not RVFLimbsStrapAction:new(doc, me, "arm_l", nil, nil):isValid(), "the server's result doesn't stop the action that made it, or the queue would be emptied")
GAME.client = false
GAME.finish()
