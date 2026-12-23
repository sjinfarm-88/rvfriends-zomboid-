require "NPCs/BodyLocations"
require "RVFLimbs/Catalogue"

local group = BodyLocations.getGroup("Human")

-- "half" stays innermost: the skin takes its masks from the first worn item that names a mask folder.
for i, id in ipairs(RVFLimbs.LOCATIONS) do
    local location = ItemBodyLocation.get(ResourceLocation.of("rvflimbs:" .. id))
    group:getOrCreateLocation(location)
    group:moveLocationToIndex(location, i - 1)
end
