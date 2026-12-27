RVFBody = RVFBody or {}
require "RVFBody/Grades"
require "RVFBody/Hooks"
local B = RVFBody

B.MODULE = "RVFBody"
B.VERSION = 1
B.slots = B.slots or {}
B.slotOrder = B.slotOrder or {}
B.implants = B.implants or {}
B.heritages = B.heritages or {}

B.STAT_ORDER = { "ANGER", "BOREDOM", "DISCOMFORT", "ENDURANCE", "FATIGUE", "FITNESS", "FOOD_SICKNESS", "HUNGER",
    "IDLENESS", "INTOXICATION", "MORALE", "NICOTINE_WITHDRAWAL", "PAIN", "PANIC", "POISON", "SANITY", "SICKNESS",
    "STRESS", "TEMPERATURE", "THIRST", "UNHAPPINESS", "WETNESS", "ZOMBIE_FEVER", "ZOMBIE_INFECTION" }

function B.statMask(name)
    for i, n in ipairs(B.STAT_ORDER) do
        if n == name then return 2 ^ (i - 1) end
    end
    return 0
end

function B.isSingle()
    return not (isClient() or isServer())
end

function B.sandbox(name, default)
    local sv = SandboxVars and SandboxVars.RVFBody
    local v = sv and sv[name]
    if type(v) ~= "number" then return default end
    return v
end

function B.sandboxOn(name)
    local sv = SandboxVars and SandboxVars.RVFBody
    return not (sv and sv[name] == false)
end

function B.registerSlot(id, def)
    def.id = id
    if not B.slots[id] then table.insert(B.slotOrder, id) end
    B.slots[id] = def
end

function B.registerImplant(fullType, def)
    def.item = fullType
    def.kind = def.kind == "bio" and "bio" or "cyber"
    B.implants[fullType] = def
end

function B.registerHeritage(id, def)
    def.id = id
    B.heritages[id] = def
end

function B.key(username)
    return "RVFBody_" .. tostring(username)
end

function B.newRecord()
    return { v = B.VERSION, heritage = "human", genes = { level = 1, xp = 0 }, slots = {}, granted = {}, organs = {} }
end

B.BLOOD_FULL = 5000
B.BLOOD_BAG_ML = 450
B.BLOOD_TYPES = { { "O+", 38 }, { "A+", 34 }, { "B+", 9 }, { "AB+", 3 }, { "O-", 7 }, { "A-", 6 }, { "B-", 2 }, { "AB-", 1 } }

function B.rollBloodType(roll)
    for _, t in ipairs(B.BLOOD_TYPES) do
        if roll < t[2] then return t[1] end
        roll = roll - t[2]
    end
    return "O+"
end

function B.canGiveBlood(donor, recipient)
    local dABO, dRh = donor:sub(1, -2), donor:sub(-1)
    local rABO, rRh = recipient:sub(1, -2), recipient:sub(-1)
    if dRh == "+" and rRh == "-" then return false end
    return dABO == "O" or dABO == rABO or rABO == "AB"
end

function B.bloodPct(rec)
    return (rec.blood and rec.blood.ml or B.BLOOD_FULL) / B.BLOOD_FULL
end

B.ORGANS = { heart = "pumping", lungs = "breathing", liver = "filtering", kidneys = "filtering", stomach = "digestion" }
B.ORGAN_LOSS = 0.6

local traitCache = {}
function B.trait(id)
    if traitCache[id] ~= nil then return traitCache[id] or nil end
    local ok, t = pcall(function() return CharacterTrait.get(ResourceLocation.of(id)) end)
    traitCache[id] = (ok and t) or false
    return traitCache[id] or nil
end

function B.hasTrait(player, id)
    local t = B.trait(id)
    return t ~= nil and player:hasTrait(t)
end

function B.heritageOf(player)
    for id, h in pairs(B.heritages) do
        if h.trait and B.hasTrait(player, h.trait) then return id end
    end
    return "human"
