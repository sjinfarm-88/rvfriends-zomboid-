require "TimedActions/ISBaseTimedAction"
require "RVFBody/Autodoc"

RVFBodyLieOnTable = ISBaseTimedAction:derive("RVFBodyLieOnTable")

local B = RVFBody

function RVFBodyLieOnTable:isValid()
    return self.robot ~= nil and self.robot:getObjectIndex() ~= -1
end

function RVFBodyLieOnTable:waitToStart()
    self.character:faceThisObject(self.robot)
    return self.character:shouldBeTurning()
end

function RVFBodyLieOnTable:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Mid")
    self:setOverrideHandModels(nil, nil)
end

function RVFBodyLieOnTable:perform()
    ISBaseTimedAction.perform(self)
end

function RVFBodyLieOnTable:complete()
    if B.Server and B.Server.Autodoc then
        B.Server.Autodoc.start(self.character, self.robot:getSquare(), self.item, self.slotId, self.mode)
    end
    return true
end

function RVFBodyLieOnTable:getDuration()
    return self.character:isTimedActionInstant() and 1 or 80
end

function RVFBodyLieOnTable:new(character, robot, item, slotId, mode)
    local o = ISBaseTimedAction.new(self, character)
    o.robot = robot
    o.item = item
    o.slotId = slotId
    o.mode = mode
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end
