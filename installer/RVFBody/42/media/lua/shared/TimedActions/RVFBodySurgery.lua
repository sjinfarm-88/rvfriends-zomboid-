require "TimedActions/ISBaseTimedAction"
require "RVFBody/Content"

RVFBodySurgery = ISBaseTimedAction:derive("RVFBodySurgery")

local B = RVFBody

function RVFBodySurgery:isValid()
    if not self.patient or self.patient:isDead() then return false end
    if self.character ~= self.patient and self.character:DistTo(self.patient) > B.SURGERY_RANGE then return false end
    if self.mode == "repair" then
        local kit = self.character:getInventory():getFirstTypeRecurse(B.REPAIR_KIT_TYPE)
        return self.slotId ~= nil and kit ~= nil and kit:getCurrentUsesFloat() > 0
    end
    if self.mode == "draw" or self.mode == "transfuse" then
        return self.item ~= nil and self.character:getInventory():containsRecursive(self.item)
    end
    if not B.findTools(self.character).ok then return false end
    if self.mode == "install" then
        return self.item ~= nil and self.character:getInventory():containsRecursive(self.item)
    end
    return self.slotId ~= nil
end

function RVFBodySurgery:waitToStart()
    if self.character == self.patient then return false end
    self.character:faceThisObject(self.patient)
    return self.character:shouldBeTurning()
end

function RVFBodySurgery:update()
    if self.character ~= self.patient then self.character:faceThisObject(self.patient) end
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
end

function RVFBodySurgery:start()
    local part = B.bodyPartFor(self.patient, self.slotId)
    if self.character == self.patient and part and ISHealthPanel and ISHealthPanel.getBandageType then
        self:setActionAnim(CharacterActionAnims.Bandage)
        self:setAnimVariable("BandageType", ISHealthPanel.getBandageType(part))
    else
        self:setActionAnim("Loot")
        self.character:SetVariable("LootPosition", "Mid")
    end
    self.sound = self.character:playSound("FirstAidApplyStitch")
end

function RVFBodySurgery:stopSound()
    if self.sound and self.character:getEmitter():isPlaying(self.sound) then
        self.character:stopOrTriggerSound(self.sound)
    end
end

function RVFBodySurgery:stop()
    self:stopSound()
    ISBaseTimedAction.stop(self)
end

function RVFBodySurgery:perform()
    self:stopSound()
    ISBaseTimedAction.perform(self)
end

function RVFBodySurgery:complete()
    if not B.Server or not B.Server.mayOperate(self.character, self.patient, self.mode, self.slotId) then return true end
    if self.mode == "repair" then
        B.Server.repair(self.character, self.slotId)
    elseif self.mode == "draw" then
        B.Server.drawBlood(self.character, self.patient, self.item)
    elseif self.mode == "transfuse" then
        B.Server.transfuse(self.character, self.patient, self.item)
    else
        B.Server.operate(self.character, self.patient, self.item, self.slotId, self.mode)
    end
    return true
end

function RVFBodySurgery:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    if self.mode == "repair" then return math.max(200, 500 - 30 * self.character:getPerkLevel(Perks.Electricity)) end
    if self.mode == "draw" or self.mode == "transfuse" then return math.max(200, 400 - 20 * self.character:getPerkLevel(Perks.Doctor)) end
    return math.max(400, 900 - 40 * self.character:getPerkLevel(Perks.Doctor))
end

function RVFBodySurgery:new(character, patient, item, slotId, mode)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.patient = patient
    o.item = item
    o.mode = mode
    o.slotId = slotId
    if mode == "install" and item and B.implants[item:getFullType()] then
        o.slotId = B.implants[item:getFullType()].slot
    end
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end
