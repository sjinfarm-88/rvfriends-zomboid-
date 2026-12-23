require "RVFHandheld/Sites"

local H = RVFHandheld
local Freight = {}
H.Freight = Freight

Freight.SENDERS = { "fuel", "relief", "farmers", "dispatch", "campus", "wreckers", "watch" }

-- rate 1 = a plain van load. perks: any one of them opens these loads
Freight.GOODS = {
    { id = "groceries", from = { "warehouse", "food" }, to = { "food", "diner", "church" }, unit = "Carton", sender = "dispatch" },
    { id = "drinks", from = { "warehouse", "food" }, to = { "diner" }, unit = "Carton", sender = "dispatch" },
    { id = "produce", from = { "farm" }, to = { "food", "diner" }, unit = "FreightSack", sender = "farmers", rate = 1.1, days = 1 },
    { id = "feed", from = { "hardware", "warehouse" }, to = { "farm" }, unit = "FreightSack", sender = "farmers" },
    { id = "hardware", from = { "warehouse" }, to = { "hardware", "garage", "farm" }, unit = "Carton", sender = "dispatch" },
    { id = "carparts", from = { "warehouse", "garage" }, to = { "garage" }, unit = "Carton", sender = "wreckers" },
    { id = "mail", from = { "post" }, to = { "post", "police", "church" }, unit = "FreightSack", sender = "dispatch" },
    { id = "books", from = { "study", "post" }, to = { "study", "church" }, unit = "Carton", sender = "campus" },
    { id = "gasoline", from = { "fuel" }, to = { "garage", "farm", "police" }, unit = "FreightDrum", sender = "fuel", rate = 1.6, fragile = 2, perks = { "haul-c0" } },
    { id = "propane", from = { "fuel", "hardware" }, to = { "diner", "church", "farm" }, unit = "FreightDrum", sender = "fuel", rate = 1.6, fragile = 2, perks = { "haul-c0" } },
    { id = "medicine", from = { "medical" }, to = { "medical", "church", "police" }, unit = "FreightCooler", sender = "relief", rate = 1.6, fragile = 1.5, days = 1,
        perks = { "haul-c0", "medic-c0" } },
    { id = "samples", from = { "farm", "medical" }, to = { "study" }, unit = "FreightCooler", sender = "campus", rate = 1.5, fragile = 1.5, perks = { "prof-c1" } },
    { id = "machines", from = { "warehouse" }, to = { "garage", "farm", "hardware", "study" }, unit = "FreightPallet", sender = "wreckers", rate = 1.5, perks = { "haul-c1" } },
}

Freight.SIZES = {
    S = { units = 3, pay = 0.7, pallets = 1 }, M = { units = 8, pay = 1, pallets = 2 },
    L = { units = 20, pay = 1.7, pallets = 5 }, XL = { units = 44, pay = 2.6, pallets = 12 },
}
Freight.SIZE_ORDER = { "S", "M", "L", "XL" }
Freight.UNIT_WEIGHT = { Carton = 15, FreightSack = 15, FreightDrum = 20, FreightCooler = 10, FreightPallet = 60 }

