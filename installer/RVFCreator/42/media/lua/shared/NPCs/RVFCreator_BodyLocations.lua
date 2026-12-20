require "NPCs/BodyLocations"

local group = BodyLocations.getGroup("Human")
local LAYERS = { "rvfcreator:facebase", "rvfcreator:eyel", "rvfcreator:eyer", "rvfcreator:brows" }

local below = -1
local ok, spnccFace = pcall(function() return ItemBodyLocation.get(ResourceLocation.of("SPNCC:Face")) end)
if ok and spnccFace and group:getLocation(spnccFace) then below = group:indexOf(spnccFace) end

for i, id in ipairs(LAYERS) do
    local loc = ItemBodyLocation.get(ResourceLocation.of(id))
    group:getOrCreateLocation(loc)
    group:moveLocationToIndex(loc, below + i)
end
