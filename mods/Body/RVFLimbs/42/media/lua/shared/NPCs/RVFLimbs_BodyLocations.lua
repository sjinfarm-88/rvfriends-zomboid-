require "NPCs/BodyLocations"
require "RVFLimbs/Catalogue"

local group = BodyLocations.getGroup("Human")

local function location(id)
    local place = ItemBodyLocation.get(ResourceLocation.of("rvflimbs:" .. id))
    group:getOrCreateLocation(place)
    return place
end

local function putInOrder()
    -- "half" stays innermost: the skin takes its masks from the first worn item that names a mask folder.
    for i, id in ipairs(RVFLimbs.LOCATIONS) do group:moveLocationToIndex(location(id), i - 1) end
    -- These stay outermost: an item's masks only cut what is worn further in.
    for _, id in ipairs(RVFLimbs.OUTER_LOCATIONS) do group:moveLocationToIndex(location(id), group:size() - 1) end
end

putInOrder()
Events.OnInitWorld.Add(putInOrder)
