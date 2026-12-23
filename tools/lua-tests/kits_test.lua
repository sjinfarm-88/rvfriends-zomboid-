local G = dofile("tools/lua-tests/game.lua")
require "RVFCareers_Semi"
require "RVFCareers_Nomad"
require "RVFCareers_Professor"
local R = RVFCareers

local function find(container, fullType)
    for _, item in ipairs(container.items) do
        if item.fullType == fullType then return item end
    end
    return nil
end

local driver = G.player({ profession = "rvf_semidriver" })
R.kits.rvf_semidriver(driver)
G.same(driver.inventory:types(),
    "Base.Toolbox_Mechanic Base.CarBatteryCharger Base.HandTorch Base.WalkieTalkie2 Base.JerryCan Base.Hat_BaseballCapKY",
    "Semi Truck Driver: what is in the pockets")
G.same(find(driver.inventory, "Base.Toolbox_Mechanic").inside:types(),
    "Base.Wrench Base.Screwdriver Base.LugWrench Base.Jack Base.ElectricWire Base.ElectronicsScrap Base.DuctTape",
    "Semi Truck Driver: what is in the toolbox")
G.same(find(driver.inventory, "Base.JerryCan").fluid.litres, 20, "Semi Truck Driver: the jerry can is full of petrol")

local nomad = G.player({ profession = "rvf_nomad" })
R.kits.rvf_nomad(nomad)
G.same(nomad.inventory:types(), "Base.Bag_BigHikingBag Base.HandTorch Base.WalkieTalkie3", "Nomad: what is in the pockets")
local bag = find(nomad.inventory, "Base.Bag_BigHikingBag").inside
G.same(bag:types(), "Base.Map Base.CompassDirectional Base.FirstAidKit_Camping Base.Multitool Base.Lighter Base.Matches "
    .. "Base.WaterPurificationTablets Base.Canteen", "Nomad: what is in the hiking bag")
local canteen = find(bag, "Base.Canteen").fluid
G.check(canteen.kind == "Water" and canteen.litres == canteen:getCapacity(), "Nomad: the canteen is filled with water")

local function outfit(script, bags, capacity)
    local ids = {}
    for id in pairs(bags) do ids[#ids + 1] = id end
    table.sort(ids)
    local rv = G.vehicle({ script = script, parts = ids })
    for _, part in ipairs(rv.parts) do
        part.item = bags[part.id] and G.item(bags[part.id]) or nil
        if part.item and part.item.inside then part.item.inside.capacity = capacity end
    end
    G.printed = {}
    local spec
    for _, one in ipairs(R.vehicles.rvf_nomad) do spec = one.script == script and one or spec end
    R.fills.rvf_nomad(rv, nil, nomad, spec)
    return function(id) return rv:getPartById(id).item and rv:getPartById(id).item.inside end, rv
end

local trunk = "Base.BigTrunk2"
local bounder, motorhome = outfit("Base.86bounder", { TruckBed = "Base.BigTrunk2" })
G.loot(motorhome)
local storage = bounder("TruckBed")
G.same(#storage.items, 20, "Nomad: the Bounder's storage gets the 20 things of the kit, and the game's loot leaves them there")
G.same(G.logged("nomad: kit: 20 of 20 items in the Base.86bounder"), 1, "Nomad: the log counts them")
G.same(find(storage, "Base.JerryCan").fluid.litres, 20, "Nomad: the jerry can in the RV is full of petrol")
G.same(#storage.sent, 0, "Nomad: single player sends no item")
G.server = true
G.same(#outfit("Base.86bounder", { TruckBed = "Base.BigTrunk2" })("TruckBed").sent, 20,
    "Nomad: a server sends each of the 20 to the players nearby")
G.server = false
outfit("Base.86bounder", { TruckBed = false })
G.same(G.logged("nomad: kit: 0 of 20 items in the Base.86bounder"), 1, "Nomad: an RV without its trunk gets no kit, and the log says so")

G.lacks = function(fullType) return not fullType:find("^Base%.") or fullType == "Base.NomadCampingLantern" end
G.same(outfit("Base.VanSeats_Space", { TruckBed = trunk })("TruckBed"):types(), "Base.SleepingBag_HighQuality_Brown_Packed Base.Pillow "
    .. "Base.Pot Base.Kettle Base.Mov_FoldingChair Base.FirewoodBundle Base.PropaneTank Base.Cooler Base.Lantern_Propane "
    .. "Base.FishingRod Base.FishingLine Base.HandAxe Base.Tarp Base.Rope Base.Wrench Base.LugWrench Base.TirePump Base.JerryCan",
    "Nomad: without the camping mods the painted van holds the game's own gear")
G.same(G.logged("nomad: kit: 18 of 18 items in the Base.VanSeats_Space"), 1, "Nomad: and the log counts only what the game has")
G.lacks = nil

local bay, grid = outfit("Base.GridRV", { RVBayLeftRear = trunk, RVBayLeftFront = trunk, RVBayRightRear = trunk, RVBayRightFront = trunk,
    RVArmorDoor = false, RVRack = false, TireFrontLeft = false }, 6)
G.same(#bay("RVBayLeftRear").items .. " " .. #bay("RVBayLeftFront").items .. " " .. #bay("RVBayRightRear").items .. " "
    .. #bay("RVBayRightFront").items, "6 6 6 2", "Nomad: a full bay hands on to the next one, nothing is given twice")
G.check(not grid:getPartById("RVArmorDoor").repaired and not grid:getPartById("RVRack").repaired
    and grid:getPartById("TireFrontLeft").repaired, "Nomad: tires and the like are made new, armour and the rack are not thrown in")
G.check(grid.rust == 0 and grid.blood.Front == 0 and grid.blood.Left == 0, "Nomad: no rust, no blood")

local inits = {}
VehicleUtils = { callLua = function(name, _, part) inits[#inits + 1] = name .. " " .. part.id end }
MSC = { EngineDebugRepair = { repairVehicle = function(v)
    for _, part in ipairs(v.parts) do part.item = part.item or G.item("Base.Fitted") end
    return true
end } }
local _, summer = outfit("Base.GridRV", { Engine = false, RVArmorDoor = false, RVRack = "Base.GridRVBikeCarrier", TireFrontLeft = false })
G.check(not summer:getPartById("Engine").repaired and summer:getPartById("TireFrontLeft").repaired,
    "Nomad: with Maskarad's Summer Car on, that mod repairs the engine and the game the rest")
G.check(summer:getPartById("RVArmorDoor").item == nil and table.concat(inits, ",") == "Test.Init RVArmorDoor",
    "Nomad: the armour its repair fits comes off again")
G.same(summer:getPartById("RVRack").item.fullType, "Base.GridRVBikeCarrier", "Nomad: a rack the RV came with stays")
MSC = nil

local professor = G.player({ profession = "rvf_professor" })
R.kits.rvf_professor(professor)
G.same(professor.inventory:types(), "Base.Briefcase Base.Glasses_Reading", "Professor: what is in the pockets")
local case = find(professor.inventory, "Base.Briefcase").inside
local first, second = case.items[4].fullType, case.items[5].fullType
G.check(case:types():find("^Base.Notebook Base.Pen Base.Pencil Base.Book%w+1 Base.Book%w+1$") ~= nil and first ~= second,
    "Professor: the briefcase holds a notebook, a pen, a pencil and two different skill books")

G.finish()
