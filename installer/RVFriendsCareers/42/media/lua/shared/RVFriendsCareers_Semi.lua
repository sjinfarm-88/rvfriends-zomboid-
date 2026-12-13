---@diagnostic disable: undefined-global
-- RVFriendsCareers: Semi Truck Driver (rvfriendscareers:rvf_semidriver). 42.22.2, W900 Semi-Truck (rSemiTruck).
-- Start sites = the W900 mod's own truck and trailer lots (rSemiTruck common/media/mapszones/Muldraugh, KY/
-- tsarzones.lua, truckparkinglot / bigtrailerparkinglot), one square per lot (the largest zone's centre).
require "RVFriendsCareers_Spawn"
local R = RVFCareers
local KEY = "rvf_semidriver"

R.SEMI_SITES = {
    { 11864, 9805, 0, "T 1" },
    { 11729, 9636, 0, "T Mul JD" },
    { 11545, 8807, 0, "T Dixie Camp" },
    { 10277, 9291, 0, "Muldr McCoy Log Corp" },
    { 10354, 9664, 0, "Muldr Lumber Mill" },
    { 10267, 10994, 0, "March Ware" },
    { 8312, 12207, 0, "Rosewood" },
    { 7948, 11116, 0, "Gas Station" },
    { 15347, 3281, 0, "Airport" },
    { 15430, 3137, 0, "Airport" },
    { 1910, 10772, 0, "Steelworks" },
    { 2060, 10716, 0, "Steelworks" },
    { 3717, 8496, 0, "Echo Creek diner truck stop" },
    { 2274, 6640, 0, "Brandenburg Trainstation" },
    { 6563, 8943, 0, "Farmlot Fallas Lake" },
    { 5844, 5390, 0, "Riverside" },
    { 5557, 5975, 0, "Factory rework B42.20" },
    { 5598, 5911, 0, "Riverside factory" },
    { 5434, 5945, 0, "Auto Shop" },
    { 5441, 5882, 0, "Gas Station" },
    { 12141, 7067, 0, "West Point" },
    { 11988, 7134, 0, "West Point" },
    { 3045, 14471, 0, "Beef Chunk" },
    { 13976, 5767, 0, "Valley Station" },
    { 14121, 5441, 0, "Valley Station" },
    { 12761, 2180, 0, "Louisville" },
    { 12202, 1315, 0, "Louisville" },
    { 12622, 4323, 0, "Station Road LV" },
    { 12630, 3801, 0, "Station Road LV" },
    { 12537, 2419, 0, "Station Road LV" },
    { 12692, 2578, 0, "Station Road LV" },
    { 12117, 2095, 0, "Station Road LV" },
    { 12135, 1628, 0, "LV Industrial Fossoil" },
    { 11843, 9746, 0, "Muldraugh east truck lot" },
}

R.registerStart(KEY, R.SEMI_SITES)

-- Trailer: set by Trevor's pick on the design card (Container or Dry Van).
R.SEMI_TRAILER = R.SEMI_TRAILER or "Base.SemiTrailerContainer"

R.registerVehicle(KEY, {
    script = "Base.SemiTruck",
    trailer = R.SEMI_TRAILER,
    hitch = { "trailerTruck", "trailerTruck" },
    length = 26, width = 4,
    fill = function(truck, trailer, player) R.loadContainers(trailer) end,
    message = "Your rig is parked nearby. Keys are in your pocket.",
})

local function add(inv, fullType, n)
    local out = {}
    for _ = 1, n or 1 do
        local ok, item = pcall(function() return inv:AddItem(fullType) end)
        if ok and item then out[#out + 1] = item end
    end
    return out
end

-- Long Hauler is HydeCo Job Fair's trait (hydecojobfair:longhauler, "tires a third more slowly while in a
-- vehicle"; its effect lives in HydeCoJobFair_Traits.lua and checks only that the character has the trait).
-- Given here, in OnNewGame on single player or the server, the way Job Fair adds its own swapped traits
-- (HydeCoJobFair_Start.lua S.swapTraits): getCharacterTraits():add before the character is saved and sent.
-- Skipped when Job Fair is not loaded. A character saved with it needs Job Fair on that world's list for good.
R.LONG_HAULER = "hydecojobfair:longhauler"

function R.giveLongHauler(player)
    if not (CharacterTrait and CharacterTrait.get and ResourceLocation and ResourceLocation.of) then return false end
    local okT, t = pcall(function() return CharacterTrait.get(ResourceLocation.of(R.LONG_HAULER)) end)
    if not (okT and t) then R.log("Long Hauler not found (HydeCo Job Fair not loaded)"); return false end
    local ok = pcall(function()
        if not player:hasTrait(t) then player:getCharacterTraits():add(t) end
    end)
    R.log("Long Hauler " .. (ok and "given" or "failed"))
    return ok
end

R.registerKit(KEY, function(player)
    R.giveLongHauler(player)
    local inv = player:getInventory()
    local box = add(inv, "Base.Toolbox_Mechanic")[1]
    local into = inv
    pcall(function() if box and box:getItemContainer() then into = box:getItemContainer() end end)
    for _, t in ipairs({ "Base.Wrench", "Base.Screwdriver", "Base.LugWrench", "Base.Jack",
                         "Base.ElectricWire", "Base.ElectronicsScrap", "Base.DuctTape" }) do
        add(into, t)
    end
    for _, t in ipairs({ "Base.CarBatteryCharger", "Base.HandTorch", "Base.WalkieTalkie2" }) do
        add(inv, t)
    end
    local can = add(inv, "Base.JerryCan")[1]
    pcall(function()
        -- B42 fluid containers: fill with petrol when the API is there
        local fc = can and can:getFluidContainer()
        if fc then fc:addFluid(FluidType.Petrol, fc:getCapacity()) end
    end)
    add(inv, "Base.Hat_BaseballCapKY")
end)

-- ========================================================== container boxes
-- The W900 Container Trailer is a bare chassis on its own: its three box compartments
-- (TruckBedContainer_1..3) spawn uninstalled (lua create = ATATuning.Create.Chance0), and the boxes
-- normally come from loading a standalone W900_Container onto it. "Installed" just means each part
-- holds the marker item Base.LightBulb. This does what the W900 mod's own server command does
-- (MSW_Common_Commands.lua Commands.loadContainer: setContainerPartsInstalled + applyTrailerContainerSkinModels
-- + updateSkin/updatePartStats/updateTotalMass + its payload mass cap), minus moving cargo from a box.
local CONTAINER_TRAILER = "Base.SemiTrailerContainer"
local CONTAINER_PARTS = { "TruckBedContainer_1", "TruckBedContainer_2", "TruckBedContainer_3" }
R.CONTAINER_DONE = "rvfContainersLoaded"

function R.loadContainers(trailer)
    if not trailer then return false end
    local okS, name = pcall(function() return trailer:getScript():getFullName() end)
    if not okS or name ~= CONTAINER_TRAILER then return false end
    local md = trailer:getModData()
    if md.w900ContainerUnloaded or md[R.CONTAINER_DONE] then return false end   -- the player unloaded it, or done
    local first = trailer:getPartById(CONTAINER_PARTS[1])
    if first and first:getInventoryItem() then md[R.CONTAINER_DONE] = true; return false end
    for _, id in ipairs(CONTAINER_PARTS) do
        local part = trailer:getPartById(id)
        if part and not part:getInventoryItem() then
            local ok, item = pcall(function() return instanceItem("Base.LightBulb") end)
            if ok and item then
                part:setInventoryItem(item)
                trailer:transmitPartItem(part)
            end
        end
    end
    pcall(function() trailer:updatePartStats() end)
    pcall(function() if W900ContainerVisual and W900ContainerVisual.applyForVehicle then W900ContainerVisual.applyForVehicle(trailer, true) end end)
    pcall(function() trailer:updateSkin() end)
    pcall(function() trailer:updateTotalMass() end)
    pcall(function()
        if MSW_MassUtil and MSW_MassUtil.isTargetVehicle and MSW_MassUtil.isTargetVehicle(trailer) then
            local factor = 0.65
            if SandboxVars and SandboxVars.MSW and SandboxVars.MSW.PayloadFactor ~= nil then
                local v = tonumber(SandboxVars.MSW.PayloadFactor)
                if v and v >= 0 and v <= 1 then factor = v end
            end
            local desired = MSW_MassUtil.desiredMass(trailer, factor)
            if desired then trailer:setMass(desired) end
        end
    end)
    md[R.CONTAINER_DONE] = true
    pcall(function() trailer:transmitModData() end)
    R.log("container boxes loaded on the trailer at " .. math.floor(trailer:getX()) .. "," .. math.floor(trailer:getY()))
    return true
end

-- Repair for drivers made before this fix (their trailer came as a bare chassis): once a minute, on the
-- authority, a Semi Truck Driver near a W900 sleeper whose key they carry gets the boxes loaded on the
-- container trailer that truck is towing. Only that exact trailer, only if never unloaded, only once.
function R.repairDriverTrailers()
    if not R.authority() then return end
    local cell = getCell and getCell() or nil
    if not cell then return end
    local drivers = {}
    local list = (isServer and isServer() and getOnlinePlayers) and getOnlinePlayers() or nil
    if list then
        for i = 0, list:size() - 1 do drivers[#drivers + 1] = list:get(i) end
    else
        for i = 0, (getNumActivePlayers and getNumActivePlayers() or 1) - 1 do
            local p = getSpecificPlayer(i); if p then drivers[#drivers + 1] = p end
        end
    end
    local cellVehicles = cell:getVehicles()
    if not cellVehicles then return end
    local vehicles = ArrayList.new()
    vehicles:addAll(cellVehicles)
    for _, player in ipairs(drivers) do
        if R.professionKey(player) == KEY then
            for i = 0, vehicles:size() - 1 do
                local v = vehicles:get(i)
                local ok, match = pcall(function()
                    if v:getScript():getFullName() ~= "Base.SemiTruck" then return false end
                    local t = v:getVehicleTowing()
                    if not t or t:getModData()[R.CONTAINER_DONE] then return false end
                    if math.abs(v:getX() - player:getX()) > 60 or math.abs(v:getY() - player:getY()) > 60 then return false end
                    return player:getInventory():haveThisKeyId(v:getKeyId()) ~= nil
                end)
                if ok and match then R.loadContainers(v:getVehicleTowing()) end
            end
        end
    end
end

if Events and Events.EveryOneMinute then Events.EveryOneMinute.Add(R.repairDriverTrailers) end
