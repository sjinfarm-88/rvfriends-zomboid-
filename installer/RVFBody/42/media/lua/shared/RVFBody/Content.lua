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

B.registerImplant("RVFBody.OpticImplant", {
    slot = "eyes", kind = "cyber", drain = 1, wear = 0.02,
    traits = { "base:nightvision" },
})
B.registerImplant("RVFBody.NeuralRegulator", {
    slot = "brain", kind = "cyber", drain = 1, wear = 0.02,
    effects = { panicMul = 0.5, stress = 0.002 },
})
B.registerImplant("RVFBody.SyntheticHeart", {
    slot = "heart", kind = "cyber", drain = 2, wear = 0.02,
    effects = { endurance = 0.003 },
})
B.registerImplant("RVFBody.RespiratorLungs", {
    slot = "lungs", kind = "cyber", drain = 1, wear = 0.02,
    effects = { enduranceLow = 0.004 },
})
B.registerImplant("RVFBody.FiltrationLiver", {
    slot = "liver", kind = "cyber", drain = 1, wear = 0.02,
    effects = { clear = { FOOD_SICKNESS = 2, POISON = 2, INTOXICATION = 1 } },
})
B.registerImplant("RVFBody.SpinalDampener", {
    slot = "spine", kind = "cyber", drain = 1, wear = 0.02,
    effects = { painRelief = 1 },
})
B.registerImplant("RVFBody.ElvenEarGraft", {
    slot = "ears", kind = "bio", elven = true, settleHours = 72,
    traits = { "base:keenhearing" }, notFor = { elf = true },
})
B.registerImplant("RVFBody.ElvenEyeGraft", {
    slot = "eyes", kind = "bio", elven = true, settleHours = 72,
    traits = { "base:eagleeyed" },
})
B.registerImplant("RVFBody.RegenerativeGraft", {
    slot = "skin", kind = "bio", settleHours = 72,
    traits = { "base:fasthealer" },
})

local ELF_UNLOCKS = { { 3, "base:graceful" }, { 5, "base:inconspicuous" }, { 7, "base:eagleeyed" }, { 10, "base:fasthealer" } }

B.registerHeritage("elf", {
    trait = "rvfbody:elf",
    maxLevel = 10,
    unlocks = ELF_UNLOCKS,
    atLevel = function(level)
        local traits = {}
        for _, u in ipairs(ELF_UNLOCKS) do
            if level >= u[1] then table.insert(traits, u[2]) end
        end
        local slow = 1 - 0.02 * level
        return { hungerMul = slow, thirstMul = slow, panicMul = 1 - 0.05 * level }, traits
    end,
    noRejection = function(level, implantDef)
        return level >= 10 or (implantDef and implantDef.elven)
    end,
})
