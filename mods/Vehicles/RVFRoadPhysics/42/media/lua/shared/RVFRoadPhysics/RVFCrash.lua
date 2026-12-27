RVFCrash = RVFCrash or { listeners = {} }

--- Calls listener(vehicle, report) for each crash, on the server or in single player. This mod's README lists the fields of a report.
function RVFCrash.addListener(listener)
    table.insert(RVFCrash.listeners, listener)
end

function RVFCrash.isMovedBy(vehicle, player)
    local driving = player:getVehicle()
    return driving ~= nil and driving:getDriver() == player and (driving == vehicle or driving:getVehicleTowing() == vehicle)
end

RVFCrash.now = nil
