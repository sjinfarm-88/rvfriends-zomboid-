if isClient() then return end

require "Vehicles/Vehicles"
require "RVFRoadworthy/Gear"

-- The game wears tires, brakes, shocks and exhaust by the minute, many times faster than real ones. Ours go by the mile
local Gear = RVFRoadworthy.Gear
local lower, brakes = Vehicles.LowerCondition, Vehicles.Update.Brakes

function Vehicles.LowerCondition(vehicle, part, elapsedMinutes)
    if Gear.ours(vehicle) then return 0 end
    return lower(vehicle, part, elapsedMinutes)
end

function Vehicles.Update.Brakes(vehicle, part, elapsedMinutes)
    if not Gear.ours(vehicle) then brakes(vehicle, part, elapsedMinutes) end
end
