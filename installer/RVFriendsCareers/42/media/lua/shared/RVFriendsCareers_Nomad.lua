---@diagnostic disable: undefined-global
-- RVFriendsCareers: Nomad (rvfriendscareers:rvf_nomad). 42.22.2.
-- RV = '86 Fleetwood Bounder (Base.86bounder, RVs Heavy Duty & Trailers 3773998539): the largest motorhome on
-- RVFriendsSP / RVFriendsSPMP; Arcadia RV Interior gives it its full-size room (BounderServerDeal.lua).
-- Start sites = centre of the largest vanilla "TrailerPark" zone of each trailer park (media/maps/Muldraugh, KY/
-- objects.lua). Rosewood, West Point and Fallas Lake have no trailer park within 2,000 tiles: their own
-- vanilla town spawn is used, and the RV is parked on open ground nearby.
-- Long Hauler: the profession shows our placeholder trait rvf_longhauler2; on spawn it is swapped for Job Fair's
-- real hydecojobfair:longhauler (the trait Job Fair's fatigue code checks), the way Job Fair swaps its own.
require "RVFriendsCareers_Spawn"
local R = RVFCareers
local KEY = "rvf_nomad"

R.NOMAD_SITES = {
    { 439, 9648, 0, "Ekron trailer park" },
    { 1574, 5638, 0, "Trailer park NW of Brandenburg" },
    { 2731, 6244, 0, "Brandenburg trailer park" },
    { 2558, 14340, 0, "Irvington trailer park" },
    { 3482, 10906, 0, "Echo Creek trailer park" },
    { 5333, 6029, 0, "Riverside trailer park" },
    { 9645, 10156, 0, "Muldraugh west trailer park" },
    { 10347, 12410, 0, "March Ridge trailer park" },
    { 12511, 5068, 0, "Valley Station / Louisville trailer park" },
    { 7976, 11402, 0, "Rosewood (no trailer park near)" },
    { 11308, 6671, 0, "West Point (no trailer park near)" },
    { 7213, 8288, 0, "Fallas Lake (no trailer park near)" },
}

R.registerStart(KEY, R.NOMAD_SITES)

local function log(s) print("[RVFriendsCareers] nomad: " .. tostring(s)) end

local function trait(id)
    local ok, t = pcall(function() return CharacterTrait.get(ResourceLocation.of(id)) end)
    if ok then return t end
    return nil
end

-- placeholder -> Job Fair's Long Hauler
local function swapLongHauler(player)
    local tp, tr = trait("rvfriendscareers:rvf_longhauler2"), trait("hydecojobfair:longhauler")
    if not (tp and tr) then log("Long Hauler swap skipped (Job Fair trait not loaded)") return end
    local ok, err = pcall(function()
        if player:hasTrait(tp) then
            local traits = player:getCharacterTraits()
            traits:remove(tp)
            if not player:hasTrait(tr) then traits:add(tr) end
        end
    end)
    log("Long Hauler " .. (ok and "given" or ("swap failed: " .. tostring(err))))
end

local function add(container, fullType, n)
    local out = {}
    if not container then return out end
    for _ = 1, n or 1 do
        local ok, item = pcall(function() return container:AddItem(fullType) end)
        if ok and item then out[#out + 1] = item end
    end
    return out
end

local function fillFluid(item, fluidName)
    pcall(function()
        local fc = item and item:getFluidContainer()
        if fc then fc:addFluid(FluidType[fluidName], fc:getCapacity()) end
    end)
end

-- On the player (OnNewGame, before the server sends the character): a big hiking bag with the personal kit.
R.registerKit(KEY, function(player)
    swapLongHauler(player)
    local inv = player:getInventory()
    local bag = add(inv, "Base.Bag_BigHikingBag")[1]
    local into = inv
    pcall(function() if bag and bag:getItemContainer() then into = bag:getItemContainer() end end)
    for _, t in ipairs({ "Base.Map", "Base.CompassDirectional", "Base.FirstAidKit_Camping",
                         "Base.Multitool", "Base.Lighter", "Base.Matches", "Base.WaterPurificationTablets" }) do
        add(into, t)
    end
    fillFluid(add(into, "Base.Canteen")[1], "Water")
    for _, t in ipairs({ "Base.HandTorch", "Base.WalkieTalkie3" }) do add(inv, t) end
end)

-- What goes in the RV's storage, after it is parked (server in MP: each item is sent to nearby clients).
local RV_KIT = {
    "NomadBedding.DownQuiltOliveGray", "NomadBedding.SleepingPad",
    "CampingChairsPrototype.HighQualityChairFolded",
    "CampingStovePrototype.CampingStove", "Base.PropaneTank",
    "NomadicCoolerPrototype.NomadicCooler", "NomadicCoolerPrototype.IcePack", "NomadicCoolerPrototype.IcePack",
    "Base.NomadCampingLantern",
    "Base.Pot", "Base.Kettle",
    "Base.FishingRod", "Base.FishingLine", "Base.HandAxe", "Base.Tarp", "Base.Rope",
    "Base.Wrench", "Base.LugWrench", "Base.TirePump",
}

local function storage(vehicle)
    local part = nil
    pcall(function() part = vehicle:getPartById("TruckBed") end)
    return part
end

R.registerVehicle(KEY, {
    script = "Base.86bounder",
    length = 9, width = 4,
    message = "Your RV is parked nearby. Keys are in your pocket.",
    fill = function(vehicle, trailer, player)
        -- best storage box the Bounder can carry (Base.BigTrunk1/2/3 = 70/150/50), only while it is empty
        local bed = storage(vehicle)
        pcall(function()
            local item = bed and bed:getInventoryItem()
            local c = bed and bed:getItemContainer()
            if item and item:getFullType() ~= "Base.BigTrunk2" and (not c or c:getItems():isEmpty()) then
                bed:setInventoryItem(instanceItem("Base.BigTrunk2"))
                vehicle:transmitPartItem(bed)
            end
        end)
        -- mint: every part installed and at 100, tank full, battery charged, no rust or blood
        local okR, errR = pcall(function() vehicle:repair() end)
        if not okR then log("repair failed: " .. tostring(errR)) end
        local c = nil
        pcall(function() c = bed and bed:getItemContainer() end)
        if not c then log("no RV storage found; RV kit not given") return end
        local n = 0
        local function put(fullType, prepare)
            local item = add(c, fullType)[1]
            if item then
                n = n + 1
                if prepare then prepare(item) end
                if isServer and isServer() and sendAddItemToContainer then
                    pcall(function() sendAddItemToContainer(c, item) end)
                end
            end
            return item
        end
        for _, t in ipairs(RV_KIT) do put(t) end
        put("Base.JerryCan", function(can) fillFluid(can, "Petrol") end)
        log("RV kit " .. n .. " of " .. (#RV_KIT + 1) .. " items in the RV")
    end,
})
