if not getActivatedMods():contains("YAPZLib") then return end
local kept = require "RVFLogFixes/LuaFileResult"
require "YAPZLib/OnClientCommand"

local loadFile = reloadLuaFile
function reloadLuaFile(fileName)
    local result = loadFile(fileName)
    if result == nil then result = kept.result end
    kept.result = nil
    return result
end
