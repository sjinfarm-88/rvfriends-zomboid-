-- Mobile Living puts its own ISWashClothing.new in place on the first right-click near one of its water tanks.
-- That one names six arguments, so the two Washing Menus Improved adds are dropped here and never sent to the server.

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
