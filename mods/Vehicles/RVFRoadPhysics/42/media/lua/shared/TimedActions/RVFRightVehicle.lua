require "TimedActions/ISBaseTimedAction"
require "RVFRoadPhysics/Upright"

-- The game asks for this class by its global name when a player on a server starts it.
RVFRightVehicle = ISBaseTimedAction:derive("RVFRightVehicle")

local Upright = RVFRoadPhysics.Upright
local HEARD = 15
local ANIMATION = { push = "RemoveBush", jack = "VehicleWorkOnTire", rope = "VehicleTrailer" }

function RVFRightVehicle:isValid()
    return self.vehicle ~= nil and not self.vehicle:isRemovedFromWorld() and Upright.isLying(self.vehicle)
        and Upright.isBeside(self.character, self.vehicle)
end

function RVFRightVehicle:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function RVFRightVehicle:start()
    self:setActionAnim(ANIMATION[self.way])
    self:setOverrideHandModels(nil, nil)
end

function RVFRightVehicle:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.HeavyWork)
end

--- Runs on the player's machine, which then rolls the car over for everyone. Helpers may have walked away meanwhile.
function RVFRightVehicle:perform()
    ISBaseTimedAction.perform(self)
    local near = RVFRoadPhysics_near(self.vehicle:getX(), self.vehicle:getY(), Upright.ROPE_REACH)
    local ready, needs = Upright.check(self.way, self.character, self.vehicle, near)
    if not ready then
        HaloTextHelper.addText(self.character, "Needs: " .. Upright.missing(needs))
        return
    end
    RVFRoadPhysics_raise(self.vehicle, self.character)
    if isClient() then Upright.tire(self.way, self.character) end
end

function RVFRightVehicle:complete()
    if not self.vehicle or not Upright.isBeside(self.character, self.vehicle) then return false end
    Upright.tire(self.way, self.character)
    Upright.strain(self.way, self.character)
    addSound(self.character, self.vehicle:getX(), self.vehicle:getY(), self.vehicle:getZ(), HEARD, HEARD)
    return true
end

function RVFRightVehicle:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return Upright.duration(self.way, self.character)
end

function RVFRightVehicle:new(character, vehicle, way)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle = vehicle
    o.way = way
    o.maxTime = o:getDuration()
    return o
end
