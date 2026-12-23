require "NPCs/BodyLocations"

local group = BodyLocations.getGroup("Human")
local L = ItemBodyLocation
local MAIL = L.get(ResourceLocation.of("rvfbody:mail"))
local CLOAK = L.get(ResourceLocation.of("rvfbody:cloak"))
local HOOD = L.get(ResourceLocation.of("rvfbody:cloakhood"))
local ROBE = L.get(ResourceLocation.of("rvfbody:robe"))

group:getOrCreateLocation(MAIL)
group:getOrCreateLocation(CLOAK)
group:getOrCreateLocation(HOOD)
group:getOrCreateLocation(ROBE)

-- The game draws and masks worn items in list order. Mail and robe go over shirts, skirts and trousers and under jackets: the robe's masks 11 and 15 take away the mail's skirt, and would cut long coats too
group:moveLocationToIndex(MAIL, group:indexOf(L.JACKET))
group:moveLocationToIndex(ROBE, group:indexOf(L.JACKET))

local function exclusive(location, others)
    for _, other in ipairs(others) do group:setExclusive(location, other) end
end

exclusive(MAIL, { L.LEFT_ARM, L.RIGHT_ARM, L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA, L.BODY_COSTUME })
local CLOAK_CLASHES = { L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA, L.FULL_ROBE, L.BATH_ROBE, L.NECKLACE_LONG,
    L.SCBA, L.BODY_COSTUME }
exclusive(CLOAK, CLOAK_CLASHES)
exclusive(HOOD, CLOAK_CLASHES)
exclusive(HOOD, { CLOAK })
exclusive(ROBE, { L.LONG_SKIRT, L.LONG_DRESS, L.BATH_ROBE, L.FULL_ROBE, L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA,
    L.BODY_COSTUME })

for _, over in ipairs({ L.JACKET, L.JACKET_DOWN, L.JACKET_BULKY, L.JACKET_HAT, L.JACKET_HAT_BULKY, L.JACKET_SUIT,
    L.FULL_TOP, L.BATH_ROBE, L.FULL_ROBE }) do
    group:setAltModel(over, MAIL)
end
group:setHideModel(L.BOILERSUIT, MAIL)

-- The raised hood goes over whatever is on the head, so that stays worn but is not drawn. Shoulder plates show below it
for _, under in ipairs({ L.HAT, L.FULL_HAT, L.EARS, L.EAR_TOP }) do
    group:setHideModel(HOOD, under)
end
group:setAltModel(HOOD, L.MASK)

for _, under in ipairs({ L.CUIRASS, L.SHOULDERPAD_LEFT, L.SHOULDERPAD_RIGHT, L.JACKET, L.JACKET_DOWN, L.JACKET_BULKY,
    L.JACKET_HAT, L.JACKET_HAT_BULKY, L.JACKET_SUIT }) do
    group:setAltModel(under, CLOAK)
    group:setAltModel(under, HOOD)
end

local PLATES_NEEDING_THE_LOOSER_ROBE = { L.CUIRASS, L.THIGH_LEFT, L.THIGH_RIGHT }
for _, plate in ipairs(PLATES_NEEDING_THE_LOOSER_ROBE) do
    group:setAltModel(plate, ROBE)
end
