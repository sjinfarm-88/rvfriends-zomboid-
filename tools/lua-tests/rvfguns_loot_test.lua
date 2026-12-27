local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded = {}
function require(name)
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end

local missing = {}
ScriptManager = { instance = { getItem = function(_, name) return not missing[name] and {} or nil end } }

local LootTables = require("RVFGuns/LootTables")
local LootSwap = require("RVFGuns/LootSwap")
local Places = require("RVFGuns/Places")

local function near(a, b) return math.abs((a or 0) - b) < 1e-6 end
local function weightOf(items, name)
    local sum = 0
    for i = 1, #items, 2 do
        if items[i] == name then sum = sum + items[i + 1] end
    end
    return sum
end
local function matching(items, one, other)
    local sum = 0
    for i = 1, #items, 2 do
        if items[i]:find(one) or items[i]:find(other) then sum = sum + items[i + 1] end
    end
    return sum
end
local function kindWeight(items, kind)
    local sum = 0
    for _, gun in pairs(LootTables.guns) do
        local short = gun.item:gsub("^Base%.", "")
        if gun.kind == kind then sum = sum + weightOf(items, gun.item) + (short ~= gun.item and weightOf(items, short) or 0) end
    end
    return sum
end

for place, kinds in pairs(LootTables.shares) do
    for kind, shares in pairs(kinds) do
        local sum = 0
        for _, share in pairs(shares) do sum = sum + share end
        if math.abs(sum - 1) > 0.002 then check(place .. " " .. kind .. " adds up to one", false) end
    end
end
check("every gun of ours can be found", (function()
    local found = {}
    for _, gun in pairs(LootTables.guns) do found[gun.item] = true end
    for _, extras in pairs(LootTables.extras) do for item in pairs(extras) do found[item] = true end end
    for item in pairs(require("RVFGuns/Catalog").guns) do
        if item:find("^RVFGuns") and not found[item] then return false end
    end
    return true
end)())
local SCRIPTS = { "items", "new_guns", "ammo", "ammo_crates", "explosives", "care_items" }
local written = {}
for _, name in ipairs(SCRIPTS) do
    local script = assert(io.open("mods/Weapons/RVFGuns/42/media/scripts/rvfguns_" .. name .. ".txt"))
    local module
    for line in script:lines() do
        module = line:match("^module (%w+)") or module
        local item = line:match("^%s+item (%S+)")
        if item then written[module .. "." .. item] = true end
    end
    script:close()
