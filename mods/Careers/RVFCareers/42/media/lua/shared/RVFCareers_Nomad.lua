require "RVFCareers_Spawn"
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

local function log(s) print("[RVFCareers] nomad: " .. tostring(s)) end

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

-- What comes with every nomad's vehicle, by where a home on wheels keeps it
R.NOMAD_KIT = {
    { "bedding", "NomadBedding.DownQuiltOliveGray", "NomadBedding.SleepingPad" },
    { "kitchen", "Base.Pot", "Base.Kettle" },
    { "camping", "CampingChairsPrototype.HighQualityChairFolded", "CampingStovePrototype.CampingStove", "Base.PropaneTank",
      "NomadicCoolerPrototype.NomadicCooler", "NomadicCoolerPrototype.IcePack", "NomadicCoolerPrototype.IcePack",
      "Base.NomadCampingLantern", "Base.FishingRod", "Base.FishingLine" },
    { "tools", "Base.HandAxe", "Base.Tarp", "Base.Rope", "Base.Wrench", "Base.LugWrench", "Base.TirePump", "Base.JerryCan" },
}

-- spec.storage: the part ids the kit goes into, one list for all of it or one for each group (bedding = {...}, ...)
R.fills[KEY] = function(vehicle, trailer, player, spec)
    local okR, errR = pcall(R.repair, vehicle, spec)
    if not okR then log("repair failed: " .. tostring(errR)) end
    local n, all = 0, 0
    for _, group in ipairs(R.NOMAD_KIT) do
        local parts = spec.storage[group[1]] or spec.storage
        for i = 2, #group do
            all = all + 1
            local ok, item = pcall(R.stow, vehicle, parts, group[i])
            if ok and item then n = n + 1 elseif not ok then log(group[i] .. " not stowed: " .. tostring(item)) end
        end
    end
    log("kit: " .. n .. " of " .. all .. " items in the " .. spec.script)
end

-- '86 Fleetwood Bounder of RVs Heavy Duty & Trailers (Workshop 3773998539)
R.registerVehicle(KEY, {
    script = "Base.86bounder", length = 9, width = 4,
    storage = { "TruckBed" },
})
-- The two motorhomes you can walk around in of Nomad RV and Dale RV (Workshop 3820158673)
R.registerVehicle(KEY, {
    script = "Base.GridRV", length = 11, width = 5,
    extras = { "^RVArmor", "^RVRack" },
    storage = { "RVBayLeftRear", "RVBayLeftFront", "RVBayRightRear", "RVBayRightFront" },
})
R.registerVehicle(KEY, {
    script = "Base.DaleChieftainRV", length = 11, width = 5,
    extras = { "^RVArmor", "^RVRack", "^GRDaleAwning" },
    storage = { "DaleRearLocker", "DaleLockerLeftMidRear", "DaleLockerLeftMidFront", "DaleLockerLeftFront", "DaleLockerRightMid",
                "DaleLockerRightFront" },
})

-- The sandbox setting's choices after its first, "a different one each time". The coaches come from Trevor's RV's and
-- friends, which adds them to the list itself
local CHOICES = { "Base.86bounder", "Base.GridRV", "Base.DaleChieftainRV", "Base.TRV_TourCoach", "Base.TRV_TourCoachLodge" }

R.wanted[KEY] = function()
    local settings = SandboxVars and SandboxVars.RVFCareers
    return settings and CHOICES[(tonumber(settings.NomadRig) or 1) - 1]
end
