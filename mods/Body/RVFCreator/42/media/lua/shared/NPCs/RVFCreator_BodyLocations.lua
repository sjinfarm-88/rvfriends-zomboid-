require "NPCs/BodyLocations"

local group = BodyLocations.getGroup("Human")
local LAYERS = { "rvfcreator:facebase", "rvfcreator:relief", "rvfcreator:age", "rvfcreator:freckles", "rvfcreator:moles", "rvfcreator:scara",
    "rvfcreator:scarb", "rvfcreator:eyel", "rvfcreator:eyer", "rvfcreator:shadow", "rvfcreator:liner", "rvfcreator:brows",
    "rvfcreator:blush", "rvfcreator:lips", "rvfcreator:mark", "rvfcreator:headeyes" }

local below = -1
local ok, spnccFace = pcall(function() return ItemBodyLocation.get(ResourceLocation.of("SPNCC:Face")) end)
if ok and spnccFace and group:getLocation(spnccFace) then below = group:indexOf(spnccFace) end

for i, id in ipairs(LAYERS) do
    local loc = ItemBodyLocation.get(ResourceLocation.of(id))
    group:getOrCreateLocation(loc)
    group:moveLocationToIndex(loc, below + i)
end