end

function B.branchOf(rec)
    local h = B.heritages[rec.heritage]
    for _, b in ipairs(h and h.branches or {}) do
        if b.id == rec.branch then return b end
    end
end

function B.canChooseBranch(rec, branchId)
    local h = B.heritages[rec.heritage]
    if not h or not h.branches or rec.branch or (rec.genes.level or 1) < 5 then return false end
    for _, b in ipairs(h.branches) do
        if b.id == branchId then return true end
    end
    return false
end

function B.levelNeed(level)
    return 20 * level
end

B.TIER_ITEM_KEY = "RVFBodyTier"
B.FAULT_ITEM_KEY = "RVFBodyFault"
B.BARE_ITEM_KEY = "RVFBodyBare"

function B.needsPower(def)
    return def ~= nil and def.kind == "cyber" and not def.source and not def.wornItem and not def.legend
end

function B.itemTier(item)
    local def = B.implants[item:getFullType()]
    return B.tierOf(def, item:getModData()[B.TIER_ITEM_KEY])
end

function B.capacity(player)
    return 2 * (player:getPerkLevel(Perks.Fitness) + player:getPerkLevel(Perks.Strength))
end

B.CYBER_LIMB_LOAD = 3

function B.limbLoad(limbs)
    local n = 0
    local okS, SD = pcall(require, "TOC/StaticData")
    if not limbs or not okS or type(SD) ~= "table" or not SD.GetProsthesisTier then return 0 end
    local seen = {}
    for _, l in pairs(limbs) do
        local t = l.prosthesis and l.prostType and SD.GetProsthesisTier(l.prostType)
        if t and (t.tier or 0) >= 5 and not seen[l.prostType] then
            seen[l.prostType] = true
            n = n + B.CYBER_LIMB_LOAD
        end
    end
    return n
end

function B.load(rec, limbs)
    local n = 0
    for _, entry in pairs(rec.slots) do
        local def = B.implants[entry.item]
        if def then n = n + B.strain(def, entry.tier) end
    end
    return n + B.limbLoad(limbs)
end

function B.isWorking(entry)
    local def = entry and B.implants[entry.item]
    if not def or entry.off or (entry.cond or 0) <= 0 then return false end
    if def.kind == "bio" then return (entry.settle or 0) >= 100 end
    if not B.needsPower(def) then return true end
    return (entry.power or 0) > 0
end

local function merge(into, fx, eff)
    if not fx then return end
    eff = eff or 1
    for k, v in pairs(fx) do
        if k == "clear" then
            into.clear = into.clear or {}
            for s, a in pairs(v) do into.clear[s] = (into.clear[s] or 0) + a * eff end
        elseif k:sub(-3) == "Mul" then
            into[k] = (into[k] or 1) * math.max(0, 1 - (1 - v) * eff)
        else
            into[k] = (into[k] or 0) + v * eff
        end
    end
end

function B.collect(rec)
    local fx, traits = {}, {}
    local h = B.heritages[rec.heritage]
    if h and h.atLevel then
        local hfx, ht = h.atLevel(rec.genes and rec.genes.level or 1, rec.branch)
        merge(fx, hfx)
        for _, t in ipairs(ht or {}) do traits[t] = true end
    end
    for _, entry in pairs(rec.slots) do
        if B.isWorking(entry) then
            local gifts, eff = B.giftsOf(B.implants[entry.item], entry.tier)
            for _, gift in ipairs(gifts) do
                merge(fx, gift.effects, eff)
                for _, t in ipairs(gift.traits or {}) do traits[t] = true end
            end
        end
    end
    return fx, traits
end

B.TOOLS = {
    scalpel = { "Scalpel" },
    suture = { "SutureNeedle" },
    kits = { { type = "FM_SurgKitField", bonus = 10 }, { type = "FM_SurgKitBasic", bonus = 5 } },
    sterile = { "AlcoholWipes", "Disinfectant" },
}

