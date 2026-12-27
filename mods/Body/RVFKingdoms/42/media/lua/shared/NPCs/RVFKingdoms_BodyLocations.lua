require "NPCs/BodyLocations"

local group = BodyLocations.getGroup("Human")
local L = ItemBodyLocation

local function location(id)
    return L.get(ResourceLocation.of(id))
end

local MAIL, KILT, CAPE = location("rvfkingdoms:mail"), location("rvfkingdoms:kilt"), location("rvfkingdoms:cape")
for _, own in ipairs({ MAIL, KILT, CAPE }) do group:getOrCreateLocation(own) end

-- Worn items are drawn and masked in list order: mail and skirt go over shirts and trousers and under jackets, the skirt's masks take the mail's lower edge away
group:moveLocationToIndex(MAIL, group:indexOf(L.JACKET))
group:moveLocationToIndex(KILT, group:indexOf(L.JACKET))

local function exclusive(own, others)
    for _, other in ipairs(others) do group:setExclusive(own, other) end
end

local WHOLE_BODY = { L.FULL_SUIT, L.FULL_SUIT_HEAD, L.FULL_SUIT_HEAD_SCBA, L.BODY_COSTUME }
for _, own in ipairs({ MAIL, KILT, CAPE }) do exclusive(own, WHOLE_BODY) end
exclusive(MAIL, { L.LEFT_ARM, L.RIGHT_ARM })
exclusive(KILT, { L.LONG_SKIRT, L.LONG_DRESS, L.BATH_ROBE, L.FULL_ROBE })
exclusive(CAPE, { L.FULL_ROBE, L.BATH_ROBE, L.NECKLACE_LONG, L.SCBA })

for _, over in ipairs({ L.JACKET, L.JACKET_DOWN, L.JACKET_BULKY, L.JACKET_HAT, L.JACKET_HAT_BULKY, L.JACKET_SUIT, L.FULL_TOP, L.BATH_ROBE, L.FULL_ROBE }) do
    group:setAltModel(over, MAIL)
end
group:setHideModel(L.BOILERSUIT, MAIL)
for _, over in ipairs({ L.JACKET, L.JACKET_SUIT, L.SWEATER, L.SWEATER_HAT, L.BOILERSUIT }) do
    group:setAltModel(over, L.GORGET)
end

for _, under in ipairs({ L.CUIRASS, L.SHOULDERPAD_LEFT, L.SHOULDERPAD_RIGHT, L.JACKET, L.JACKET_DOWN, L.JACKET_BULKY, L.JACKET_HAT, L.JACKET_HAT_BULKY, L.JACKET_SUIT }) do
    group:setAltModel(under, CAPE)
end

local SAME_PLACE_IN_RVF_BODY = { [MAIL] = { "rvfbody:mail" }, [KILT] = { "rvfbody:robe" }, [CAPE] = { "rvfbody:cloak", "rvfbody:cloakhood" } }
if getActivatedMods():contains("\\RVFBody") or getActivatedMods():contains("RVFBody") then
    for own, ids in pairs(SAME_PLACE_IN_RVF_BODY) do
        for _, id in ipairs(ids) do
            local other = location(id)
            if other then
                group:getOrCreateLocation(other)
                group:setExclusive(own, other)
            end
        end
    end
end

local info = getModInfoByID("RVFKingdoms")
print("[RVFKingdoms] " .. tostring(info and info:getModVersion()) .. " ready")
