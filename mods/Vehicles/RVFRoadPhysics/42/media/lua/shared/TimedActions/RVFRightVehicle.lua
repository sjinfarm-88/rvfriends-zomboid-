require "TimedActions/ISBaseTimedAction"
require "RVFRoadPhysics/Upright"

-- Forced by the game: it asks for this class by its global name when a player on a server starts it.
RVFRightVehicle = ISBaseTimedAction:derive("RVFRightVehicle")

local Upright, Winch = RVFRoadPhysics.Upright, RVFRoadPhysics.Winch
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

local function say(character, text)
    if isServer() then sendServerCommand(character, "RVFRoadPhysics", "text", { to = character:getOnlineID(), text = text })
    else HaloTextHelper.addText(character, text) end
end

function RVFRightVehicle:isStillPossible()
    if not self.vehicle or not Upright.isBeside(self.character, self.vehicle) then return false end
    local near = Winch.near(self.vehicle:getX(), self.vehicle:getY(), Upright.ROPE_REACH)
    local possible, needs = Upright.check(self.way, self.character, self.vehicle, near)
    if not possible then say(self.character, "Needs: " .. Upright.missing(needs)) end
    return possible
end

--- Alone the game calls perform and then complete. On a server complete comes first and runs there; perform follows on the player's machine if it returned true
function RVFRightVehicle:perform()
    ISBaseTimedAction.perform(self)
    self.raised = (isClient() or self:isStillPossible()) and RVFRoadPhysics_raise(self.vehicle, self.character)
    if self.raised and isClient() then Upright.tire(self.way, self.character) end
end

function RVFRightVehicle:complete()
    local agreed = self.raised
    if isServer() then agreed = self:isStillPossible() end
    if not agreed then return false end
    local truck = self.way == "rope" and Winch.forRolled(self.vehicle)
    if truck then RVFRoadPhysics.Winches.righted(truck) end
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
