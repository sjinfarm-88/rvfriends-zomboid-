require "RVFBody/Core"
local B = RVFBody

B.registerSlot("brain", { group = "head", part = "Head", critical = true, order = 1 })
B.registerSlot("eyes", { group = "head", part = "Head", critical = true, order = 2 })
B.registerSlot("ears", { group = "head", part = "Head", order = 3 })
B.registerSlot("heart", { group = "torso", part = "Torso_Upper", critical = true, order = 4 })
B.registerSlot("lungs", { group = "torso", part = "Torso_Upper", order = 5 })
B.registerSlot("liver", { group = "torso", part = "Torso_Lower", order = 6 })
B.registerSlot("kidneys", { group = "torso", part = "Torso_Lower", order = 7 })
B.registerSlot("stomach", { group = "torso", part = "Torso_Lower", order = 8 })
B.registerSlot("spine", { group = "torso", part = "Torso_Upper", order = 9 })
B.registerSlot("skin", { group = "torso", part = "Torso_Lower", order = 10 })
B.registerSlot("skeleton", { group = "torso", part = "Torso_Upper", order = 11 })
B.registerSlot("blood", { group = "torso", part = "Torso_Upper", order = 12 })
B.registerSlot("power", { group = "torso", part = "Torso_Lower", order = 13 })

B.registerImplant("RVFBody.OpticImplant", {
    slot = "eyes", kind = "cyber", drain = 1, wear = 0.02, load = 4, replaces = { sight = 1 },
    traits = { "base:nightvision" }, second = { traits = { "base:eagleeyed" } },
})
B.registerImplant("RVFBody.NeuralRegulator", {
    slot = "brain", kind = "cyber", drain = 1, wear = 0.02, load = 5, capacity = { consciousness = 5 },
    effects = { panicMul = 0.5, stress = 0.002 }, second = { effects = { painRelief = 1 } },
})
B.registerImplant("RVFBody.SyntheticHeart", {
    slot = "heart", kind = "cyber", drain = 2, wear = 0.02, load = 6, replaces = { pumping = 1 },
    effects = { endurance = 0.003 }, second = { effects = { enduranceLow = 0.003 } },
})
B.registerImplant("RVFBody.RespiratorLungs", {
    slot = "lungs", kind = "cyber", drain = 1, wear = 0.02, load = 4, replaces = { breathing = 1 },
    effects = { enduranceLow = 0.004 }, second = { effects = { endurance = 0.002 } },
})
B.registerImplant("RVFBody.FiltrationLiver", {
    slot = "liver", kind = "cyber", drain = 1, wear = 0.02, load = 4, replaces = { filtering = 0.6 },
    effects = { clear = { FOOD_SICKNESS = 2, POISON = 2, INTOXICATION = 1 } }, second = { traits = { "base:irongut" } },
})
B.registerImplant("RVFBody.SpinalDampener", {
    slot = "spine", kind = "cyber", drain = 1, wear = 0.02, load = 5, replaces = { moving = 0.5 },
    effects = { painRelief = 1 }, second = { traits = { "base:graceful" } },
})
B.registerImplant("RVFBody.ElvenEarGraft", {
    slot = "ears", kind = "bio", settleHours = 72, load = 1, capacity = { hearing = 10 },
    traits = { "base:keenhearing" },
})
B.registerImplant("RVFBody.ElvenEyeGraft", {
    slot = "eyes", kind = "bio", settleHours = 72, load = 1, capacity = { sight = 10 },
    traits = { "base:eagleeyed" },
})
B.registerImplant("RVFBody.RegenerativeGraft", {
    slot = "skin", kind = "bio", settleHours = 72, load = 2,
    traits = { "base:fasthealer" },
})

local function cyber(fullType, def)
    def.kind = "cyber"
    def.drain = def.drain or 1
    def.wear = def.wear or 0.02
    B.registerImplant(fullType, def)
end

local function grown(fullType, def)
    def.kind = "bio"
    def.settleHours = def.settleHours or 72
    B.registerImplant(fullType, def)
end

