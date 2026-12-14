local G = dofile("tools/lua-tests/game.lua")
require "RVFriendsCareers_Semi"
require "RVFriendsCareers_Nomad"
require "RVFriendsCareers_Professor"
local R = RVFCareers
local LONG_HAULER, PLACEHOLDER = { "Long Hauler" }, { "our placeholder" }
G.traits = { ["hydecojobfair:longhauler"] = LONG_HAULER, ["rvfriendscareers:rvf_longhauler2"] = PLACEHOLDER }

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
G.same(driver:hasTrait(LONG_HAULER), true, "Semi Truck Driver: has Job Fair's Long Hauler")

local nomad = G.player({ profession = "rvf_nomad" })
nomad.traits[PLACEHOLDER] = true
R.kits.rvf_nomad(nomad)
G.same(nomad.inventory:types(), "Base.Bag_BigHikingBag Base.HandTorch Base.WalkieTalkie3", "Nomad: what is in the pockets")
local bag = find(nomad.inventory, "Base.Bag_BigHikingBag").inside
G.same(bag:types(), "Base.Map Base.CompassDirectional Base.FirstAidKit_Camping Base.Multitool Base.Lighter Base.Matches "
    .. "Base.WaterPurificationTablets Base.Canteen", "Nomad: what is in the hiking bag")
local canteen = find(bag, "Base.Canteen").fluid
G.check(canteen.kind == "Water" and canteen.litres == canteen:getCapacity(), "Nomad: the canteen is filled with water")
G.check(nomad:hasTrait(LONG_HAULER) and not nomad:hasTrait(PLACEHOLDER), "Nomad: the placeholder trait becomes Long Hauler")

local function bounder(trunk)
    local rv = G.vehicle({ script = "Base.86bounder", parts = { "TruckBed" } })
    rv.parts[1].item = trunk and G.item(trunk) or nil
    G.printed = {}
    R.vehicles.rvf_nomad.fill(rv, nil, nomad)
    return rv.parts[1].item and rv.parts[1].item.inside
end

local storage = bounder("Base.BigTrunk2")
G.same(#storage.items, 20, "Nomad: the RV's storage gets the 20 things of the RV kit")
G.same(G.logged("nomad: RV kit 20 of 20 items in the RV"), 1, "Nomad: the log counts them")
G.same(find(storage, "Base.JerryCan").fluid.litres, 20, "Nomad: the jerry can in the RV is full of petrol")
G.same(#storage.sent, 0, "Nomad: single player sends no item")
G.server = true
G.same(#bounder("Base.BigTrunk2").sent, 20, "Nomad: a server sends each of the 20 to the players nearby")
G.server = false
bounder(nil)
G.same(G.logged("nomad: no RV storage found; RV kit not given"), 1, "Nomad: an RV without its trunk gets no kit, and the log says so")

local professor = G.player({ profession = "rvf_professor" })
R.kits.rvf_professor(professor)
G.same(professor.inventory:types(), "Base.Briefcase Base.Glasses_Reading", "Professor: what is in the pockets")
local case = find(professor.inventory, "Base.Briefcase").inside
local first, second = case.items[4].fullType, case.items[5].fullType
G.check(case:types():find("^Base.Notebook Base.Pen Base.Pencil Base.Book%w+1 Base.Book%w+1$") ~= nil and first ~= second,
    "Professor: the briefcase holds a notebook, a pen, a pencil and two different skill books")

G.finish()
