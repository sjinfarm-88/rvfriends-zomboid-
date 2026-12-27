-- Tells other mods about crashes, on the server or in single player: RVFCrash.addListener(function(vehicle, report) end).
-- The fields of a report are listed in this mod's README.
RVFCrash = RVFCrash or { listeners = {} }

function RVFCrash.addListener(listener)
    table.insert(RVFCrash.listeners, listener)
end

function RVFCrash.isMovedBy(vehicle, player)
    local driving = player:getVehicle()
    return driving ~= nil and driving:getDriver() == player and (driving == vehicle or driving:getVehicleTowing() == vehicle)
end

RVFCrash.now = nil
