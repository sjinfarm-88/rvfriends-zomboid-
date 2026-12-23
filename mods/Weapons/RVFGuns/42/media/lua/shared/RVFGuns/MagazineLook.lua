local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")

local MagazineLook = {}

local KEY = "RVFGunsMagazineLook"
local LOOKS = 3

function MagazineLook.isOurs(item)
    local models = item:getMaxAmmo() > 0 and item:getStaticModelsByIndex()
    return models and models:size() == 2 * LOOKS or false
end

function MagazineLook.of(magazine)
    return math.max(0, magazine:getModelIndex()) % LOOKS
end

-- Returns the new picture's number when it changed. The second three pictures are the empty ones.
function MagazineLook.show(magazine, look)
    local wanted = look + (magazine:getCurrentAmmoCount() == 0 and LOOKS or 0)
    if magazine:getModelIndex() == wanted then return nil end
    magazine:setModelIndex(wanted)
    return wanted
end

function MagazineLook.refresh(magazine)
    return MagazineLook.show(magazine, MagazineLook.of(magazine))
end

function MagazineLook.startFound(magazine, wear)
    local roll = ZombRandFloat(0, 100)
    local look = roll < wear.A and Care.LOOK_A or roll < wear.A + wear.B and Care.LOOK_B or Care.LOOK_C
    MagazineLook.show(magazine, look)
end

function MagazineLook.remember(gun, magazine)
    gun:getModData()[KEY] = MagazineLook.of(magazine)
end

function MagazineLook.inGun(gun)
    local remembered, care = gun:hasModData() and gun:getModData()[KEY], Gun.careOf(gun)
    return remembered or care and Care.look(care) or Care.LOOK_A
end

function MagazineLook.forget(gun)
    gun:getModData()[KEY] = nil
end

-- Cleaning takes off dirt but not wear, and nobody refinishes a magazine.
function MagazineLook.clean(gun)
    if gun:isContainsClip() then gun:getModData()[KEY] = math.min(MagazineLook.inGun(gun), Care.LOOK_B) end
end

RVFGuns = RVFGuns or {}
function RVFGuns.onCreateMagazine(magazine)
    MagazineLook.show(magazine, Care.LOOK_A)
end

return MagazineLook
