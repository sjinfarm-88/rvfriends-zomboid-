-- Recipes in three mods name create functions that nothing loaded defines on 42.22.
-- Server Lua, so these load after the server files of the mods they complete.

local function firstOfType(items, fullType)
  for index = 0, items:size() - 1 do
    local item = items:get(index)
    if item:getFullType() == fullType then return item end
  end
end

local function keepFavourite(craftRecipeData, created)
  local replaced = craftRecipeData:getFirstInputItemWithFlag("InheritUses")
  if replaced and replaced:isFavorite() then
    created:setFavorite(true)
    created:syncItemFields()
  end
end

local function putInSecondaryHand(character, item)
  if character:getPrimaryHandItem() == character:getSecondaryHandItem() then
    character:setPrimaryHandItem(nil)
  end
  character:setSecondaryHandItem(item)
end

-- Butchering Animals Plus tallow candles: what the game's own candle recipes do.
local function lightCandle(craftRecipeData, character)
  local candle = craftRecipeData:getFirstCreatedItem()
  if not candle then return end
  keepFavourite(craftRecipeData, candle)
  local carried = character and candle:getContainer() == character:getInventory()
  if carried then putInSecondaryHand(character, candle) end
  candle:setActivated(true)
  if carried then syncItemActivated(character, candle) end
end

local function extinguishCandle(craftRecipeData)
  local candle = craftRecipeData:getFirstCreatedItem()
  if candle then keepFavourite(craftRecipeData, candle) end
end

LightCandle_OnCreate = LightCandle_OnCreate or lightCandle
ExtinguishCandle_OnCreate = ExtinguishCandle_OnCreate or extinguishCandle

-- that DAMN Library plastic welding gun: the charge follows the battery.
local weldingGun = "damnCraft.PlasticWeldingGun"

local function takeBatteryOut(craftRecipeData)
  local gun = firstOfType(craftRecipeData:getAllKeepInputItems(), weldingGun)
  local battery = craftRecipeData:getFirstCreatedItem()
  if not gun or not battery then return end
  battery:setCurrentUsesFrom(gun)
  gun:setCurrentUses(0)
  battery:syncItemFields()
  gun:syncItemFields()
end

local function putBatteryIn(craftRecipeData)
  local battery = firstOfType(craftRecipeData:getAllConsumedItems(), "Base.Battery")
  local gun = craftRecipeData:getFirstCreatedItem()
  if not battery or not gun then return end
  gun:setCurrentUsesFrom(battery)
  gun:syncItemFields()
end

if DAMN and DAMN.OnCreate then
  DAMN.OnCreate.PlasticWeldingGunBatteryRemoval = DAMN.OnCreate.PlasticWeldingGunBatteryRemoval or takeBatteryOut
  DAMN.OnCreate.PlasticWeldingGunBatteryInsert = DAMN.OnCreate.PlasticWeldingGunBatteryInsert or putBatteryIn
end

-- Vanilla Foods Expanded: its stuffed pepper recipe leaves the "VFX." off this name.
if VFX and VFX.TransferHungerNutrition and not TransferHungerNutrition then
  function TransferHungerNutrition(craftRecipeData, character)
    VFX.TransferHungerNutrition(craftRecipeData, character)
  end
end

print("[RVFriendsFixes] recipe callbacks ready")
