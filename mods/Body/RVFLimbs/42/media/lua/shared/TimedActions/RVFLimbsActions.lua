require "TimedActions/ISBaseTimedAction"
require "RVFLimbs/Losing"

local L = RVFLimbs

local Work = {}

-- The game starts and rebuilds an action by its global name and the names of new's arguments.
local function define(name)
    local class = ISBaseTimedAction:derive(name)
    for key, method in pairs(Work) do class[key] = method end
    return class
end

local function begin(class, character, patient, slotId)
    local o = ISBaseTimedAction.new(class, character)
    o.patient = patient
    o.slotId = slotId
    o.slot = L.slot(slotId)
    o.part = L.parts(patient, o.slot).lower
    o.patientX, o.patientY = patient:getX(), patient:getY()
    return o
end

local function holds(character, item)
    if not item then return true end
    local inventory = character:getInventory()
    if isClient() then return inventory:containsID(item:getID()) end
    return inventory:contains(item)
end

function Work:isValid()
    if ISHealthPanel.DidPatientMove(self.character, self.patient, self.patientX, self.patientY) then return false end
    for _, name in ipairs(self.needs) do
        if not holds(self.character, self[name]) then return false end
    end
    return not self:problem()
end

function Work:problem() return nil end

function Work:waitToStart()
    if self.character == self.patient or self.character:isSeatedInVehicle() then return false end
    self.character:faceThisObject(self.patient)
    return self.character:shouldBeTurning()
end

function Work:start()
    if self.character ~= self.patient then
        self:setActionAnim("Loot")
        self.character:SetVariable("LootPosition", "Mid")
    elseif self.sawing and self.slot.kind == "Arm" then
        self:setActionAnim("SawSmallItemMetal")
    else
        self:setActionAnim(CharacterActionAnims.Bandage)
        self:setAnimVariable("BandageType", ISHealthPanel.getBandageType(self.part))
    end
    self:setOverrideHandModels(self.sawing, nil)
    self.startedAt = getTimestampMs()
    self.noise = self.character:playSound(self.soundName)
end

function Work:serverStart() self.startedAt = getTimestampMs() end

function Work:update()
    if self.character ~= self.patient then self.character:faceThisObject(self.patient) end
    ISHealthPanel.setBodyPartActionForPlayer(self.patient, self.part, self, getText(self.label), { rvflimbs = true })
    self.character:setMetabolicTarget(self.sawing and Metabolics.UsingTools or Metabolics.LightDomestic)
end

function Work:quiet()
    if self.noise and self.character:getEmitter():isPlaying(self.noise) then self.character:stopOrTriggerSound(self.noise) end
    ISHealthPanel.setBodyPartActionForPlayer(self.patient, self.part, nil, nil, nil)
end

function Work:broken() end

function Work:stop()
    self:quiet()
    if not isClient() then self:broken() end
    ISBaseTimedAction.stop(self)
end

function Work:serverStop() self:broken() end

function Work:perform()
    self:quiet()
    ISBaseTimedAction.perform(self)
end

RVFLimbsStrapAction = define("RVFLimbsStrapAction")
RVFLimbsStrapAction.needs = { "band", "stick" }
RVFLimbsStrapAction.label = "UI_RVFLimbs_Strapping"
RVFLimbsStrapAction.soundName = "FirstAidApplyBandage"

function RVFLimbsStrapAction:problem() return L.strapProblem(self.character, self.patient, self.slot) end
function RVFLimbsStrapAction:getDuration() return self.character:isTimedActionInstant() and 1 or 200 end

function RVFLimbsStrapAction:complete()
    if self:problem() or not self.band or not self.stick then return false end
    L.Server.strap(self.character, self.patient, self.slot, self.band, self.stick)
    return true
end

function RVFLimbsStrapAction:new(character, patient, slotId, band, stick)
    local o = begin(self, character, patient, slotId)
    o.band, o.stick = band, stick
    o.maxTime = o:getDuration()
    return o
end

RVFLimbsUnstrapAction = define("RVFLimbsUnstrapAction")
RVFLimbsUnstrapAction.needs = {}
RVFLimbsUnstrapAction.label = "UI_RVFLimbs_Unstrapping"
RVFLimbsUnstrapAction.soundName = "FirstAidApplyBandage"

function RVFLimbsUnstrapAction:problem() return not L.strapped(self.patient, self.slot) end
function RVFLimbsUnstrapAction:getDuration() return self.character:isTimedActionInstant() and 1 or 100 end

function RVFLimbsUnstrapAction:complete()
    if self:problem() then return false end
    L.Server.unstrap(self.character, self.patient, self.slot)
    return true
end

function RVFLimbsUnstrapAction:new(character, patient, slotId)
    local o = begin(self, character, patient, slotId)
    o.maxTime = o:getDuration()
    return o
end

RVFLimbsCutAction = define("RVFLimbsCutAction")
RVFLimbsCutAction.needs = { "saw", "blade", "axe" }
RVFLimbsCutAction.label = "UI_RVFLimbs_Cutting"

function RVFLimbsCutAction:problem()
    if not L.mayCut(self.character, self.patient, self.slot) then return "UI_RVFLimbs_NeedYes" end
    return L.cutProblem(self.character, self.patient, self.slot)
end

function RVFLimbsCutAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    local plan = L.cutPlan(self.character, self.patient, self.slot, self.axe ~= nil)
    if self.axe then return L.workTime(plan.minutes, 4, 15) end
    return L.workTime(plan.minutes, 10, 75)
end

-- Stopped after the first seconds, the wound is already there.
function RVFLimbsCutAction:broken()
    if self.startedAt and getTimestampMs() - self.startedAt > 3000 and not self:problem() then L.Server.botch(self.patient, self.slot) end
    self.startedAt = nil
end

function RVFLimbsCutAction:complete()
    if self:problem() or not (self.axe or self.saw and self.blade) then return false end
    self.startedAt = nil
    L.Server.cut(self.character, self.patient, self.slot, self.axe ~= nil)
    return true
end

function RVFLimbsCutAction:new(character, patient, slotId, saw, blade, axe)
    local o = begin(self, character, patient, slotId)
    o.saw, o.blade, o.axe = saw, blade, axe
    o.sawing = axe or saw
    o.soundName = axe and "ChopTree" or "Sawing"
    o.maxTime = o:getDuration()
    return o
end

return L