end
check("every item of ours in the loot is written in a script", (function()
    local missing = {}
    local function need(item) if item and item:find("^RVFGuns") and not written[item] then missing[#missing + 1] = item end end
    for _, gun in pairs(LootTables.guns) do
        need(gun.item)
        need(gun.magazine)
        for _, pack in ipairs({ "Round", "Box", "Carton", "Crate" }) do need(gun.calibre and "RVFGuns." .. pack .. "_" .. gun.calibre) end
    end
    for _, extras in pairs(LootTables.extras) do for item in pairs(extras) do need(item) end end
    if #missing > 0 then print("missing: " .. table.concat(missing, " ")) end
    return #missing == 0
end)())
check("every gun that can be found has rounds on some shelf", (function()
    local sold = {}
    local function sell(byKind)
        for _, shares in pairs(byKind or {}) do
            for id in pairs(shares) do
                local gun = LootTables.guns[id]
                if gun then sold[gun.calibre or gun.ammo] = true end
            end
        end
    end
    for _, place in ipairs({ "store", "army", "police", "swat" }) do
        sell(LootTables.shares[place])
        sell(LootTables.roundsOnly and LootTables.roundsOnly[place])
    end
    local without = {}
    for _, place in pairs(LootTables.shares) do
        for _, shares in pairs(place) do
            for id in pairs(shares) do
                local gun = LootTables.guns[id]
                if gun and not sold[gun.calibre or gun.ammo] then without[#without + 1] = id end
            end
        end
    end
    if #without > 0 then print("no rounds for: " .. table.concat(without, " ")) end
    return #without == 0
end)())
check("every zombie weapon list has a known place", (function()
    for _, place in pairs(LootTables.zombiePlaces) do if not LootTables.shares[place] then return false end end
    for _, place in pairs(LootTables.vehiclePlaces) do if not LootTables.shares[place] then return false end end
    for _, place in pairs(Places.ofList) do if not LootTables.shares[place] then return false end end
    return true
end)())

ProceduralDistributions = { list = {
    BedroomSidetable = {
        items = { "CarKey", 2, "Pistol", 0.1, "Pistol3", 0.9, "Bullets9mmBox", 3, "9mmClip", 1 },
        junk = { items = { "IDcard", 1 } },
    },
    SecurityDesk = { items = { "Shotgun", 5 } },
    FirearmWeapons = { items = { "Shotgun", 4, "ShotgunSawnoff", 6 } },
    JudgeMattHassCounter = { junk = { items = { "Revolver_Long", 200 } } },
} }
VehicleDistributions = { PoliceTruckBed = { items = { "Pistol", 10, "Shotgun", 8 }, junk = {} } }
AttachedWeaponDefinitions = {
    handgunHolsterPolice = { weapons = { "Base.Pistol" } },
    handgunHolsterAnkle = { weapons = { "Base.Revolver_Short" } },
    meleeInBack_Bandit = { weapons = { "Base.Axe", "Base.Crowbar", "Base.Shotgun", "Base.DoubleBarrelShotgunSawnoff" } },
}
LootSwap.swapAll()

local bedroom = ProceduralDistributions.list.BedroomSidetable.items
check("a list holds as many guns as before", near(kindWeight(bedroom, "handgun"), 1))
check("by the shares of its place", near(weightOf(bedroom, "RVFGuns.M10") / weightOf(bedroom, "Base.Revolver_Short"), 0.1156 / 0.1651))
check("the rest of the list stays", weightOf(bedroom, "CarKey") == 2 and ProceduralDistributions.list.BedroomSidetable.junk.items[2] == 1)
check("as many boxes of rounds, now for the guns that lie there", near(matching(bedroom, "Box$", "%.Box_"), 3) 
    and near(weightOf(bedroom, "Base.Bullets38Box") / 3, weightOf(bedroom, "RVFGuns.M10") + weightOf(bedroom, "Base.Revolver_Short")))
check("no magazine is added or lost", near(matching(bedroom, "Clip$", "%.Mag_"), 1))
check("a kind without shares stays as it was", weightOf(ProceduralDistributions.list.SecurityDesk.items, "Base.Shotgun") == 5)
local survivor = ProceduralDistributions.list.FirearmWeapons.items
check("sawn-offs keep their own weight", weightOf(survivor, "ShotgunSawnoff") == 6 and near(kindWeight(survivor, "shotgun"), 4))
check("the judge keeps the revolvers", ProceduralDistributions.list.JudgeMattHassCounter.junk.items[2] == 200)
check("cars are swapped too", near(kindWeight(VehicleDistributions.PoliceTruckBed.items, "handgun"), 10)
    and weightOf(VehicleDistributions.PoliceTruckBed.items, "RVFGuns.M10") > 0)

local function times(weapons, name)
    local count = 0
    for _, weapon in ipairs(weapons) do if weapon == name then count = count + 1 end end
    return count
end
local police = AttachedWeaponDefinitions.handgunHolsterPolice.weapons
check("a police zombie can carry the Model 10", #police == 25 and times(police, "RVFGuns.M10") > times(police, "Base.Pistol"))
local bandit = AttachedWeaponDefinitions.meleeInBack_Bandit.weapons
check("other weapons on zombies are as common as before", #bandit == 100 and times(bandit, "Base.Axe") == 25
    and times(bandit, "Base.DoubleBarrelShotgunSawnoff") == 25)
check("the ankle holster stays as it is", #AttachedWeaponDefinitions.handgunHolsterAnkle.weapons == 1)

LootSwap.swapAll()
check("a second world start changes nothing", near(kindWeight(bedroom, "handgun"), 1) and #AttachedWeaponDefinitions.handgunHolsterPolice.weapons == 25)

LootTables.guns.TEST = { item = "RVFGuns.TEST", kind = "shotgun", calibre = "410" }
LootTables.shares.security.shotgun = { TEST = 1 }
local desk = { "Shotgun", 5, "ShotgunShellsBox", 2 }
ProceduralDistributions.list = { SecurityDesk = { items = desk } }
LootSwap.swapAll()
check("a gun of a new calibre brings boxes of its own rounds", weightOf(desk, "RVFGuns.TEST") == 5 and weightOf(desk, "RVFGuns.Box_410") == 2)
LootTables.guns.TEST = nil

local army = { "AssaultRifle", 10, "Pistol", 5 }
ProceduralDistributions.list = { ArmyStorageGuns = { items = army } }
LootSwap.swapAll()
LootSwap.swapAll()
check("army stores hold launchers on top of their rifles", near(weightOf(army, "RVFGuns.M79"), 0.4) and near(kindWeight(army, "rifle"), 10))

local shelf = { "CarKey", 2, "Bullets9mmBox", 30, "556Box", 20, "ShotgunShellsBox", 10, "Bullets9mmCarton", 1, "556Carton", 4,
    "9mmClip", 7, "M14Clip", 3 }
ProceduralDistributions.list = { GunStoreAmmunition = { items = shelf } }
LootSwap.swapAll()
local boxes, cartons, crates = matching(shelf, "Box$", "%.Box_"), matching(shelf, "Carton$", "%.Carton_"), matching(shelf, "%.Crate_", "%.Crate_")
check("a shelf of rounds holds as many boxes as before", near(boxes, 60) and weightOf(shelf, "CarKey") == 2)
check("with rounds for every gun of its place", weightOf(shelf, "RVFGuns.Box_22") > 0 and weightOf(shelf, "RVFGuns.Box_762x39") > 0)
check("by kind as before", near(weightOf(shelf, "Base.ShotgunShellsBox") + weightOf(shelf, "RVFGuns.Box_20ga"), 10))
check("magazines too", near(matching(shelf, "Clip$", "%.Mag_"), 10) and weightOf(shelf, "RVFGuns.Mag_G17_17") > 0)
check("a crate stands for two cartons", near(cartons + 2 * crates, 5) and near(crates, 0.5) and weightOf(shelf, "RVFGuns.Crate_556") > 0)
check("collectors find rounds for their AK-74 in a gun shop", weightOf(shelf, "RVFGuns.Box_545x39") > 0
    and weightOf(shelf, "RVFGuns.Mag_AK545_30") > 0 and weightOf(shelf, "RVFGuns.AK74") == 0)
local before = weightOf(shelf, "Base.Bullets357Box")
LootSwap.swapAll()
check("a second start leaves the shelf alone", weightOf(shelf, "Base.Bullets357Box") == before and near(matching(shelf, "%.Crate_", "%.Crate_"), 0.5))

missing["RVFGuns.M10"] = true
local items = { "Pistol", 1 }
ProceduralDistributions.list = { BedroomSidetable = { items = items } }
LootSwap.swapAll()
check("a gun that isn't installed never lands in a list", weightOf(items, "RVFGuns.M10") == 0 and near(kindWeight(items, "handgun"), 1))

print(failed == 0 and "RVF Guns loot: all passed" or ("RVF Guns loot: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
