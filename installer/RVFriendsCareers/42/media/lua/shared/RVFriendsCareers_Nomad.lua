require "RVFriendsCareers_Spawn"
local R = RVFCareers
local KEY = "rvf_nomad"

-- Sites: centre of the largest vanilla TrailerPark zone of each park (media/maps/Muldraugh, KY/objects.lua)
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

-- The profession shows our free placeholder rvf_longhauler2; Job Fair's code checks its own trait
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

local add = R.add

local function fillFluid(item, fluidName)
    pcall(function()
        local fc = item and item:getFluidContainer()
        if fc then fc:addFluid(FluidType[fluidName], fc:getCapacity()) end
    end)
end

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
    -- The game makes a canteen with a random fill (InitialPercent 0 to 1) and a jerry can full
    fillFluid(add(into, "Base.Canteen")[1], "Water")
    for _, t in ipairs({ "Base.HandTorch", "Base.WalkieTalkie3" }) do add(inv, t) end
end)

local RV_KIT = {
    "NomadBedding.DownQuiltOliveGray", "NomadBedding.SleepingPad",
    "CampingChairsPrototype.HighQualityChairFolded",
    "CampingStovePrototype.CampingStove", "Base.PropaneTank",
    "NomadicCoolerPrototype.NomadicCooler", "NomadicCoolerPrototype.IcePack", "NomadicCoolerPrototype.IcePack",
    "Base.NomadCampingLantern",
    "Base.Pot", "Base.Kettle",
    "Base.FishingRod", "Base.FishingLine", "Base.HandAxe", "Base.Tarp", "Base.Rope",
    "Base.Wrench", "Base.LugWrench", "Base.TirePump", "Base.JerryCan",
}

local function storage(vehicle)
    local part = nil
    pcall(function() part = vehicle:getPartById("TruckBed") end)
    return part
end

-- Base.86bounder: the '86 Fleetwood Bounder of RVs Heavy Duty & Trailers (Workshop 3773998539)
R.registerVehicle(KEY, {
    script = "Base.86bounder",
    length = 9, width = 4,
    message = "Your RV is parked nearby. Keys are in your pocket.",
    fill = function(vehicle, trailer, player)
        local bed = storage(vehicle)
        local okR, errR = pcall(function() vehicle:repair() end)
        if not okR then log("repair failed: " .. tostring(errR)) end
        local c = nil
        pcall(function() c = bed and bed:getItemContainer() end)
        if not c then log("no RV storage found; RV kit not given") return end
        local n = 0
        local function put(fullType)
            local item = add(c, fullType)[1]
            if item then
                n = n + 1
                if isServer and isServer() and sendAddItemToContainer then
                    pcall(function() sendAddItemToContainer(c, item) end)
                end
            end
            return item
        end
        for _, t in ipairs(RV_KIT) do put(t) end
        log("RV kit " .. n .. " of " .. #RV_KIT .. " items in the RV")
    end,
})
