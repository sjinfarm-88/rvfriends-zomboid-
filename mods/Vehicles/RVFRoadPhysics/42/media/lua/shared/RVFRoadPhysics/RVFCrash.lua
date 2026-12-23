-- Tells other mods about crashes, on the server or in single player: RVFCrash.addListener(function(vehicle, report) end).
-- The fields of a report are listed in this mod's README.
RVFCrash = RVFCrash or { listeners = {} }

function RVFCrash.addListener(listener)
    table.insert(RVFCrash.listeners, listener)
end

RVFCrash.now = nil
