RVFRoadworthy = RVFRoadworthy or {}
local R = RVFRoadworthy

R.VERSION = "0.2.0"
R.MODULE = "RVFRoadworthy"

-- brakes: "spring" = air brakes with spring parking brakes, "assisted" = hydraulic brakes with an air booster,
-- "electric" = worked by the tow vehicle. computer = the engine stores fault codes
R.KINDS = {
    coach = { brakes = "spring", engine = true, diesel = true, computer = true, house = true, exhaustFluid = true },
    semi = { brakes = "spring", engine = true, diesel = true, computer = true },
    bus = { brakes = "spring", engine = true, diesel = true },
    truck = { brakes = "spring", engine = true, diesel = true },
    armytruck = { brakes = "assisted", engine = true, diesel = true },
    semitrailer = { brakes = "spring", trailer = true },
    camper = { brakes = "electric", trailer = true, house = true },
    bigtrailer = { brakes = "electric", trailer = true },
    motorhome = { brakes = "hydraulic", engine = true, petrol = true, house = true },
    car = { brakes = "hydraulic", engine = true, petrol = true },
    pickup = { brakes = "hydraulic", engine = true, petrol = true },
    dieselpickup = { brakes = "hydraulic", engine = true, diesel = true },
    van = { brakes = "hydraulic", engine = true, petrol = true },
    dieselvan = { brakes = "hydraulic", engine = true, diesel = true },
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

local NOT_A_CAR = { "Burnt", "Trailer", "amgeneral", "CUCV", "oshkosh", "manKat", "commando", "bushmaster", "lockMart", "gage", "Ferret",
    "ford8N", "[Tt]ractor", "[Bb]icycle", "[Ff]orklift", "pierceArrow", "CME550" }
local PICKUPS = { "Pick[Uu]p", "OffRoad", "SUV", "[Jj]eep", "Ranger", "F350", "[Bb]ronco", "Suburban", "Kseries", "S10", "Hilux", "Tacoma", "4Runner",
    "Cruiser", "powerWagon", "[Tt]rooper", "[Dd]efender", "range$" }
local VANS = { "Van", "van", "E150", "[Aa]mbulance" }

local function oneOf(patterns, name)
    for _, pattern in ipairs(patterns) do
        if string.find(name, pattern) then return true end
    end
    return false
end

-- Step vans and ambulances of the time: the first mostly had a 3.9 four, the second nearly all a 7.3 V8, both diesels
local DIESEL_VANS = { "^StepVan", "^VanAmbulance" }

function R.petrolKind(name)
    if oneOf(NOT_A_CAR, name) then return nil end
    if oneOf(DIESEL_VANS, name) then return "dieselvan" end
    return oneOf(PICKUPS, name) and "pickup" or oneOf(VANS, name) and "van" or "car"
end

local known = {}

local function find(vehicle, name)
    local kind = R.kindOfName(name, vehicle:getPartById("airBrake") ~= nil)
    if kind or not R.enginesOurs() or not vehicle:getPartById("Engine") or not vehicle:getPartById("GasTank") then return kind end
    return R.petrolKind(name)
end

local function burnsDiesel(vehicle)
    local state = vehicle:getModData().RVFRoadworthy
    return state ~= nil and state.engine ~= nil and state.engine.diesel == true
end

function R.kindOf(vehicle)
    local name = vehicle:getScript():getName()
    if known[name] == nil then known[name] = find(vehicle, name) or false end
    local kind = known[name] or nil
    return kind == "pickup" and burnsDiesel(vehicle) and "dieselpickup" or kind
end

function R.hasAir(kind)
    local brakes = kind and R.KINDS[kind].brakes
    return brakes == "spring" or brakes == "assisted"
end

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

-- The rules for this vehicle's engine; nil while they are another mod's business
function R.engineOf(kind)
    if not R.enginesOurs() then return nil end
    return R.KINDS[kind].diesel and R.Engine or R.KINDS[kind].petrol and R.Petrol or nil
end