function B.findTools(character)
    local inv = character:getInventory()
    local t = {}
    for _, k in ipairs(B.TOOLS.kits) do
        local it = inv:getFirstTypeRecurse(k.type)
        if it then t.kit, t.kitBonus = it, k.bonus break end
    end
    t.scalpel = inv:getFirstTypeRecurse(B.TOOLS.scalpel[1])
    t.suture = inv:getFirstTypeRecurse(B.TOOLS.suture[1])
    for _, s in ipairs(B.TOOLS.sterile) do
        local it = inv:getFirstTypeRecurse(s)
        if it then t.sterile = it break end
    end
    t.ok = t.kit ~= nil or (t.scalpel ~= nil and t.suture ~= nil)
    return t
end

function B.chance(surgeon, patient, slotId, implantType, tools)
    local c = 30 + 6 * surgeon:getPerkLevel(Perks.Doctor) + B.sandbox("SurgeryBonus", 0)
    c = c + (tools.kitBonus or 0) + (tools.sterile and 5 or 0)
    local slot = B.slots[slotId]
    if surgeon ~= patient then
        c = c + 10
    elseif slot and slot.critical then
        c = c - 20
    end
    return math.max(5, math.min(95, c))
end

function B.canInstall(rec, implantType, patient)
    local def = B.implants[implantType]
    if not def then return false, "UI_rvfbody_unknown" end
    if rec.slots[def.slot] then return false, "UI_rvfbody_slotTaken" end
    local h = B.heritages[rec.heritage]
    if h and h.noImplants then return false, "UI_rvfbody_noImplants" end
    local slot = B.slots[def.slot]
    if slot and slot.limb and not (rec.gone and rec.gone[def.slot]) then return false, "UI_rvfbody_limbThere" end
    local notYet = slot and slot.notYet and slot.notYet(rec, patient)
    if notYet then return false, notYet end
    return true
end

B.SKIN_TONES = {
    { id = "Skin01", rgb = { 241, 212, 190 }, game = 1 }, { id = "Skin02", rgb = { 224, 183, 150 }, game = 2 },
    { id = "Skin03", rgb = { 196, 146, 108 }, game = 3 }, { id = "Skin04", rgb = { 150, 100, 68 }, game = 4 },
    { id = "Skin05", rgb = { 96, 62, 44 }, game = 5 },
    { id = "HighElfMoon", rgb = { 240, 228, 220 } }, { id = "HighElfRose", rgb = { 234, 206, 196 } },
    { id = "HighElfGold", rgb = { 226, 198, 150 } },
    { id = "WoodElfFawn", rgb = { 214, 176, 136 } }, { id = "WoodElfOlive", rgb = { 178, 148, 106 } },
    { id = "WoodElfCopper", rgb = { 158, 106, 74 } }, { id = "WoodElfBark", rgb = { 112, 80, 56 } },
    { id = "DarkElfMoonpale", rgb = { 208, 208, 220 } }, { id = "DarkElfAsh", rgb = { 152, 152, 164 } },
    { id = "DarkElfSlate", rgb = { 104, 108, 124 } }, { id = "DarkElfObsidian", rgb = { 60, 58, 72 } },
}
B.TONES_BY_HERITAGE = {
    human = { "Skin01", "Skin02", "Skin03", "Skin04", "Skin05" },
    highelf = { "HighElfMoon", "HighElfRose", "HighElfGold", "Skin01", "Skin02" },
    woodelf = { "WoodElfFawn", "WoodElfOlive", "WoodElfCopper", "WoodElfBark", "Skin02", "Skin03", "Skin04" },
    darkelf = { "DarkElfMoonpale", "DarkElfAsh", "DarkElfSlate", "DarkElfObsidian" },
    halfelf = { "Skin01", "Skin02", "Skin03", "Skin04", "Skin05", "HighElfRose", "HighElfGold", "WoodElfFawn",
        "WoodElfOlive", "WoodElfCopper", "DarkElfAsh" },
}

