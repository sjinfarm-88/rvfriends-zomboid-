-- Yet Another PZ Lib replaces reloadLuaFile with a version that returns nothing, so mods could not read the map's town names.
-- This one stays underneath it and keeps each file's result for server/RVFLogFixes/HandOnResult.lua to hand on.
local kept = {}
if not getActivatedMods():contains("YAPZLib") then return kept end

local loadFile = reloadLuaFile
function reloadLuaFile(fileName)
    kept.result = nil
    kept.result = loadFile(fileName)
    return kept.result
end

return kept