-- worth = what one piece pays
Freight.WANTED = {
    { id = "bandages", to = { "medical", "church" }, items = { "Base.Bandage", "Base.AlcoholBandage" }, count = 12, worth = 7, sender = "relief" },
    { id = "germs", to = { "medical" }, items = { "Base.Disinfectant", "Base.AlcoholWipes" }, count = 4, worth = 24, sender = "relief" },
    { id = "vitamins", to = { "medical", "study" }, items = { "Base.PillsVitamins", "Base.Pills" }, count = 5, worth = 18, sender = "relief" },
    { id = "antibiotics", to = { "medical" }, items = { "Base.Antibiotics" }, count = 2, worth = 90, sender = "relief", perks = { "medic-c0" } },
    { id = "stitches", to = { "medical" }, items = { "Base.SutureNeedle" }, count = 4, worth = 45, sender = "relief", perks = { "medic-c0" } },
    { id = "cans", to = { "church", "diner", "police" }, items = { "Base.TinnedBeans", "Base.TinnedSoup", "Base.CannedChili", "Base.CannedCorn", "Base.CannedTomato2" },
        count = 10, worth = 9, sender = "farmers" },
    { id = "staples", to = { "diner", "church" }, items = { "Base.Rice", "Base.Pasta", "Base.Coffee2", "Base.Sugar" }, count = 6, worth = 14, sender = "farmers" },
    { id = "bedding", to = { "church" }, items = { "Base.Sheet", "Base.Pillow" }, count = 8, worth = 9, sender = "relief" },
    { id = "shells", to = { "police", "farm" }, items = { "Base.ShotgunShellsBox", "Base.Bullets9mmBox" }, count = 4, worth = 38, sender = "watch" },
    { id = "nails", to = { "hardware", "farm", "church" }, items = { "Base.NailsBox", "Base.ScrewsBox" }, count = 4, worth = 26, sender = "farmers" },
    { id = "lumber", to = { "farm", "church", "hardware" }, items = { "Base.Plank" }, count = 20, worth = 6, sender = "farmers" },
    { id = "carbattery", to = { "garage" }, items = { "Base.CarBattery1", "Base.CarBattery2", "Base.CarBattery3" }, count = 2, worth = 60, sender = "wreckers" },
    { id = "gascans", to = { "fuel" }, items = { "Base.PetrolCan", "Base.JerryCan" }, count = 3, worth = 35, sender = "fuel" },
    { id = "engineparts", to = { "garage" }, items = { "Base.EngineParts" }, count = 10, worth = 11, sender = "wreckers" },
    { id = "metal", to = { "garage", "farm" }, items = { "Base.SheetMetal", "Base.MetalPipe" }, count = 8, worth = 14, sender = "wreckers" },
    { id = "batteries", to = { "police", "church" }, items = { "Base.Battery" }, count = 12, worth = 8, sender = "watch" },
    { id = "reading", to = { "study" }, items = { "Base.Book", "Base.Notebook" }, count = 10, worth = 8, sender = "campus" },
    { id = "specimens", to = { "study" }, items = { "Base.Specimen_Minerals", "Base.Specimen_Insects", "Base.Specimen_Beetles", "Base.Specimen_Butterflies",
        "Base.Specimen_Centipedes", "Base.Specimen_Octopus", "Base.Specimen_Brain" }, count = 2, worth = 140, sender = "campus", perks = { "prof-c1" } },
}
Freight.CLEAR = { to = { "food", "fuel", "garage", "church", "study", "medical", "diner", "police" }, counts = { 10, 20, 35 }, worth = 7, sender = "watch" }
Freight.TOW = { from = { "food", "diner", "church", "study", "farm", "post" }, to = { "garage" }, sender = "wreckers", rate = 2.2, perks = { "haul-c1" },
    vehicles = { "Base.CarNormal", "Base.SmallCar", "Base.CarStationWagon", "Base.PickUpTruck", "Base.SUV", "Base.Van", "Base.ModernCar" } }
Freight.MOST_HELD = 3
Freight.LENT_TRUCKS = { "Base.StepVan", "Base.Van" }

-- What comes back in a thank-you parcel, and what a broken seal gives
Freight.LOOT = {
    fuel = { "Base.PropaneTank", "Base.PetrolCan", "Base.Matches", "Base.Lighter" },
    relief = { "Base.Bandage", "Base.AlcoholWipes", "Base.Pills", "Base.PillsVitamins", "Base.Disinfectant", "Base.Antibiotics" },
    farmers = { "Base.TinnedBeans", "Base.Rice", "Base.Pasta", "Base.PeanutButter", "Base.BeefJerky", "Base.CarrotSeed", "Base.PotatoSeed" },
    dispatch = { "Base.TinnedSoup", "Base.CannedChili", "Base.Coffee2", "Base.DuctTape", "Base.WaterBottle", "Base.Soap2", "Base.CigarettePack" },
    campus = { "Base.Notebook", "Base.Book", "Base.Battery", "Base.Pencil", "Base.WalkieTalkie2" },
    wreckers = { "Base.EngineParts", "Base.SheetMetal", "Base.LugWrench", "Base.TirePump", "Base.DuctTape", "Base.Jack" },
    watch = { "Base.ShotgunShellsBox", "Base.Bullets9mmBox", "Base.BeefJerky", "Base.Battery", "Base.Candle" },
}