B.HEIGHTS = {
    human = { min = 95, max = 105, default = 100 }, halfelf = { min = 97, max = 107, default = 102 },
    highelf = { min = 103, max = 110, default = 106 }, woodelf = { min = 94, max = 101, default = 97 },
    darkelf = { min = 98, max = 105, default = 101 },
}

function B.heightRange(heritageId)
    return B.HEIGHTS[heritageId or "human"] or B.HEIGHTS.human
end

function B.skinTones(heritageId)
    local byId = {}
    for _, t in ipairs(B.SKIN_TONES) do byId[t.id] = t end
    local out = {}
    for _, id in ipairs(B.TONES_BY_HERITAGE[heritageId or "human"] or B.TONES_BY_HERITAGE.human) do
        local t = byId[id]
        table.insert(out, { id = t.id, rgb = t.rgb, game = t.game, nameKey = "UI_rvfbody_tone_" .. t.id })
    end
    return out
end

function B.lineages()
    local out = { { id = "human", cost = 0, gifts = {}, implants = true, nameKey = "UI_rvfbody_lineage_human", tones = B.skinTones("human") } }
    local ids = {}
    for id in pairs(B.heritages) do table.insert(ids, id) end
    table.sort(ids, function(a, b) return (B.heritages[a].cost or 0) > (B.heritages[b].cost or 0) or ((B.heritages[a].cost or 0) == (B.heritages[b].cost or 0) and a < b) end)
    for _, id in ipairs(ids) do
        local h = B.heritages[id]
        local paths = {}
        for _, br in ipairs(h.branches or {}) do table.insert(paths, br.id) end
        table.insert(out, { id = id, trait = h.trait, cost = h.cost or 0, gifts = h.gifts or {}, drawback = h.drawback,
            maxLevel = h.maxLevel, paths = paths, implants = not h.noImplants, reverie = h.reverie == true,
            nameKey = "UI_rvfbody_lineage_" .. id, bornKey = "UI_rvfbody_born_" .. id,
            drawbackKey = h.drawback and ("UI_rvfbody_drawback_" .. h.drawback) or nil, tones = B.skinTones(id) })
    end
    return out
end

B.SURGERY_RANGE = 2.5
B.CONSENT_MS = 120000
B.FIX_FAULT_SKILL = 4
B.TUNED_DAY_MINUTES = 90

-- The game's endurance regen, food sickness decay and wound bleeding run on real time, not game time
function B.realTimeScale()
    return getGameTime():getMinutesPerDay() / B.TUNED_DAY_MINUTES
end

function B.canStartWith(heritageId, implantType)
    local def = B.implants[implantType]
    local h = B.heritages[heritageId or "human"]
    local sv = SandboxVars and SandboxVars.RVFBody
    if not def or def.legend or (sv and sv.StartingImplants == false) then return false end
    return not (h and h.noImplants)
end

function B.bodyPartFor(patient, slotId)
    local slot = B.slots[slotId]
    local bpt = slot and BodyPartType[slot.part]
    return bpt and patient:getBodyDamage():getBodyPart(bpt)
end

B.CAPACITIES = { "sight", "hearing", "breathing", "pumping", "filtering", "digestion", "moving", "manipulation", "consciousness" }
local CAPACITY_PARTS = {
    sight = { "Head" }, hearing = { "Head" }, consciousness = { "Head" },
    breathing = { "Torso_Upper" }, pumping = { "Torso_Upper" },
    filtering = { "Torso_Lower" }, digestion = { "Torso_Lower" },
}
local SIDE_PARTS = {
    moving = { L = { "UpperLeg_L", "LowerLeg_L", "Foot_L" }, R = { "UpperLeg_R", "LowerLeg_R", "Foot_R" } },
    manipulation = { L = { "UpperArm_L", "ForeArm_L", "Hand_L" }, R = { "UpperArm_R", "ForeArm_R", "Hand_R" } },
}
B.PROSTHESIS_FACTOR = { 0.6, 0.7, 0.8, 0.9, 1.1 }

