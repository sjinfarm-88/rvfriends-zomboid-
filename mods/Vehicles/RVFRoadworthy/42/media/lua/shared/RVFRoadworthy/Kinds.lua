RVFRoadworthy = RVFRoadworthy or {}
local R = RVFRoadworthy

R.VERSION = "0.1.0"
R.MODULE = "RVFRoadworthy"

-- brakes: "spring" = air brakes with spring parking brakes, "assisted" = hydraulic brakes with an air booster,
-- "electric" = small trailer brakes worked by the tow vehicle. Anything else brakes as the game has it.
-- computer = the engine stores fault codes
R.KINDS = {
    coach = { brakes = "spring", engine = true, diesel = true, computer = true, house = true },
    semi = { brakes = "spring", engine = true, diesel = true, computer = true },
    bus = { brakes = "spring", engine = true, diesel = true },
    truck = { brakes = "spring", engine = true, diesel = true },
    armytruck = { brakes = "assisted", engine = true, diesel = true },
    semitrailer = { brakes = "spring", trailer = true },
    camper = { brakes = "electric", trailer = true, house = true },
    bigtrailer = { brakes = "electric", trailer = true },
    motorhome = { brakes = "hydraulic", engine = true, house = true },
}

local NAMES = {
    { "Burnt", nil },
    { "^TRV_TourCoach", "coach" },
    { "^SemiTruck", "semi" }, { "^W900", "semi" }, { "^ATAPetyarbuilt", "semi" }, { "^MXMS_WS4900EX", "semi" },
    { "^1970whitefreightlinercoe", "semi" },
    { "^ATA%a+Bus$", "bus" }, { "^87fordB700", "bus" },
    { "^78amgeneralM", "armytruck" },
    { "^SemiTrailer", "semitrailer" }, { "^TrailerTSMega", "semitrailer" }, { "^TrailerM12[789]", "semitrailer" },
    { "^TrailerM747", "semitrailer" }, { "^TrailerM967", "semitrailer" }, { "^TrailerM1082", "semitrailer" },
    { "^TrailerM1095", "semitrailer" }, { "^TrailerISOcontainer", "semitrailer" }, { "^TrailerCME550", "semitrailer" },
    { "^Trailer54FlyingCloud", "camper" }, { "^Trailer61", "camper" }, { "^Trailer87Scamp", "camper" },
    { "^TrailerHome", "camper" }, { "^Trailercamperscamp", "camper" },
    { "^TrailerKI5cargoLarge", "bigtrailer" }, { "^TrailerKI5livestock", "bigtrailer" },
    { "^TrailerKI5utilityLarge", "bigtrailer" }, { "^Trailermovingbig", "bigtrailer" },
    { "^86bounder", "motorhome" }, { "^86econolinerv", "motorhome" }, { "^RollingRefuge", "motorhome" },
    { "^DaleChieftainRV", "motorhome" }, { "^GridRV", "motorhome" }, { "^ConstelarMotorhome", "motorhome" },
}

function R.kindOfName(name, hasAirBrakePart)
    for _, entry in ipairs(NAMES) do
        if string.find(name, entry[1]) then return entry[2] end
    end
    return hasAirBrakePart and "truck" or nil
end

local known = {}

function R.kindOf(vehicle)
    local name = vehicle:getScript():getName()
    if known[name] == nil then
        known[name] = R.kindOfName(name, vehicle:getPartById("airBrake") ~= nil) or false
    end
    return known[name] or nil
end

function R.hasAir(kind)
    local brakes = kind and R.KINDS[kind].brakes
    return brakes == "spring" or brakes == "assisted"
end

-- While one of these mods looks after the engines, ours keeps its hands off them
local ENGINE_MODS = { "MaskaradsSummerCar", "VehicleMaintenanceOverhaul" }
local ours

function R.enginesOurs()
    if ours == nil then
        ours = true
        for _, id in ipairs(ENGINE_MODS) do
            if getActivatedMods():contains(id) then ours = false end
        end
    end
    return ours
end

function R.ourDiesel(kind)
    return R.KINDS[kind].diesel == true and R.enginesOurs()
end
