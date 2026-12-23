-- Mobile Living's own ISWashClothing.new names six arguments and so dropped the two Washing Menus Improved adds.

local function keepWashingMenusArguments()
  local mobileLivingNew = ISWashClothing.new

  function ISWashClothing:new(character, sink, item, bloodAmount, dirtAmount, noSoap, wmiReturnContainer, wmiWaterOverride)
    local action = mobileLivingNew(self, character, sink, item, bloodAmount, dirtAmount, noSoap)
    local isTankWash = getmetatable(action) ~= self
    if not isTankWash then
      action.wmiReturnContainer = wmiReturnContainer
      action.wmiWaterOverride = tonumber(wmiWaterOverride)
    end
    return action
  end
end

local function afterMobileLivingSwap()
  if not VLS.TankWash.nativeConstructorsInstalled then return end
  Events.OnPreFillWorldObjectContextMenu.Remove(afterMobileLivingSwap)
  keepWashingMenusArguments()
end

-- Added at game start so it runs after Mobile Living's own handler for this event.
local function watchForTheSwap()
  Events.OnPreFillWorldObjectContextMenu.Add(afterMobileLivingSwap)
end

if VLS and VLS.TankWash and ISWashClothing._wmiPatchedReturnContainer then
  Events.OnGameStart.Add(watchForTheSwap)
end
