require "TimedActions/ISBaseTimedAction"
require "RVFBody/Zombies"

RVFBodyDissect = ISBaseTimedAction:derive("RVFBodyDissect")

local B = RVFBody

function RVFBodyDissect:isValid()
    if not self.corpse or self.corpse:getStaticMovingObjectIndex() < 0 then return false end
    if self.mode == "cut" then
        local md = B.corpseData(self.corpse)
        return md ~= nil and md[B.CORPSE_IMPLANT_KEY] ~= nil and B.canDissect(B.findTools(self.character))
    end
    return true
end

function RVFBodyDissect:waitToStart()
    self.character:faceThisObject(self.corpse)
    return self.character:shouldBeTurning()
end

function RVFBodyDissect:update()
    self.character:faceThisObject(self.corpse)
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
end

function RVFBodyDissect:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
    if self.mode == "cut" then self.sound = self.character:playSound("ButcheringGatherMeatSmall") end
end

function RVFBodyDissect:stopSound()
    if self.sound and self.character:getEmitter():isPlaying(self.sound) then
        self.character:stopOrTriggerSound(self.sound)
    end
end

function RVFBodyDissect:stop()
    self:stopSound()
    ISBaseTimedAction.stop(self)
end

function RVFBodyDissect:perform()
    self:stopSound()
    ISBaseTimedAction.perform(self)
end

function RVFBodyDissect:complete()
    if not B.Server then return true end
    if self.mode == "cut" then
        B.Server.dissect(self.character, self.corpse)
    else
        B.Server.searchCorpse(self.character, self.corpse)
    end
    return true
end

function RVFBodyDissect:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    if self.mode == "cut" then return math.max(300, 700 - 30 * self.character:getPerkLevel(Perks.Doctor)) end
    return 150
end

function RVFBodyDissect:new(character, corpse, mode)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.corpse = corpse
    o.mode = mode
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end
