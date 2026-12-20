-- The server's physics library has no setTireInflation, so MXMS Road Lib's paired-tire sync errors there.
-- On the server the pair still decides whether the wheel counts as removed; pressure is left to the clients.
if not isServer() or not getActivatedMods():contains("MXMS_RLib") then return end
require "MXMS_RLib/Axles"

local Axles = MXMS_RLib_Axles
if not Axles or not Axles.sync then return end

function Axles.sync(vehicle, part)
    if not instanceof(vehicle, "BaseVehicle") or not part then return end
    local config = MXMS_RLib.cfgOf("Axles", vehicle)
    local pair = config and config.PAIRS and config.PAIRS[part:getId()]
    local wheel = part:getWheelIndex()
    if not pair or not wheel or wheel < 0 then return end

    local installed = 0
    for _, id in ipairs(pair) do
        local tire = vehicle:getPartById(id)
        if tire and tire:getInventoryItem() then installed = installed + 1 end
    end
    vehicle:setTireRemoved(wheel, installed == 0)
    Axles.last[tostring(vehicle:getId()) .. ":" .. tostring(wheel)] = { removed = installed == 0 }
end
