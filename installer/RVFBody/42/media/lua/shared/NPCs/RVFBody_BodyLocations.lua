require "NPCs/BodyLocations"

local group = BodyLocations.getGroup("Human")
local MAIL = ItemBodyLocation.get(ResourceLocation.of("rvfbody:mail"))
local CLOAK = ItemBodyLocation.get(ResourceLocation.of("rvfbody:cloak"))

group:getOrCreateLocation(MAIL)
group:getOrCreateLocation(CLOAK)

for _, other in ipairs({ ItemBodyLocation.LEFT_ARM, ItemBodyLocation.RIGHT_ARM, ItemBodyLocation.FULL_SUIT,
    ItemBodyLocation.FULL_SUIT_HEAD, ItemBodyLocation.BODY_COSTUME }) do
    group:setExclusive(MAIL, other)
end
for _, other in ipairs({ ItemBodyLocation.FULL_SUIT, ItemBodyLocation.FULL_SUIT_HEAD, ItemBodyLocation.FULL_ROBE,
    ItemBodyLocation.BATH_ROBE, ItemBodyLocation.NECKLACE_LONG, ItemBodyLocation.SCBA, ItemBodyLocation.BODY_COSTUME }) do
    group:setExclusive(CLOAK, other)
end
