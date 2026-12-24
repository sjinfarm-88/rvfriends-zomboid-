-- Losing a limb: strap, cut, blood, the bite's infection, the stump, one hand and one leg.
local GAME = dofile("tools/lua-tests/game.lua")
local same, check = GAME.same, GAME.check
local LUA = "mods/Body/RVFLimbs/42/media/lua/"

local NAMES = { "Hand_L", "Hand_R", "ForeArm_L", "ForeArm_R", "UpperArm_L", "UpperArm_R", "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R" }
BodyPartType, ItemTag, ItemBodyLocation, CharacterStat, Perks = {}, {}, { LEFT_WRIST = "wrist" }, { ZOMBIE_INFECTION = "zi", ZOMBIE_FEVER = "zf" }, { Doctor = "Doctor" }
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
field("biteTime", "getBiteTime")
field("health", "getHealth")
field("kind", "getType")
function Part:RestoreToFullHealth()
    self.infected, self.bite, self.fake, self.deep, self.bandage, self.festers = false, false, false, false, false, false
    self.life, self.bleed, self.pain, self.stitch, self.cutTime, self.scratchTime, self.biteTime, self.health = 0, 0, 0, 0, 0, 0, 0, 100
end
function Part:SetBitten(bitten, infected)
    assert(infected ~= nil, "SetBitten with one argument sets the infection")
    self.bite = bitten
end
function Part:HasInjury() return self.bite or self.deep or self.cutTime > 0 or self.scratchTime > 0 or self.biteTime > 0 end
function Part:generateDeepWound() self.deep, self.bleed = true, 15 end

local function item(type, tag, both)
    return { type = type, tag = tag, getFullType = function() return type end, isBroken = function() return false end,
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
    function bag:Remove(thing) for i, held in ipairs(p.items) do if held == thing then table.remove(p.items, i) return end end end
    function bag:getFirstTagEvalRecurse(tag, f) return find("tag", tag, f) end
    function bag:getFirstTypeEvalRecurse(type, f) return find("type", type, f) end
    function p:getInventory() return bag end
    function p:getBodyDamage() return body end
    function p:getUsername() return name end
    function p:isDead() return self.dead == true end
    function p:getHoursSurvived() return self.hours end
    function p:getPainEffect() return self.painkiller end
    function p:getPerkLevel() return self.doctor end
    function p:getStats() return { get = function(_, key) return p.stats[key] or 0 end, set = function(_, key, value) p.stats[key] = value end } end
    function p:isEquippedClothing(thing) return self.belted == thing end
    function p:removeFromHands() end
    function p:getSquare() return "square" end
    function p:getX() return 1 end
    function p:getY() return 1 end
    function p:DistToSquared() return self.far or 1 end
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
for _, name in ipairs({ "sendDamage", "syncPlayerStats", "sendEquip", "sendClothing", "sendAddItemToContainer", "sendRemoveItemFromContainer", "addXp", "addBloodSplat", "forceDropHeavyItems" }) do
    _G[name] = function() end
end
function isMultiplayer() return GAME.server end
function getPlayerByOnlineID(id) return GAME.players[id] end
function getPlayerFromUsername(name) for _, p in ipairs(GAME.players) do if p.name == name then return p end end end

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
local arm, leg = L.slot("arm_l"), L.slot("leg_r")
local saw, knife = item("saw"), item("knife")

local function fresh(...)
    GAME.players, records, GAME.modData, sent = {}, {}, {}, {}
    for i, name in ipairs({ ... }) do GAME.players[i] = newPlayer(name) end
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
local belt, stick = item("Base.Belt2"), item("Base.WoodenStick2")
me:getInventory():AddItem(belt)
me:getInventory():AddItem(stick)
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
minutes(me, 100)
same(part(me, arm, "lower").pain, 40, "after two hours it hurts, up to a limit")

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
same(#me.items, 2, "belt and stick come back")
same(L.cutProblem(me, me, L.slot("arm_r")), "UI_RVFLimbs_NeedHand", "nobody cuts off their last hand")
check(L.cutProblem(me, me, leg) == nil, "a leg can go with one hand")

local stump = part(me, arm, "lower")
stump.bleed, stump.bandage, stump.life = 0, true, 5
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
same(RVFLimbsCutAction:new(doc, me, "arm_l", saw, knife):problem(), "UI_RVFLimbs_NeedYes", "a friend needs a yes")
GAME.fire("OnClientCommand", "RVFLimbs", "answer", me, { yes = true })
check(not L.mayCut(doc, me, arm), "a yes nobody asked for counts for nothing")
me.far = 100
GAME.fire("OnClientCommand", "RVFLimbs", "ask", doc, { patient = 1, slot = "arm_l" })
same(#sent, 0, "nobody is asked from afar")
me.far = nil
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

GAME.server = false
local shown, queue, dialog = {}, {}, nil
local function menu() return { addOption = function(_, text) local line = { text = text }; shown[#shown + 1] = line; return line end, setVisible = function() end } end
function getText(key, ...) return table.concat({ key, ... }, " ") end
function getPlayerContextMenu() return menu() end
ISHealthPanel = { doBodyPartContextMenu = function() shown = {} end }
ISWorldObjectContextMenu = { addToolTip = function() return {} end }
ISInventoryPaneContextMenu = { transferIfNeeded = function(_, thing) queue[#queue + 1] = thing.type end }
ISTimedActionQueue = { add = function(thing) queue[#queue + 1] = thing.Type end }
JoypadState = { players = {} }
ISModalDialog = { new = function(_, _, _, _, _, text, _, _, answer)
    dialog = { text = text, answer = answer, initialise = function() end, addToUIManager = function() end }
    return dialog
end }
dofile(LUA .. "client/RVFLimbs_LosingUI.lua")
local function ids(p, slot)
    local out = {}
    for _, option in ipairs(L.limbOptions(p, p, slot)) do out[#out + 1] = option.id .. (option.run and "" or "?") end
    return table.concat(out, " ")
end
me = fresh("me")
me.getPlayerNum = function() return 0 end
local runs
me.setAllowRun = function(_, able) runs = able end
me.setAllowSprint = function() end
same(ids(me, "arm_l"), "", "a healthy limb and empty hands: nothing to offer")
bite(me, part(me, arm, "lower"), 0.5)
same(ids(me, "arm_l"), "strap? cut?", "a bitten arm without tools: both greyed out")
for _, thing in ipairs({ item("Base.Saw", "SAW"), item("Base.KitchenKnife", "SHARP_KNIFE"), item("Base.Axe", "CHOP_TREE"), item("Base.Belt2"), item("Base.WoodenStick2") }) do me:getInventory():AddItem(thing) end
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
GAME.fire("EveryOneMinute")
same(runs, nil, "two legs: running is left alone")
record(me).gone.leg_l = true
GAME.fire("EveryOneMinute")
same(runs, false, "one leg can't run")
record(me).slots.leg_l = { item = "RVFLimbs.ShellLeg_L" }
GAME.fire("EveryOneMinute")
same(runs, true, "a new leg can")
GAME.finish()
