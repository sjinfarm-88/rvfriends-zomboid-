RVFBody = RVFBody or {}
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
    return { v = B.VERSION, heritage = "human", genes = { level = 1, xp = 0 }, slots = {}, granted = {} }
end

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

function B.isWorking(entry)
    local def = entry and B.implants[entry.item]
    if not def or (entry.cond or 0) <= 0 then return false end
    if def.kind == "bio" then return (entry.settle or 0) >= 100 end
    return (entry.power or 0) > 0
end

local function merge(into, fx)
    if not fx then return end
    for k, v in pairs(fx) do
        if k == "clear" then
            into.clear = into.clear or {}
            for s, a in pairs(v) do into.clear[s] = (into.clear[s] or 0) + a end
        elseif k:sub(-3) == "Mul" then
            into[k] = (into[k] or 1) * v
        else
            into[k] = (into[k] or 0) + v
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
            local def = B.implants[entry.item]
            merge(fx, def.effects)
            for _, t in ipairs(def.traits or {}) do traits[t] = true end
        end
    end
    return fx, traits
end

B.TOOLS = {
    scalpel = { "Scalpel" },
    suture = { "SutureNeedle" },
    kits = { { type = "FM_SurgKitField", bonus = 15 }, { type = "FM_SurgKitBasic", bonus = 10 } },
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
    local c = 35 + 6 * surgeon:getPerkLevel(Perks.Doctor) + B.sandbox("SurgeryBonus", 0)
    c = c + (tools.kitBonus or 0) + (tools.sterile and 5 or 0)
    local slot = B.slots[slotId]
    if surgeon ~= patient then
        c = c + 10
    elseif slot and slot.critical then
        c = c - 20
    end
    return math.max(5, math.min(95, c))
end

function B.canInstall(rec, implantType)
    local def = B.implants[implantType]
    if not def then return false, "UI_rvfbody_unknown" end
    if rec.slots[def.slot] then return false, "UI_rvfbody_slotTaken" end
    local h = B.heritages[rec.heritage]
    if h and h.noImplants then return false, "UI_rvfbody_noImplants" end
    return true
end

function B.bodyPartFor(patient, slotId)
    local slot = B.slots[slotId]
    local bpt = slot and BodyPartType[slot.part]
    return bpt and patient:getBodyDamage():getBodyPart(bpt)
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

return B
