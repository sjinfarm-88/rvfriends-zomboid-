require "NPCs/BodyLocations"

local group = BodyLocations.getGroup("Human")
local L = ItemBodyLocation
local MAIL = L.get(ResourceLocation.of("rvfbody:mail"))
local CLOAK = L.get(ResourceLocation.of("rvfbody:cloak"))
local ROBE = L.get(ResourceLocation.of("rvfbody:robe"))

group:getOrCreateLocation(MAIL)
group:getOrCreateLocation(CLOAK)
group:getOrCreateLocation(ROBE)

-- The game draws and masks worn items in list order. Mail sits over shirts, sweaters and trousers and under jackets
group:moveLocationToIndex(MAIL, group:indexOf(L.JACKET))

local function exclusive(location, others)
    for _, other in ipairs(others) do group:setExclusive(location, other) end
end

exclusive(MAIL, { L.LEFT_ARM, L.RIGHT_ARM, L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA, L.BODY_COSTUME })
exclusive(CLOAK, { L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA, L.FULL_ROBE, L.BATH_ROBE, L.NECKLACE_LONG, L.SCBA,
    L.BODY_COSTUME })
exclusive(ROBE, { L.LONG_SKIRT, L.LONG_DRESS, L.BATH_ROBE, L.FULL_ROBE, L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA,
    L.BODY_COSTUME })

for _, over in ipairs({ L.JACKET, L.JACKET_DOWN, L.JACKET_BULKY, L.JACKET_HAT, L.JACKET_HAT_BULKY, L.JACKET_SUIT, L.BOILERSUIT,
    L.FULL_TOP, L.BATH_ROBE, L.FULL_ROBE }) do
    group:setAltModel(over, MAIL)
end
