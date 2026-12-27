require "RVFBody/Content"
local B = RVFBody

B.CORPSE_IMPLANT_KEY = "RVFBodyImplant"
B.CORPSE_SEARCHED_KEY = "RVFBodySearched"
B.CORPSE_ROLLED_KEY = "RVFBodyRolled"
B.ZOMBIE_FAULT_CHANCE = 35
B.CUT_DAMAGE = 40

local PATIENT = { "RVFBody.SyntheticHeart", "RVFBody.RespiratorLungs", "RVFBody.FiltrationLiver", "RVFBody.DialysisKidneys",
    "RVFBody.SpinalDampener", "RVFBody.PainEditor", "RVFBody.NeuralRegulator", "RVFBody.BoneLacing", "RVFBody.OpticImplant",
    "RVFBody.AudioEnhancer" }
local STAFF = { "RVFBody.OpticImplant", "RVFBody.MemoryChip", "RVFBody.NeuralRegulator", "RVFBody.ThreatLens",
    "RVFBody.AudioEnhancer", "RVFBody.ChargePort" }
local SOLDIER = { "RVFBody.SubdermalArmour", "RVFBody.BoneLacing", "RVFBody.ClottingNanites", "RVFBody.PainEditor",
    "RVFBody.ZoomOptic", "RVFBody.ThreatLens", "RVFBody.NoiseDampener", "RVFBody.LoadSpine", "RVFBody.SecondHeart",
    "RVFBody.KineticCore" }
local AGENT = { "RVFBody.ThreatLens", "RVFBody.AudioEnhancer", "RVFBody.NoiseDampener", "RVFBody.MemoryChip",
    "RVFBody.NeuralRegulator", "RVFBody.ZoomOptic", "RVFBody.PainEditor" }
local SURVIVOR = { "RVFBody.KineticCore", "RVFBody.MetabolicCell", "RVFBody.ChargePort", "RVFBody.PainEditor",
    "RVFBody.ClottingNanites", "RVFBody.LoadSpine" }

B.ZOMBIE_POOLS = {
    patient = { chance = 4, items = PATIENT, tiers = { { "crude", 20 }, { "replacement", 65 }, { "medical", 100 } } },
    staff = { chance = 2, items = STAFF, tiers = { { "medical", 100 } } },
    soldier = { chance = 3, items = SOLDIER, tiers = { { "prototype", 15 }, { "military", 100 } } },
    militia = { chance = 3, items = SOLDIER, tiers = { { "crude", 30 }, { "military", 100 } } },
    agent = { chance = 10, items = AGENT, tiers = { { "prototype", 40 }, { "military", 100 } } },
    survivor = { chance = 2, items = SURVIVOR, tiers = { { "crude", 50 }, { "replacement", 75 }, { "medical", 100 } } },
}

B.ZOMBIE_OUTFITS = {
    HospitalPatient = "patient", HospitalPatientBathrobe = "patient",
    Doctor = "staff", Nurse = "staff", Pharmacist = "staff", AmbulanceDriver = "staff",
    ArmyCamoDesert = "soldier", ArmyCamoGreen = "soldier", ArmyInstructor = "soldier", ArmyServiceUniform = "soldier",
    Ghillie = "soldier",
    PrivateMilitia = "militia",
    Agent = "agent",
}

function B.zombiePool(outfit)
    if type(outfit) ~= "string" then return nil end
    local id = B.ZOMBIE_OUTFITS[outfit]
    if not id and outfit:find("^Survivalist") and (outfit:find("_Mid$") or outfit:find("_Late$")) then id = "survivor" end
    return id and B.ZOMBIE_POOLS[id]
end

function B.rollZombieImplant(outfit, scale)
    local pool = B.zombiePool(outfit)
    if not pool or (scale or 0) <= 0 or ZombRand(1000) >= pool.chance * 10 * scale then return nil end
    local fullType = pool.items[ZombRand(#pool.items) + 1]
    if not B.implants[fullType] then return nil end
    local r, tier = ZombRand(100), "medical"
    for _, t in ipairs(pool.tiers) do
        if r < t[2] then
            tier = t[1]
            break
        end
    end
    tier = B.tierOf(B.implants[fullType], tier)
    local cond = 30 + ZombRand(61)
    local fault = ZombRand(100) < B.ZOMBIE_FAULT_CHANCE * B.TIERS[tier].faults and B.FAULTS[ZombRand(#B.FAULTS) + 1] or nil
    return { item = fullType, tier = tier, cond = cond, fault = fault }
end

function B.canDissect(tools)
    return tools.scalpel ~= nil or tools.kit ~= nil
end

function B.dissectChance(character, tools)
    local c = 40 + 6 * character:getPerkLevel(Perks.Doctor) + 2 * character:getPerkLevel(Perks.Electricity)
        + (tools.kitBonus or 0) + B.sandbox("SurgeryBonus", 0)
    return math.max(10, math.min(95, c))
end

function B.corpseData(body)
    return body and body:hasModData() and body:getModData() or nil
end