local BASE_PAY, PAY_PER_MILE = 25, 32
local XP_BASE, XP_PER_MILE = 120, 80
local RUSH_PAY, LENT_PAY, RIG_BONUS = 1.4, 0.5, 0.4
local WORST_LATE, HOURS_LATE_LEFT = 0.5, 24
local HOURS_BASE, HOURS_PER_MILE, RUSH_HOURS = 24, 4, 0.4

local function byId(list)
    local out = {}
    for _, entry in ipairs(list) do out[entry.id] = entry end
    return out
end

Freight.goodsById, Freight.wantedById = byId(Freight.GOODS), byId(Freight.WANTED)

local function round5(amount)
    return math.floor(amount / 5 + 0.5) * 5
end

function Freight.units(goods, size)
    return goods.unit == "FreightPallet" and Freight.SIZES[size].pallets or Freight.SIZES[size].units
end

function Freight.haulPay(goods, size, miles, rush, lent)
    local pay = (BASE_PAY + PAY_PER_MILE * miles * (goods.rate or 1)) * Freight.SIZES[size].pay
    return round5(pay * (rush and RUSH_PAY or 1) * (lent and LENT_PAY or 1))
end

function Freight.haulXp(size, miles)
    return round5((XP_BASE + XP_PER_MILE * miles) * Freight.SIZES[size].pay)
end

function Freight.errandPay(count, worth)
    return round5(count * worth)
end

function Freight.towPay(miles)
    return round5(BASE_PAY + PAY_PER_MILE * miles * Freight.TOW.rate)
end

function Freight.hoursToDo(miles, rush, days)
    return math.floor((HOURS_BASE * (days or 2) + HOURS_PER_MILE * miles) * (rush and RUSH_HOURS or 1))
end

-- How much of the pay is left when the job comes in now: 1 on time, down to half a day later, 0 after that
function Freight.lateShare(due, now)
    local late = now - due
    if late <= 0 then return 1 end
    if late >= HOURS_LATE_LEFT then return 0 end
    return 1 - (1 - WORST_LATE) * late / HOURS_LATE_LEFT
end

function Freight.trustShare(trust)
    return 0.9 + trust / 500
end

function Freight.payNow(job, bonuses, trust, now)
    local pay = job.pay * Freight.lateShare(job.due or now, now) * Freight.trustShare(trust or 50)
    pay = pay * (1 + (bonuses.jobPay or 0))
    if job.kind == "haul" then
        pay = pay * (job.condition or 100) / 100
        if not job.lent then pay = pay * (1 + (bonuses.ownRig or 0) * RIG_BONUS) end
    end
    return round5(pay)
end

function Freight.missingPerk(job, ranks)
    if not job.perks then return nil end
    for _, id in ipairs(job.perks) do
        if (ranks[id] or 0) > 0 then return nil end
    end
    return job.perks[1]
end

-- Returns nil when the job can be taken, or why not: "perk" (+ perk id), "lent", "many", "gone", "trust"
function Freight.lock(job, ranks, held, trust)
    if job.state ~= "open" then return "gone" end
    local perk = Freight.missingPerk(job, ranks)
    if perk then return "perk", perk end
    if job.lent and (ranks["haul-k1"] or 0) > 0 then return "lent" end
    if job.minTrust and (trust or 50) < job.minTrust then return "trust", job.minTrust end
    if held >= Freight.MOST_HELD then return "many" end
    return nil
end