local function partFactor(bd, partName)
    local part = BodyPartType[partName] and bd:getBodyPart(BodyPartType[partName])
    if not part then return 1 end
    return math.max(0, part:getHealth() / 100) * (part:getFractureTime() > 0 and 0.7 or 1)
end

local function prosthesisFactor(l)
    local okS, SD = pcall(require, "TOC/StaticData")
    local t = l.prostType and okS and type(SD) == "table" and SD.GetProsthesisTier and SD.GetProsthesisTier(l.prostType)
    return t and B.PROSTHESIS_FACTOR[t.tier] or 0.5
end

local function sideFactor(bd, names, limbs)
    local f = 1
    for _, n in ipairs(names) do
        local l = limbs and limbs[n]
        if l and l.cut then return l.prosthesis and prosthesisFactor(l) or 0 end
        f = math.min(f, partFactor(bd, n))
    end
    return f
end

function B.capacities(player, rec, limbs)
    local bd = player:getBodyDamage()
    local out = {}
    for _, cap in ipairs(B.CAPACITIES) do
        local sides = SIDE_PARTS[cap]
        if sides then
            local left = B.limbStrength(rec, cap, "L") or sideFactor(bd, sides.L, limbs)
            local right = B.limbStrength(rec, cap, "R") or sideFactor(bd, sides.R, limbs)
            out[cap] = 50 * (left + right)
        else
            local f = 1
            for _, n in ipairs(CAPACITY_PARTS[cap]) do f = math.min(f, partFactor(bd, n)) end
            out[cap] = 100 * f
        end
    end
    for organ, cap in pairs(B.ORGANS) do
        local dmg = rec.organs and rec.organs[organ] or 0
        if dmg > 0 and not rec.slots[organ] then out[cap] = out[cap] * (1 - B.ORGAN_LOSS * dmg / 100) end
    end
    local blood = math.min(1, B.bloodPct(rec) / 0.8)
    out.pumping = out.pumping * blood
    out.consciousness = out.consciousness * math.min(1, B.bloodPct(rec) / 0.6) * (rec.concussion and 0.7 or 1)
    local h = B.heritages[rec.heritage]
    for cap, v in pairs(h and h.capacity or {}) do out[cap] = out[cap] + v end
    local share, extra = B.partCapacities(rec)
    for cap in pairs(out) do out[cap] = out[cap] * (share[cap] or 1) + (extra[cap] or 0) end
    return out
end

B.TOC_LIMBS = { "Hand_L", "ForeArm_L", "UpperArm_L", "Hand_R", "ForeArm_R", "UpperArm_R",
    "Foot_L", "LowerLeg_L", "UpperLeg_L", "Foot_R", "LowerLeg_R", "UpperLeg_R" }

function B.tocLimbs(player)
    local ok, DC = pcall(require, "TOC/Controllers/DataController")
    if not ok or type(DC) ~= "table" or not DC.GetReady then return nil end
    local dc = DC.GetReady(player:getUsername())
    if not dc then return nil end
    local okS, SD = pcall(require, "TOC/StaticData")
    local groups = okS and type(SD) == "table" and SD.LIMBS_TO_AMP_GROUPS_MATCH_IND_STR or {}
    local out = {}
    for _, name in ipairs(B.TOC_LIMBS) do
        local cut = dc:getIsCut(name)
        local prost = dc:getIsProstEquipped(name)
        local ptype = prost and groups[name] and dc:getProstType(groups[name]) or nil
        out[name] = { cut = cut, prosthesis = prost, prostType = ptype }
    end
    return out
end

local info = getModInfoByID("RVFBody")
print("[RVFBody] " .. tostring(info and info:getModVersion()) .. " ready")

return B
