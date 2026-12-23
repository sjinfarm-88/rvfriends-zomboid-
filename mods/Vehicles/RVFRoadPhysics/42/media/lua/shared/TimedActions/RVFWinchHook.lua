require "TimedActions/ISBaseTimedAction"
require "RVFRoadPhysics/Winch"

-- Taking the hook from the truck, tying it to something and freeing it again.
RVFWinchHook = ISBaseTimedAction:derive("RVFWinchHook")

local Winch = RVFRoadPhysics.Winch
local TIME = { take = 100, tie = 150, free = 100 }

function RVFWinchHook:isValid()
    return self.truck ~= nil and not self.truck:isRemovedFromWorld() and Winch.isBeside(self.character, self)
end

function RVFWinchHook:waitToStart()
    local x, y = Winch.place(self)
    self.character:faceLocationF(x, y)
    return self.character:shouldBeTurning()
end

function RVFWinchHook:start()
    self:setActionAnim("VehicleTrailer")
    self:setOverrideHandModels(nil, nil)
    self.character:getEmitter():playSound("VehicleTowAttach")
end

function RVFWinchHook:update()
    local x, y = Winch.place(self)
    self.character:faceLocationF(x, y)
    self.character:setMetabolicTarget(Metabolics.LightWork)
end

function RVFWinchHook:complete()
    return RVFRoadPhysics.Winches[self.job](self.character, self.truck, self)
end

function RVFWinchHook:getDuration()
    return self.character:isTimedActionInstant() and 1 or TIME[self.job]
end

--- The place is a vehicle's end (load, front) or a tree (load is false, then x, y, z)
function RVFWinchHook:new(character, truck, job, load, front, x, y, z)
    local o = ISBaseTimedAction.new(self, character)
    o.truck, o.job = truck, job
    o.load, o.front, o.x, o.y, o.z = load, front, x, y, z
    o.maxTime = o:getDuration()
    return o
end
