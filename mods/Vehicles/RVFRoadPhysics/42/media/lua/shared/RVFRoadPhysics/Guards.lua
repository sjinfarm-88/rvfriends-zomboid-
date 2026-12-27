require "RVFRoadPhysics/Figures"

local R = RVFRoadPhysics
local SLOTS = { front = "RVFFront", rear = "RVFRear" }

function R.guard(vehicle, face)
    local slot = face and SLOTS[face]
    local piece = slot and RVFVehicles and RVFVehicles.fitted and RVFVehicles.fitted(vehicle, slot)
    if not piece or not piece.guard or vehicle:getPartById(slot):getCondition() <= 0 then return 1 end
    return piece.guard, slot
end

function R.guardFront(vehicle) return (R.guard(vehicle, "front")) end

function R.guardRear(vehicle) return (R.guard(vehicle, "rear")) end
