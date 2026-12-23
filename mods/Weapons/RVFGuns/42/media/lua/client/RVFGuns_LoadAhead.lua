local Care = require("RVFGuns/Care")
local Gun = require("RVFGuns/Gun")

local loaded = {}

local function loadPicture(name)
    if loaded[name] then return end
    loaded[name] = true
    local model = getScriptManager():getModelScript(name)
    if model then loadStaticZomboidModel(name, model:getMeshName(), model:getTextureName()) end
end

local function loadLook(gun, look)
    local names = gun:getWeaponSpritesByIndex()
    if not names then return end
    for first = look * Care.STATES_PER_LOOK, names:size() - 1, Care.PICTURES do
        for index = first, math.min(first + Care.STATES_PER_LOOK, names:size()) - 1 do loadPicture(names:get(index)) end
    end
end

local function lookOf(gun)
    return math.max(Care.LOOK_A, Care.lookOfModelIndex(gun:getModelIndex()))
end

-- The game draws nothing in the hand until a picture is loaded, so the present look and the next one are loaded early.
function RVFGuns.loadAhead(gun)
    if not Gun.info(gun) then return end
    local look = lookOf(gun)
    loadLook(gun, look)
    if look < Care.LOOK_C then loadLook(gun, look + 1) end
end

-- Cleaning can bring back any better look.
function RVFGuns.loadBetterLooks(gun)
    for look = Care.LOOK_A, lookOf(gun) do loadLook(gun, look) end
end

local function onEquip(player, item)
    if item and player:isLocalPlayer() then RVFGuns.loadAhead(item) end
end

Events.OnEquipPrimary.Add(onEquip)
Events.OnCreatePlayer.Add(function(_, player) onEquip(player, player:getPrimaryHandItem()) end)