cyber("RVFBody.ZoomOptic", { slot = "eyes", drain = 2, load = 4, replaces = { sight = 1 }, traits = { "base:eagleeyed" }, second = { traits = { "base:nightvision" } } })
cyber("RVFBody.ThreatLens", { slot = "eyes", load = 3, capacity = { sight = 5 }, effects = { threatLens = 1 }, second = { traits = { "base:eagleeyed" } } })
cyber("RVFBody.AudioEnhancer", { slot = "ears", load = 3, replaces = { hearing = 1 }, traits = { "base:keenhearing" }, second = { effects = { panicMul = 0.8 } } })
cyber("RVFBody.NoiseDampener", { slot = "ears", load = 2, effects = { panicMul = 0.7 }, second = { effects = { stress = 0.001 } } })
cyber("RVFBody.MemoryChip", { slot = "brain", load = 5, capacity = { consciousness = 5 }, traits = { "base:fastlearner" }, second = { traits = { "base:fastreader" } } })
cyber("RVFBody.PainEditor", { slot = "brain", load = 4, effects = { painCapMul = 0.6, painRelief = 2 }, second = { effects = { panicMul = 0.8 } } })
cyber("RVFBody.SecondHeart", { slot = "heart", drain = 2, load = 7, capacity = { pumping = 10 }, effects = { secondHeart = 1 }, second = { effects = { endurance = 0.002 } } })
cyber("RVFBody.ToxinFilter", { slot = "lungs", load = 3, capacity = { breathing = 5 }, effects = { clear = { FOOD_SICKNESS = 1 } }, second = { effects = { enduranceLow = 0.002 } } })
cyber("RVFBody.DialysisKidneys", { slot = "kidneys", load = 4, replaces = { filtering = 0.4 }, traits = { "base:lowthirst" }, second = { effects = { clear = { POISON = 1 } } } })
grown("RVFBody.BioStomach", { slot = "stomach", load = 1, capacity = { digestion = 15 }, traits = { "base:irongut" } })
grown("RVFBody.NutrientSac", { slot = "stomach", load = 1, capacity = { digestion = 10 }, traits = { "base:lighteater" } })
cyber("RVFBody.LoadSpine", { slot = "spine", drain = 2, load = 6, replaces = { moving = 0.5 }, effects = { carry = 3 }, second = { effects = { painRelief = 1 } } })
cyber("RVFBody.SubdermalArmour", { slot = "skin", drain = 0, load = 6, wornItem = "RVFBody.SubdermalPlating", second = { traits = { "base:thickskinned" } } })
grown("RVFBody.BarkskinGraft", { slot = "skin", load = 1, traits = { "base:thickskinned" } })
cyber("RVFBody.BoneLacing", { slot = "skeleton", load = 5, capacity = { moving = 5, manipulation = 5 }, effects = { fractureHeal = 1 }, second = { effects = { carry = 1 } } })
cyber("RVFBody.ClottingNanites", { slot = "blood", load = 3, capacity = { pumping = 5 }, effects = { clotting = 1 }, second = { traits = { "base:fasthealer" } } })
grown("RVFBody.MarrowGraft", { slot = "blood", load = 1, capacity = { pumping = 5 }, effects = { bloodRegen = 1 } })
cyber("RVFBody.KineticCore", { slot = "power", drain = 0, load = 3, source = "walk" })
cyber("RVFBody.MetabolicCell", { slot = "power", drain = 0, load = 3, source = "food" })
cyber("RVFBody.ChargePort", { slot = "power", drain = 0, load = 2, source = "port" })

B.FAULTS = { "leak", "twitch", "static" }

B.REPAIR_KIT_TYPE = "ImplantRepairKit"
B.BLOOD_BAG_EMPTY_TYPE = "BloodBagEmpty"
B.BLOOD_BAG_FULL_TYPE = "RVFBody.BloodBag"
B.ANTI_REJECTION_TYPE = "AntiRejectionPills"

local COMMON_UNLOCKS = { { 3, "base:graceful" }, { 5, "base:inconspicuous" }, { 7, "base:eagleeyed" }, { 10, "base:fasthealer" } }

local function unlockList(def)
    local born = {}
    for _, t in ipairs(def.gifts or {}) do born[t] = true end
    local list = {}
    for _, u in ipairs(COMMON_UNLOCKS) do
        if not born[u[2]] then table.insert(list, u) end
    end
    for _, u in ipairs(def.extraUnlocks or {}) do table.insert(list, u) end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    return list
end

local function registerElf(id, def)
    def.trait = "rvfbody:" .. id
    def.elven = true
    def.unlocks = unlockList(def)
    local strength = def.strength or 1
    def.capacity = { sight = 10 * strength, hearing = 10 * strength }
    def.atLevel = function(level, branchId)
        local traits = {}
        for _, u in ipairs(def.unlocks) do
            if level >= u[1] then table.insert(traits, u[2]) end
        end
        for _, b in ipairs(def.branches or {}) do
            if b.id == branchId then
                for _, t in ipairs(b.traits or {}) do table.insert(traits, t) end
            end
        end
        local slow = 1 - 0.02 * level * strength
        return { hungerMul = slow, thirstMul = slow, panicMul = 1 - 0.05 * level * strength }, traits
    end
    B.registerHeritage(id, def)
end

registerElf("highelf", {
    cost = 7, gifts = { "base:keenhearing", "base:nightvision", "base:needslesssleep", "base:fastlearner", "base:fastreader" },
    maxLevel = 10, noImplants = true, drawback = "fading", reverie = true,
    extraUnlocks = { { 4, "base:inventive" }, { 9, "base:dextrous" } },
    branches = {
        { id = "loremaster", genesMul = 1.5, traits = { "base:artisan" } },
        { id = "bladesinger", xp = { LongBlade = 2, Nimble = 2 } },
    },
})
registerElf("woodelf", {
    cost = 6, gifts = { "base:keenhearing", "base:nightvision", "base:needslesssleep", "base:outdoorsman", "base:herbalist" },
    maxLevel = 10, noImplants = true, drawback = "ironsick", reverie = true,
    extraUnlocks = { { 4, "base:hunter" }, { 9, "base:wildernessknowledge" } },
    branches = {
        { id = "warden", xp = { Archery = 2, PlantScavenging = 2, Trapping = 2 } },
        { id = "beastfriend", xp = { Husbandry = 2, Butchering = 2 } },
    },
})
registerElf("darkelf", {
    cost = 6, gifts = { "base:keenhearing", "base:nightvision", "base:needslesssleep", "base:inconspicuous" },
    maxLevel = 10, noImplants = true, drawback = "sunsore", reverie = true,
    extraUnlocks = { { 4, "base:nightowl" }, { 5, "base:dextrous" }, { 9, "base:burglar" } },
    branches = {
        { id = "nightblade", xp = { SmallBlade = 2, Sneak = 2 } },
        { id = "duskwalker", xp = { Lightfoot = 2, Nimble = 2, Sprinting = 2 } },
    },
})
registerElf("halfelf", {
    cost = 3, gifts = { "base:keenhearing", "base:nightvision" },
    maxLevel = 5, strength = 0.5, reverie = true,
})
