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
