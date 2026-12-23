-- Mobile Living asks each vehicle with a mounted generator if it stands still; one that is just loading or unloading
-- has no physics yet, so the question errored and the other generators missed their turn.
if not getActivatedMods():contains("VehicleLivingSlots") then return end
require "VLS_Generator"

local config = require "VLS_Config"
local Generator = config and config.Generator
if not Generator or not Generator.update or not Generator.hasMoved then return end

local update = Generator.update
function Generator.update(vehicle)
    if vehicle:getController() then return update(vehicle) end
end

local hasMoved = Generator.hasMoved
function Generator.hasMoved(vehicle, dock)
    if vehicle:getController() then return hasMoved(vehicle, dock) end
    return math.abs(vehicle:getX() - dock.vx) > 0.05 or math.abs(vehicle:getY() - dock.vy) > 0.05
        or math.floor(vehicle:getZ()) ~= dock.z
end
