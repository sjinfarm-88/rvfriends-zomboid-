local ROOT = "mods/Body/RVFBody/42"
next = nil
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end
local loaded = {}
function require(name)
    if loaded[name] then return loaded[name] end
    local map = { ["RVFBody/Core"] = "shared/RVFBody/Core.lua", ["RVFBody/Content"] = "shared/RVFBody/Content.lua",
        ["RVFBody/Grades"] = "shared/RVFBody/Grades.lua",
        ["RVFBody/Hooks"] = "shared/RVFBody/Hooks.lua",
        ["TimedActions/RVFBodySurgery"] = "shared/TimedActions/RVFBodySurgery.lua",
        ["TimedActions/RVFBodyDissect"] = "shared/TimedActions/RVFBodyDissect.lua",
        ["RVFBody/ElvenArms"] = "shared/RVFBody/ElvenArms.lua", ["RVFBody/Forge"] = "shared/RVFBody/Forge.lua",
        ["RVFBody/Zombies"] = "shared/RVFBody/Zombies.lua", ["RVFBody/Animals"] = "shared/RVFBody/Animals.lua" }
    if not map[name] then error("no module " .. name) end
    local r = dofile(ROOT .. "/media/lua/" .. map[name]) or true
    loaded[name] = r
    return r
end
local handlers = {}
Events = setmetatable({}, { __index = function(t, k) local e = { Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end }; rawset(t, k, e); return e end })
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end
function getModInfoByID() return { getModVersion = function() return "test" end } end
function isClient() return false end
function isServer() return false end
SandboxVars = { RVFBody = { SurgeryBonus = 0, GeneticsSpeed = 1, PowerDrain = 1, RejectionChance = 0.5 } }
local traitObjs = {}
ResourceLocation = { of = function(id) return id end }
CharacterTrait = { get = function(id) traitObjs[id] = traitObjs[id] or { id = id }; return traitObjs[id] end }
local EXCLUSIVE = { ["base:graceful"] = { "base:clumsy" }, ["base:dextrous"] = { "base:allthumbs" } }
CharacterTraitDefinition = { getCharacterTraitDefinition = function(t)
    local list = EXCLUSIVE[t.id] or {}
    return { getMutuallyExclusiveTraits = function()
        return { size = function() return #list end, get = function(_, i) return CharacterTrait.get(list[i + 1]) end }
    end }
end }
CharacterStat = {}
local MAX = { WETNESS = 100, UNHAPPINESS = 100, PANIC = 100, FOOD_SICKNESS = 100, POISON = 100, INTOXICATION = 100, PAIN = 100 }
for _, n in ipairs({ "HUNGER", "THIRST", "PANIC", "ENDURANCE", "STRESS", "FOOD_SICKNESS", "POISON", "INTOXICATION", "PAIN", "FATIGUE", "UNHAPPINESS", "WETNESS" }) do
    CharacterStat[n] = { name = n, getMinimumValue = function() return 0 end, getMaximumValue = function() return MAX[n] or 1 end }
end
BodyPartType = { Head = "Head", Torso_Upper = "Torso_Upper", Torso_Lower = "Torso_Lower" }
Perks = { Blacksmith = "Blacksmith", Doctor = "Doctor", Fitness = "Fitness", Strength = "Strength", Electricity = "Electricity", LongBlade = "LongBlade", Nimble = "Nimble", SmallBlade = "SmallBlade", Sneak = "Sneak" }
ItemTag = { HAS_METAL = "hasmetal" }
ItemBodyLocation = { EYES = "Eyes" }
local multipliers = {}
function addXpMultiplier(_, perk, mul) multipliers[perk] = mul end
local daylight = 0.9
function getClimateManager() return { getDayLightStrength = function() return daylight end } end
local zombieAt = nil
herd = {}
function getCell() return { getGridSquare = function(_, x, y) return { getMovingObjects = function()
    local l = (zombieAt and zombieAt[1] == x and zombieAt[2] == y) and { "zombie" } or {}
    return { size = function() return #l end, get = function(_, i) return l[i + 1] end } end } end } end
function instanceof(o, cls) if cls == "IsoZombie" then return o == "zombie" end return type(o) == "table" and o.cls == cls end
local store = {}
ModData = { get = function(k) return store[k] end, add = function(k, v) store[k] = v end, transmit = function() error("transmit in SP") end }
local rolls = {}
function ZombRand(n) return table.remove(rolls, 1) or 0 end
function ZombRandFloat(a, b) return b end
local said = {}
function getText(k, a) return k .. (a and ("(" .. a .. ")") or "") end
function sendServerCommand() error("server command in SP") end
HaloTextHelper = { addGoodText = function(p, t) table.insert(said, "+" .. t) end, addBadText = function(p, t) table.insert(said, "-" .. t) end }
function getItemNameFromFullType(t) return t end
local xp = 0
function addXp(p, perk, n) xp = xp + n end
local dayMinutes = 90
function getGameTime() return { getWorldAgeHours = function() return 100 end, getMinutesPerDay = function() return dayMinutes end } end
function getNumActivePlayers() return 1 end

local function part(name)
    return { name = name, pain = 0, health = 100, frac = 0, bleed = 0, getHealth = function(s) return s.health end, cut = false, deep = false, infected = false, lvl = 0,
        getFractureTime = function(s) return s.frac end, setFractureTime = function(s, v) s.frac = v end,
        getBleedingTime = function(s) return s.bleed end, setBleedingTime = function(s, v) s.bleed = v end, setBleeding = function() end,
        AddHealth = function(s, v) s.health = s.health + v end,
        bleeding = function(s) return s.bleedOn == true end, bandaged = function(s) return s.band == true end, isDeepWounded = function(s) return s.deep end,
        bitten = function() return false end, scratched = function() return false end, isCut = function(s) return s.cut end,
        getAdditionalPain = function(s) return s.pain end, setAdditionalPain = function(s, v) s.pain = v end,
        setCut = function(s, v) s.cut = v end, generateDeepWound = function(s) s.deep = true end,
        setInfectedWound = function(s, v) s.infected = v end, getWoundInfectionLevel = function(s) return s.lvl end,
        setWoundInfectionLevel = function(s, v) s.lvl = v end }
end
local function item(fullType, cond)
    local it = { ft = fullType, cond = cond or 100, uses = 1, used = 0, md = {} }
    function it:getModData() return self.md end
    function it:setName(n) self.name = n end
    function it:setCustomName(v) self.custom = v end
    function it:isCustomName() return self.custom == true end
    function it:getFullType() return self.ft end
    function it:getType() return self.ft:gsub("^.-%.", "") end
    function it:getWorldStaticModelsByIndex() return nil end
    function it:getModelIndex() return self.pack or -1 end
    function it:setModelIndex(i) self.pack = i end
    function it:getCondition() return self.cond end
    function it:setCondition(c) self.cond = c end
    function it:UseAndSync() self.used = self.used + 1; self.uses = self.uses - 0.25 end
    function it:getCurrentUsesFloat() return self.uses end
    function it:getContainer() return nil end
    function it:getBodyLocation() return "ZedDmg" end
    function it:getConditionMax() return self.condMax or 100 end
    function it:getWorldItem() return nil end
    return it
end
local function makePlayer(nameStr, traits)
    local p = { traits = {}, stats = { HUNGER = 0.2, THIRST = 0.2, PANIC = 0, ENDURANCE = 0.4, STRESS = 0.1, FOOD_SICKNESS = 10, POISON = 0, INTOXICATION = 0 },
        parts = { Head = part("Head"), Torso_Upper = part("Torso_Upper"), Torso_Lower = part("Torso_Lower") }, inv = {}, hours = 10, doctor = 3, outside = true, x = 10.5, y = 10.5, worn = {}, perks = {} }
    for _, t in ipairs(traits or {}) do p.traits[CharacterTrait.get(t)] = true end
    p.maxW = 8
    p.cls = "IsoPlayer"
    function p:getUsername() return nameStr end
    function p:getXp() return { getMultiplier = function(_, perk) return multipliers[perk] or 0 end } end
    function p:getMaxWeightBase() return self.maxW end
    function p:setMaxWeightBase(v) self.maxW = v end
    function p:getVehicle() return self.vehicle end
    function p:setWornItem(loc, it) it.loc = loc; table.insert(self.worn, it) end
    function p:removeWornItem(it)
        if it.loc == "ZedDmg" then return end
        for i, x in ipairs(self.worn) do if x == it then table.remove(self.worn, i) return end end
    end
    function p:onWornItemsChanged() self.wornChanged = (self.wornChanged or 0) + 1 end
    function p:resetModelNextFrame() end
    function p:isDead() return self.dead == true end
    function p:getHoursSurvived() return self.hours end
    function p:hasTrait(t) return self.traits[t] == true end
    function p:getCharacterTraits() local s = self; return { add = function(_, t) s.traits[t] = true end, remove = function(_, t) s.traits[t] = nil end } end
    function p:getStats() local s = self; return { get = function(_, k) return s.stats[k.name] or 0 end, set = function(_, k, v) s.stats[k.name] = v end } end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:isRunning() return p.running == true end
    function p:isSprinting() return false end
    function p:getCell() return { getAnimals = function() return { size = function() return #herd end, get = function(_, i) return herd[i + 1] end } end } end
    function p:getWornItems() local w = self.worn; return { size = function() return #w end, get = function(_, i) return { getItem = function() return w[i + 1] end } end,
        getItem = function(_, loc) for _, it in ipairs(w) do if it.loc == loc then return it end end end,
        remove = function(_, it) for i, x in ipairs(w) do if x == it then table.remove(w, i) return end end end } end
    p.overall = 100
    p.recipes = {}
    function p:getKnownRecipes() local r = self.recipes; return { contains = function(_, id) return r[id] == true end } end
    function p:learnRecipe(id) self.recipes[id] = true end
    function p:getBodyDamage() local s = self; return { getBodyPart = function(_, k) return s.parts[k] end,
        getOverallBodyHealth = function() return s.overall end, AddGeneralHealth = function(_, v) s.overall = s.overall + v end,
        getBodyParts = function() local l = {}; for _, v in pairs(s.parts) do table.insert(l, v) end; return { size = function() return #l end, get = function(_, i) return l[i + 1] end } end } end
    function p:getPerkLevel(perk) return self.perks[perk] or self.doctor end
    function p:isOutside() return self.outside end
    function p:getInventory() local s = self; return {
        getFirstTypeRecurse = function(_, t) for _, it in ipairs(s.inv) do if it:getType() == t then return it end end end,
        AddItem = function(_, ft) local it = item(ft); table.insert(s.inv, it); return it end,
        getItemWithIDRecursiv = function(_, id) for _, it in ipairs(s.inv) do if it.id == id then return it end end end,
        getAllEvalRecurse = function(_, wanted)
            local found = {}
            for _, it in ipairs(s.inv) do if wanted(it) then table.insert(found, it) end end
            return { size = function() return #found end, get = function(_, i) return found[i + 1] end }
        end,
        Remove = function(_, it) for i, x in ipairs(s.inv) do if x == it then table.remove(s.inv, i) return end end end } end
    return p
end

local P = makePlayer("trevor", { "rvfbody:highelf", "base:keenhearing", "base:nightvision" })
local H = makePlayer("sam", {})
local cur = P
function getSpecificPlayer() return cur end
Fletcher = { API_VERSION = 2, woods = {}, techs = {}, taught = {} }
function Fletcher.registerWood(id, def) Fletcher.woods[id] = def; return true end
function Fletcher.registerTechnique(id, def) Fletcher.techs[id] = def; return true end
function Fletcher.teachTechnique(c, id) Fletcher.taught[c:getUsername() .. ":" .. id] = true; return true end
function Fletcher.setWood(it, id) if not Fletcher.woods[id] then return false end it.md.fl_wood = id; return true end
function Fletcher.woodOf(it) return it.md.fl_wood end
function Fletcher.woodName(id) return id end
dofile(ROOT .. "/media/lua/server/RVFBody_Server.lua")
local B = RVFBody
local failed = 0
local function check(c, msg)
    if not c then failed = failed + 1 end
    print((c and "ok    " or "FAIL  ") .. msg)
end

local rec = B.Server.record(P)
check(rec.heritage == "highelf", "high elf trait gives high elf heritage")
for _, t in ipairs({ "RVFBody.SyntheticHeart", "RVFBody.ElvenEarGraft", "RVFBody.RegenerativeGraft" }) do
    check(not B.canInstall(rec, t), "elves cannot take " .. t)
end
table.insert(P.inv, item("Base.Scalpel")); table.insert(P.inv, item("Base.SutureNeedle"))
local elfHeart = item("RVFBody.SyntheticHeart"); table.insert(P.inv, elfHeart)
check(B.Server.operate(P, P, elfHeart, nil, "install") == false and table.isempty(ModData.get("RVFBody_trevor").slots), "server refuses an implant for an elf")

P.stats.HUNGER = 0.2; P.stats.PANIC = 0
fire("EveryOneMinute")
P.stats.HUNGER = 0.3; P.stats.PANIC = 40
fire("EveryOneMinute")
check(math.abs(P.stats.HUNGER - (0.2 + 0.1 * 0.98)) < 1e-9, "elf level 1 slows hunger 2%")
check(math.abs(P.stats.PANIC - 40 * 0.95) < 1e-9, "elf level 1 cuts new panic 5%")
for i = 1, 3 do fire("EveryHours") end
rec = ModData.get("RVFBody_trevor")
check(rec.genes.level == 1 and rec.genes.xp == 3, "elf gains 1 xp per hour")
for i = 1, 20 do fire("EveryTenMinutes") end
rec = ModData.get("RVFBody_trevor")
check(rec.genes.level == 2 and rec.genes.xp == 3, "level 2 after 23 xp (need 20)")
rec.genes.level = 3; rec.genes.xp = 0
fire("EveryOneMinute")
check(P.traits[CharacterTrait.get("base:graceful")] and rec.granted["base:graceful"], "level 3 grants Graceful")
rec.genes.level = 2
fire("EveryOneMinute")
check(not P.traits[CharacterTrait.get("base:graceful")] and not rec.granted["base:graceful"], "Graceful taken back when no longer earned")
check(P.traits[CharacterTrait.get("base:keenhearing")], "birth trait Keen Hearing never touched")

local darkUnlocks = {}
for _, u in ipairs(B.heritages.darkelf.unlocks) do darkUnlocks[u[2]] = u[1] end
check(darkUnlocks["base:dextrous"] == 5 and not darkUnlocks["base:inconspicuous"], "dark elves earn Dextrous at level 5, not the Inconspicuous they are born with")
local CL = makePlayer("cleo", { "rvfbody:highelf", "base:clumsy" })
cur = CL
local clumsy = B.Server.record(CL)
clumsy.genes.level = 3
fire("EveryOneMinute")
check(not CL.traits[CharacterTrait.get("base:graceful")] and not clumsy.granted["base:graceful"], "a Clumsy elf is not also made Graceful")
cur = P

local S = B.Server
check(not S.chooseBranch(P, "bladesinger"), "no path before level 5")
rec = ModData.get("RVFBody_trevor"); rec.genes.level = 5
check(not S.chooseBranch(P, "warden"), "a high elf cannot take a wood elf path")
check(S.chooseBranch(P, "bladesinger") and multipliers.LongBlade == 2 and multipliers.Nimble == 2, "Bladesinger doubles Long Blade and Nimble XP")
check(not S.chooseBranch(P, "loremaster"), "the path is chosen once")
check(ModData.get("RVFBody_trevor").granted["base:inventive"], "level 4 grants Inventive to a high elf")

P.stats.FATIGUE = 0.5
zombieAt = { 12, 12 }
check(not S.startReverie(P), "no reverie with a zombie 2 tiles away")
zombieAt = nil
check(S.startReverie(P), "reverie starts when no zombie is near")
fire("EveryOneMinute")
check(math.abs(P.stats.FATIGUE - (0.5 - 0.0035)) < 1e-9, "reverie rests 0.0035 fatigue a minute")
P.x = 12
fire("EveryOneMinute")
check(ModData.get("RVFBody_trevor").reverie == nil and math.abs(P.stats.FATIGUE - (0.5 - 0.0035)) < 1e-9, "moving ends the reverie")
P.x = 10.5

P.outside = false; P.stats.UNHAPPINESS = 0
for i = 1, 9 do fire("EveryHours") end
check(P.stats.UNHAPPINESS == 2, "Fading: sorrow starts after 8 hours indoors")
P.outside = true
fire("EveryHours")
check(P.stats.UNHAPPINESS == 0 and ModData.get("RVFBody_trevor").indoorHrs == 0, "Fading: an hour outdoors eases it")

local D = makePlayer("dana", { "rvfbody:darkelf" })
cur = D
fire("EveryOneMinute")
check(math.abs(D.stats.UNHAPPINESS - 0.1) < 1e-9, "Sun-sore: bright daylight adds sorrow")
table.insert(D.worn, { loc = "Eyes", getFullType = function() return "Base.Glasses" end })
fire("EveryOneMinute")
check(math.abs(D.stats.UNHAPPINESS - 0.1) < 1e-9, "Sun-sore: glasses stop it")
D.worn = { { loc = "rvfbody:cloak", getFullType = function() return "RVFBody.ElvenCloakHood" end } }
fire("EveryOneMinute")
check(math.abs(D.stats.UNHAPPINESS - 0.1) < 1e-9, "Sun-sore: the elven hood shades the eyes")
D.worn = { { loc = "rvfbody:cloak", getFullType = function() return "RVFBody.ElvenCloakHoodDark" end } }
fire("EveryOneMinute")
check(math.abs(D.stats.UNHAPPINESS - 0.1) < 1e-9, "Sun-sore: a dark elf's own hood shades the eyes too")
D.worn = { { loc = "rvfbody:cloak", getFullType = function() return "RVFBody.ElvenCloakDark" end } }
fire("EveryOneMinute")
check(math.abs(D.stats.UNHAPPINESS - 0.2) < 1e-9, "Sun-sore: a cloak with the hood down gives no shade")
D.stats.UNHAPPINESS = 0.1
daylight = 0.5; D.worn = {}
fire("EveryOneMinute")
check(math.abs(D.stats.UNHAPPINESS - 0.1) < 1e-9, "Sun-sore: dim light is fine")

local function armour(module, bite)
    return { cls = "Clothing", getFullType = function() return module .. ".Plate" end, hasTag = function(_, t) return t == "hasmetal" end, getBiteDefense = function() return bite end, getModule = function() return module end }
end
local W = makePlayer("wren", { "rvfbody:woodelf" })
cur = W
W.worn = { armour("Base", 80), armour("Base", 80), armour("Base", 10), armour("RVFBody", 80) }
fire("EveryOneMinute")
check(math.abs(W.stats.UNHAPPINESS - 0.3) < 1e-9 and math.abs(W.stats.ENDURANCE - 0.398) < 1e-9, "Iron-sick: two heavy metal pieces, light and elven ones ignored")

do
    local function animal(tiles, wild)
        local a = { stress = 80, trust = 10 }
        function a:isWild() return wild == true end
        function a:isDead() return false end
        function a:DistTo() return tiles end
        function a:getZ() return 0 end
        function a:getStress() return a.stress end
        function a:changeStress(by) a.stress = math.max(0, a.stress + by) end
        function a:getAcceptanceLevel() return a.trust end
        function a:setDebugAcceptance(_, v) a.trust = v end
        return a
    end
    local calmTold = {}
    function RVFBody_animalCalm(p, calm) calmTold[p] = calm end
    local cow, farCow, deer = animal(5), animal(14), animal(5, true)
    herd = { cow, farCow, deer }
    W.worn = {}
    local wrec = B.Server.record(W)
    wrec.genes.level = 1
    fire("EveryOneMinute")
    check(cow.stress < 80 and cow.trust > 10, "a farm animal near a wood elf loses stress and gains trust")
    check(farCow.stress == 80 and farCow.trust == 10 and deer.stress == 80, "animals beyond 10 tiles and wild ones keep theirs")
    check(math.abs(calmTold[W] - 0.24) < 1e-9, "the Java part hears how calm a level 1 wood elf is")
    local slow = 80 - cow.stress
    wrec.genes.level, wrec.branch = 10, "beastfriend"
    cow.stress, cow.trust = 80, 10
    fire("EveryOneMinute")
    check(calmTold[W] == 1 and 80 - cow.stress > 4 * slow, "a level 10 Beastfriend is the calmest of all")
    for _ = 1, 3000 do fire("EveryOneMinute") end
    check(cow.stress == 0 and math.abs(cow.trust - 90) < 1e-6, "being near takes trust to 90 at most; the rest needs care")
    cow.stress, W.running = 80, true
    fire("EveryOneMinute")
    check(cow.stress == 80, "a running elf calms nobody")
    W.running = nil
    SandboxVars.RVFBody.AnimalCalm = 0
    fire("EveryOneMinute")
    check(cow.stress == 80 and calmTold[W] == 0, "the sandbox can switch it off")
    SandboxVars.RVFBody.AnimalCalm = nil
    wrec.genes.level, wrec.branch = 1, nil
    check(math.abs(B.wildCloser(1) - 3) < 1e-9 and B.animalCalm({ heritage = "halfelf", genes = { level = 5 } }) < B.animalCalm({ heritage = "woodelf", genes = { level = 5 } })
        and B.animalCalm({ heritage = "highelf", genes = { level = 10 } }) == 0, "half-elves calm animals less than wood elves, high elves not at all")
    herd = {}
end

local HE = makePlayer("hale", { "rvfbody:halfelf" })
cur = HE
rec = B.Server.record(HE)
check(rec.heritage == "halfelf" and B.canInstall(rec, "RVFBody.SyntheticHeart"), "half-elves may take implants")
check(B.heritages.halfelf.maxLevel == 5 and not B.canChooseBranch(rec, "warden"), "half-elf: level 5 cap, no path")

cur = H
rec = B.Server.record(H)
check(rec.heritage == "human", "no elf trait gives human heritage")
table.insert(H.inv, item("Base.Scalpel")); table.insert(H.inv, item("Base.SutureNeedle")); table.insert(H.inv, item("Base.AlcoholWipes"))
local t = B.findTools(H)
check(t.ok and t.sterile, "tools found")
check(B.chance(H, H, "heart", "RVFBody.SyntheticHeart", t) == 33, "self heart chance 30+18+5-20 = 33")
check(B.chance(H, H, "ears", "RVFBody.ElvenEarGraft", t) == 53, "elven graft on own ears 30+18+5 = 53")
table.insert(H.inv, item("Base.FM_SurgKitBasic"))
check(B.chance(H, H, "ears", "RVFBody.ElvenEarGraft", B.findTools(H)) == 58, "basic surgery kit adds 5")
table.insert(H.inv, 1, item("Base.FM_SurgKitField"))
check(B.chance(H, H, "ears", "RVFBody.ElvenEarGraft", B.findTools(H)) == 63, "field surgery kit adds 10 and wins over the basic kit")
table.remove(H.inv, 1); table.remove(H.inv)
check(B.canInstall(rec, "RVFBody.ElvenEarGraft"), "humans can take the elven ear graft")

local heart = item("RVFBody.SyntheticHeart", 90); table.insert(H.inv, heart)
rolls = { 10, 3 }
check(B.Server.operate(H, H, heart, nil, "install") == true, "install succeeds on roll 10 < 38")
rec = ModData.get("RVFBody_sam")
check(rec.slots.heart and rec.slots.heart.power == 50 and rec.slots.heart.cond == 90, "heart slot filled, power 50, cond 90")
check(H.parts.Torso_Upper.cut and H.parts.Torso_Upper.pain == 30, "surgery cut and pain on upper torso")
check(not H.parts.Torso_Upper.infected, "sterile: no infection")
check(H.inv[2].used == 1, "suture needle used")

local eye = item("RVFBody.OpticImplant"); table.insert(H.inv, eye)
rolls = { 99, 99 }
H.parts.Head.infected = false
local okEye = B.Server.operate(H, H, eye, nil, "install")
check(okEye == false, "eye install fails on roll 99")
check(H.parts.Head.deep and H.parts.Head.pain == 60, "failure: deep wound and pain 60")
local back = nil; for _, it in ipairs(H.inv) do if it.ft == "RVFBody.OpticImplant" then back = it end end
check(back and back.cond == 60, "failed implant returned with 60 condition")

H.stats.ENDURANCE = 0.4
fire("EveryOneMinute")
check(H.stats.ENDURANCE > 0.4, "synthetic heart adds endurance")
for i = 1, 3 do fire("EveryHours") end
rec = ModData.get("RVFBody_sam")
check(rec.slots.heart.power == 44, "heart drains 2 per hour")
check(rec.genes.xp == 0, "humans gain no genetics xp")

table.insert(H.inv, item("Base.Battery"))
B.Server.charge(H)
rec = ModData.get("RVFBody_sam")
check(rec.slots.heart.power == 100, "battery charges heart to 100")

rolls = { 0 }
check(B.Server.operate(H, H, nil, "heart", "remove") == true, "removal succeeds")
rec = ModData.get("RVFBody_sam")
check(rec.slots.heart == nil, "heart slot empty after removal")
local got = false; for _, it in ipairs(H.inv) do if it.ft == "RVFBody.SyntheticHeart" then got = true end end
check(got, "heart returned to inventory")

local graft = item("RVFBody.RegenerativeGraft"); table.insert(H.inv, graft); table.insert(H.inv, item("Base.SutureNeedle"))
rolls = { 0, 3 }
B.Server.operate(H, H, graft, nil, "install")
for i = 1, 72 do fire("EveryHours") end
rec = ModData.get("RVFBody_sam")
check(rec.slots.skin and rec.slots.skin.settle == 100, "graft settles in 72 hours (rejection roll at max float never hits)")
fire("EveryOneMinute")
check(rec.granted["base:fasthealer"], "settled graft grants Fast Healer")

local function heart(tier, cond)
    local it = item("RVFBody.SyntheticHeart", cond)
    if tier then it.md[B.TIER_ITEM_KEY] = tier end
    return it
end
local mil = heart("military"); table.insert(H.inv, mil); table.insert(H.inv, item("Base.SutureNeedle"))
check(B.itemTier(mil) == "military" and B.itemTier(heart()) == "medical", "tier read from the item, medical when unmarked")
rolls = { 0, 3 }
B.Server.operate(H, H, mil, nil, "install")
rec = ModData.get("RVFBody_sam")
check(rec.slots.heart and rec.slots.heart.tier == "military", "installed heart keeps its Military tier")
local fx = B.collect(rec)
check(math.abs(fx.endurance - 0.003 * 1.25) < 1e-9, "Military heart works at 125%")
local caps = B.capacities(H, rec, nil)
check(math.abs(caps.pumping - 125) < 1e-9 and caps.sight == 100, "blood pumping 125%, sight 100%")
H.parts.Torso_Upper.health = 50
check(math.abs(B.capacities(H, rec, nil).breathing - 50) < 1e-9, "a hurt upper torso halves breathing")
H.parts.Torso_Upper.health = 100

check(B.Server.toggle(H, "heart") and rec.slots.heart.off, "heart switched off")
check(B.collect(ModData.get("RVFBody_sam")).endurance == nil, "a switched-off implant does nothing")
local p0 = ModData.get("RVFBody_sam").slots.heart.power
fire("EveryHours")
check(ModData.get("RVFBody_sam").slots.heart.power == p0, "a switched-off implant uses no power")
B.Server.toggle(H, "heart")
check(not ModData.get("RVFBody_sam").slots.heart.off, "heart switched back on")

ModData.get("RVFBody_sam").slots.heart.cond = 50
local kit = item("RVFBody.ImplantRepairKit"); table.insert(H.inv, kit)
H.perks.Electricity = 2
check(B.Server.repair(H, "heart") and ModData.get("RVFBody_sam").slots.heart.cond == 50 + 15 + 10 + 6, "repair kit: 15 + 5 x Electrical + 2 x First Aid")
check(kit.used == 1, "repair uses one charge of the kit")

H.perks.Fitness = 1; H.perks.Strength = 1
rec = ModData.get("RVFBody_sam")
check(B.capacity(H) == 4 and B.Server.overCapacity(H, rec) == 7 - 4, "capacity 4, load 7 (military heart 5 + graft 2)")
H.stats.STRESS = 0
rolls = { 0, 0 }
fire("EveryHours")
check(math.abs(H.stats.STRESS - 0.06) < 1e-9, "over capacity by 3: stress +0.06 an hour")
H.perks.Fitness = nil; H.perks.Strength = nil

RVFBody_OnAntiRejection(item("RVFBody.AntiRejectionPills"), H)
check(ModData.get("RVFBody_sam").antiRej == 124, "anti-rejection pills last 24 hours")

rolls = { 0 }
B.Server.operate(H, H, nil, "heart", "remove")
local back2
for _, it in ipairs(H.inv) do if it.ft == "RVFBody.SyntheticHeart" and it.md[B.TIER_ITEM_KEY] then back2 = it end end
check(back2 and back2.md[B.TIER_ITEM_KEY] == "military" and back2.name == "RVFBody.SyntheticHeart (UI_rvfbody_tier_military)", "removed heart keeps its tier and name")

local L = B.lineages()
check(L[1].id == "human" and L[2].id == "highelf" and L[2].cost == 7 and not L[2].implants and #L[2].paths == 2, "lineage table: human first, high elf 7 points, no implants, two paths")
check(B.canStartWith("halfelf", "RVFBody.SyntheticHeart") and not B.canStartWith("woodelf", "RVFBody.SyntheticHeart"), "half-elves may start with implants, wood elves not")
local N = makePlayer("nia", {})
cur = N
N.hours = 0
local got1 = B.Server.grantStartingImplants(N, { "RVFBody.SyntheticHeart", "RVFBody.OpticImplant", "RVFBody.NeuralRegulator" })
check(#got1 == 2 and ModData.get("RVFBody_nia").slots.heart.power == 100, "start: heart 6 + optic 4 fit capacity 12, regulator 5 refused")
check(#B.Server.grantStartingImplants(N, { "RVFBody.SpinalDampener" }) == 0, "starting implants only once")
cur = H
H.hours = 1
rec = B.Server.record(H)
check(rec.slots.skin == nil, "new character (hours went back) gets a fresh record")
check(xp == 140, "XP: 5 good and 1 failed operations (First Aid) and one repair (Electrical 5)")


local nImp, nSlot = 0, #B.slotOrder
for _ in pairs(B.implants) do nImp = nImp + 1 end
check(nImp == 29 and nSlot == 13, "wave two: 29 implants on 13 slots")
check(not B.needsPower(B.implants["RVFBody.KineticCore"]) and not B.needsPower(B.implants["RVFBody.SubdermalArmour"]) and B.needsPower(B.implants["RVFBody.ZoomOptic"]), "power sources and armour need no charge")

local K = makePlayer("kai", {})
cur = K
local kr = B.Server.record(K)
local function slot(id, fullType, extra)
    local e = { item = fullType, cond = 100, tier = "medical", power = 50, q = 1 }
    for k, v in pairs(extra or {}) do e[k] = v end
    kr.slots[id] = e
    return e
end
local kh = slot("heart", "RVFBody.SyntheticHeart", { power = 10 })
slot("power", "RVFBody.KineticCore", { power = nil })
fire("EveryOneMinute")
K.x = K.x + 10
fire("EveryOneMinute")
check(math.abs(kh.power - (10 + 0.4 * 1.1)) < 1e-9, "kinetic core: walking 10 tiles charges 0.44 at medical tier")
K.x = K.x + 100
fire("EveryOneMinute")
check(math.abs(kh.power - (10 + 0.4 * 1.1)) < 1e-9, "kinetic core ignores a jump of 100 tiles")

slot("power", "RVFBody.ChargePort", { power = nil })
K.vehicle = { isEngineRunning = function() return true end }
local before = kh.power
fire("EveryOneMinute")
check(math.abs(kh.power - (before + 1.5 * 1.1)) < 1e-9, "charge port: a running engine charges 1.65 a minute")
K.vehicle = nil

slot("power", "RVFBody.MetabolicCell", { power = nil })
kh.power = 50; K.stats.HUNGER = 0.2
fire("EveryHours")
check(math.abs(kh.power - (50 - 2 + 6 * 1.1)) < 1e-9 and math.abs(K.stats.HUNGER - 0.23) < 1e-9, "metabolic cell: +6.6 power for 0.03 hunger an hour")
kr.slots.power = nil

K.stats.WETNESS = 50; kh.power = 50
fire("EveryOneMinute")
check(math.abs(kh.power - 49.7) < 1e-9, "soaked: powered implants lose 0.3 a minute")
K.stats.WETNESS = 80; rolls = { 0 }
fire("EveryHours")
check(kh.power == 0 and kh.cond < 91, "soaked through: a water short empties power and costs condition")
SandboxVars.RVFBody.WaterShorts = false; kh.power = 50; rolls = { 0 }
fire("EveryHours")
check(kh.power == 48, "sandbox switch turns water shorts off")
SandboxVars.RVFBody.WaterShorts = nil; K.stats.WETNESS = 0

kh.fault = "leak"; kh.power = 50
fire("EveryHours")
check(kh.power == 46, "power leak drains twice as fast")
K.perks.Electricity = 4
local kk = item("RVFBody.ImplantRepairKit"); table.insert(K.inv, kk)
check(B.Server.repair(K, "heart") and kh.fault == nil, "repair kit at Electrical 4 fixes the fault")

table.insert(K.inv, item("Base.Scalpel")); table.insert(K.inv, item("Base.SutureNeedle")); table.insert(K.inv, item("Base.AlcoholWipes"))
local crude = item("RVFBody.ZoomOptic"); crude.md[B.TIER_ITEM_KEY] = "crude"; table.insert(K.inv, crude)
rolls = { 0, 0, 1 }
B.Server.operate(K, K, crude, nil, "install")
check(kr.slots.eyes and kr.slots.eyes.fault == "twitch", "crude part can go in faulty (twitch)")
rolls = { 0 }
B.Server.operate(K, K, nil, "eyes", "remove")
local back3
for _, it in ipairs(K.inv) do if it.ft == "RVFBody.ZoomOptic" then back3 = it end end
check(back3 and back3.md[B.FAULT_ITEM_KEY] == "twitch", "a removed implant keeps its fault")
table.insert(K.inv, item("Base.SutureNeedle"))
rolls = { 99, 10, 2 }
B.Server.operate(K, K, back3, nil, "install")
check(kr.slots.eyes and kr.slots.eyes.fault == "twitch", "failed surgery can still seat it, faulty")
kr.slots.eyes = nil

slot("heart", "RVFBody.SecondHeart", { power = 60 })
K.overall = 10; K.parts.Torso_Upper.health = 20
fire("OnPlayerGetDamage", K, "BLEEDING", 1)
check(K.overall == 35 and K.parts.Torso_Upper.health == 45 and kr.slots.heart.power == 0, "second heart: surges at low health and empties")
K.overall = 10
fire("OnPlayerGetDamage", K, "BLEEDING", 1)
check(K.overall == 10, "second heart needs half a charge to surge again")
K.overall = 100; kr.slots.heart = nil

slot("skeleton", "RVFBody.BoneLacing")
slot("blood", "RVFBody.ClottingNanites")
local tp = K.parts.Torso_Lower
tp.frac, tp.bleed = 10, 5
fire("EveryOneMinute")
tp.frac, tp.bleed = 9.5, 4.8
fire("EveryOneMinute")
check(math.abs(tp.frac - (9.5 - 0.5 * 1.1)) < 1e-9 and math.abs(tp.bleed - (4.8 - 0.2 * 1.1)) < 1e-9, "bone lacing and clotting nanites a little more than double healing at medical tier")
tp.frac, tp.bleed = 0, 0

slot("brain", "RVFBody.PainEditor")
K.parts.Head.pain = 80
fire("EveryOneMinute")
check(math.abs(K.parts.Head.pain - 50 * (1 - 0.4 * 1.1)) < 1e-9, "pain editor caps wound pain at 28")

slot("spine", "RVFBody.LoadSpine")
fire("EveryOneMinute")
check(K.maxW == 11, "load spine: carry 3 more (2.7 rounded)")
kr.slots.spine = nil
fire("EveryOneMinute")
check(K.maxW == 8, "carry weight back after removal")
do
local refreshed = 0
RVFCarry = { refresh = function() refreshed = refreshed + 1 end }
slot("spine", "RVFBody.LoadSpine")
fire("EveryOneMinute")
fire("EveryOneMinute")
check(K.maxW == 8 and refreshed == 1, "with RVF Carry on the list it hears of the change once and does the adding")
kr.slots.spine = nil
fire("EveryOneMinute")
RVFCarry = nil
end

slot("skin", "RVFBody.SubdermalArmour")
fire("EveryOneMinute")
check(B.Server.wornImplantItem(K, "RVFBody.SubdermalPlating") ~= nil, "subdermal armour wears its hidden plating")
kr.slots.skin = nil
fire("EveryOneMinute")
check(B.Server.wornImplantItem(K, "RVFBody.SubdermalPlating") == nil and #K.worn == 0, "plating taken off with the implant")

check(B.Server.setLook(K, { body = "F_ElfSlender", ears = "bad value!", hair = "x" }) and kr.look.body == "F_ElfSlender" and kr.look.ears == nil and kr.look.hair == nil, "look: body id stored, bad values and unknown keys ignored")
check(B.Server.setLook(K, { skin = "RVFBodyModel/F_DarkElf1" }) and kr.look.skin == "RVFBodyModel/F_DarkElf1" and kr.look.body == "F_ElfSlender", "look: a skin id with one folder is stored beside the body")
check(B.Server.setLook(K, { skin = "../x/y" }) and kr.look.skin == "RVFBodyModel/F_DarkElf1", "look: a skin path that climbs folders is ignored")
check(B.Server.setLook(K, { height = "103" }) and kr.look.height == "103" and kr.look.body == "F_ElfSlender", "look: a height percent is stored beside the body")
check(B.Server.setLook(K, { height = "1.06" }) and B.Server.setLook(K, { height = "1060" }) and kr.look.height == "103", "look: a height that is not a 2 or 3 digit percent is ignored")
check(B.Server.setLook(K, { height = "125" }) and kr.look.height == "105", "look: a height past the lineage's range is pulled back inside it (human 95 to 105)")
check(B.Server.setLook(P, { height = "100" }) and B.Server.record(P).look.height == "103", "look: a high elf is at least 103")


local G = makePlayer("gil", {})
cur = G
rolls = { 0 }
local gr = B.Server.record(G)
check(gr.blood.ml == 5000 and gr.blood.type == "O+", "new record: 5 litres of blood and a blood type")
fire("EveryOneMinute")
G.parts.Torso_Lower.bleedOn = true
fire("EveryOneMinute")
check(gr.blood.ml == 4996, "one bleeding wound loses 4 ml a minute")
dayMinutes = 45
fire("EveryOneMinute")
check(gr.blood.ml == 4994, "with 45 minute days a game minute is half as long, so the wound (which bleeds on real time) loses half")
gr.organs.liver, G.stats.FOOD_SICKNESS = 60, 0
fire("EveryOneMinute")
local halfDay = G.stats.FOOD_SICKNESS
dayMinutes = 90
G.stats.FOOD_SICKNESS = 0
fire("EveryOneMinute")
check(math.abs(halfDay - 0.15) < 1e-9 and math.abs(G.stats.FOOD_SICKNESS - 0.3) < 1e-9, "a bruised liver's sickness follows real time like the game's own recovery (0.15 at 45 minute days, 0.3 at 90)")
gr.organs.liver, gr.blood.ml = nil, 4996
G.parts.Torso_Lower.deep = true
fire("EveryOneMinute")
check(gr.blood.ml == 4988, "a deep wound loses 8 ml a minute")
G.parts.Torso_Lower.band = true
G.stats.HUNGER, G.stats.THIRST = 0.2, 0.2
fire("EveryOneMinute")
check(gr.blood.ml == 4990, "bandaged: no loss, blood refills 2 ml a minute when fed and watered")
gr.slots.blood = { item = "RVFBody.MarrowGraft", cond = 100, settle = 100, q = 1 }
fire("EveryOneMinute")
check(gr.blood.ml == 4994, "marrow graft doubles the refill")
gr.slots.blood = nil
G.parts.Torso_Lower.bleedOn, G.parts.Torso_Lower.deep, G.parts.Torso_Lower.band = false, false, false

gr.blood.ml = 3000
G.stats.ENDURANCE, G.stats.FATIGUE = 0.5, 0
fire("EveryOneMinute")
check(G.stats.ENDURANCE < 0.5 and G.stats.FATIGUE > 0, "60% blood: endurance drains, tiredness grows")
check(math.abs(B.capacities(G, gr, nil).pumping - 100 * gr.blood.ml / 5000 / 0.8) < 1e-6, "low blood lowers blood pumping")
gr.blood.ml = 5000

rolls = { 0, 0 }
G.parts.Torso_Upper.health = 70
fire("EveryOneMinute")
check(gr.organs.heart == 30, "a 30 point hit to the chest bruises the heart")
check(math.abs(B.capacities(G, gr, nil).pumping - 70 * (1 - 0.6 * 0.3)) < 1e-6, "bruised heart: pumping 82% of the hurt chest's 70%")
fire("EveryHours")
check(gr.organs.heart == 29, "organs heal 1 a hour")
gr.slots.lungs = { item = "RVFBody.RespiratorLungs", cond = 100, power = 50, tier = "medical", q = 1 }
rolls = { 0, 1 }
G.parts.Torso_Upper.health = 40
fire("EveryOneMinute")
check(gr.slots.lungs.cond == 85 and gr.organs.lungs == nil, "a hit on an implant slot wears the implant instead")
gr.slots.lungs = nil
G.parts.Torso_Upper.health = 100
fire("EveryOneMinute")

rolls = { 0 }
G.parts.Head.health = 80
fire("EveryOneMinute")
check(gr.concussion == 100 + 4, "a 20 point blow to the head: concussion for 4 to 8 hours")
gr.concussion = nil
gr.slots.brain = { item = "RVFBody.NeuralRegulator", cond = 100, power = 50, tier = "medical", q = 1 }
rolls = { 0 }
G.parts.Head.health = 60
fire("EveryOneMinute")
check(gr.concussion == 100 + 2, "neural regulator halves a concussion")
gr.slots.brain = nil
G.parts.Head.health = 100
fire("EveryOneMinute")
gr.concussion = nil
rolls = { 0 }
fire("OnPlayerGetDamage", G, "CARHITDAMAGE", 12)
check(gr.concussion == 104, "being run down at 45 mph concusses")
gr.concussion = nil
SandboxVars.DamageToPlayerFromHitByACar = 1
fire("OnPlayerGetDamage", G, "CARHITDAMAGE", 12)
check(gr.concussion == nil, "no concussion from a car when the sandbox says cars don't hurt players")
SandboxVars.DamageToPlayerFromHitByACar = nil

local chance = B.Server.concussionChance
fire("OnPlayerGetDamage", G, "CARCRASHDAMAGE", 24)
check(gr.concussion == nil and chance("CARCRASHDAMAGE", 24) == 0, "a crash that takes off 18 mph never concusses")
check(chance("CARCRASHDAMAGE", 33.5) == 12.75 and chance("CARCRASHDAMAGE", 45) == 30 and chance("CARCRASHDAMAGE", 200) == 90,
    "crash chances: 13% at 25 mph lost, 30% at 34, never above 90%")
check(chance("FALLDOWN", 14) == 0 and chance("FALLDOWN", 21) == 9 and chance("BLEEDING", 50) == 0, "falls: a hop never, one floor 9%, bleeding never")
rolls = { 30 }
fire("OnPlayerGetDamage", G, "CARCRASHDAMAGE", 45)
check(gr.concussion == nil, "a crash at 30%: a roll of 30 gets away with it")
rolls = { 29, 0 }
fire("OnPlayerGetDamage", G, "CARCRASHDAMAGE", 45)
check(gr.concussion == 104, "a crash at 30%: a roll of 29 concusses")
gr.concussion = nil
RVFSeatBelts = { concussionShare = function() return 0.33 end }
rolls = { 10 }
fire("OnPlayerGetDamage", G, "CARCRASHDAMAGE", 45)
check(gr.concussion == nil, "with RVF Seat Belts, a belt leaves a third of the risk: a roll of 10 does not concuss")
RVFSeatBelts = nil

gr.blackoutAt = nil
local say, logged = print, {}
print = function(line) table.insert(logged, line) end
local first, second = B.Server.blackout(G, gr, "a test"), B.Server.blackout(G, gr, "a test")
B.Server.concuss(G, gr, "a test")
SandboxVars.RVFBody.PowerDrain, SandboxVars.RVFBody.Blackouts = 2, true
fire("OnGameStart")
print = say
SandboxVars.RVFBody.PowerDrain, SandboxVars.RVFBody.Blackouts = 1, nil
check(first and not second, "blackout, then not again within half an hour")
check(logged[1]:find("blackout of 60 s from a test, blood at 100%", 1, true) and logged[2]:find("concussion of 4 h from a test", 1, true) and #logged == 3,
    "a blackout and a concussion each log one line with the cause: " .. logged[1])
check(logged[3]:find("^%[RVFBody%] settings: Blackouts=true .*PowerDrain=2"), "the start logs the sandbox settings: " .. logged[3])
gr.concussion = nil
gr.blackoutAt = nil
SandboxVars.RVFBody.Blackouts = false
check(not B.Server.blackout(G, gr, "a test"), "sandbox switch turns blackouts off")
SandboxVars.RVFBody.Blackouts = nil

check(B.canGiveBlood("O-", "AB+") and B.canGiveBlood("B+", "AB+") and B.canGiveBlood("A-", "A+"), "blood types: O- to anyone, B+ to AB+, A- to A+")
check(not B.canGiveBlood("A+", "A-") and not B.canGiveBlood("A-", "B+") and not B.canGiveBlood("AB-", "O-"), "blood types: no A+ to A-, A- to B+, AB- to O-")
check(B.rollBloodType(37) == "O+" and B.rollBloodType(38) == "A+" and B.rollBloodType(99) == "AB-", "blood type rolls follow the table")

local bagE = item("RVFBody.BloodBagEmpty"); table.insert(G.inv, bagE)
check(B.Server.drawBlood(G, G, bagE) and gr.blood.ml == 4550, "drawing blood takes 450 ml")
local full
for _, it in ipairs(G.inv) do if it.ft == "RVFBody.BloodBag" then full = it end end
check(full and full.md.RVFBodyBloodType == "O+" and full.name == "RVFBody.BloodBag (O+)", "the bag carries the donor's type")
local R = makePlayer("rae", {})
cur = R
rolls = { 38 }
local rr = B.Server.record(R)
rr.blood.ml = 3000
cur = G
check(B.Server.transfuse(G, R, full) and rr.blood.ml == 3450, "O+ blood into A+: 450 ml more")
local bad = item("RVFBody.BloodBag"); bad.md.RVFBodyBloodType = "B+"; table.insert(G.inv, bad)
R.stats.FOOD_SICKNESS = 0
check(B.Server.transfuse(G, R, bad) and rr.blood.ml == 3450 and R.stats.FOOD_SICKNESS == 40, "B+ into A+: no blood, a bad reaction")
gr.blood.ml = 3500
check(not B.Server.drawBlood(G, G, item("RVFBody.BloodBagEmpty")), "no drawing below 80% blood")

MF = { createMoodle = function() end, getMoodle = function() return nil end }
dofile(ROOT .. "/media/lua/client/RVFBody_Moodles.lua")
gr.blood.ml = 2000; gr.concussion = 103
gr.slots.heart = { item = "RVFBody.SyntheticHeart", cond = 100, power = 5, tier = "medical", q = 1 }
local lv = B.Moodles.levels(G, gr)
check(lv.RVFBloodLoss == 4 and lv.RVFConcussion == 2 and lv.RVFLowPower == 2 and lv.RVFOverload == 0 and lv.RVFRejection == 0, "moodle levels: bleeding out, concussion, low power")

check(Fletcher.woods.sunbark and Fletcher.woods.ironbark and Fletcher.techs.elven_eye and Fletcher.techs.elven_hush, "elven woods and techniques registered with Fletcher")
local function elf(name, heritage, level)
    local e = makePlayer(name, heritage == "human" and {} or { "rvfbody:" .. heritage })
    local r = B.Server.record(e)
    r.genes.level = level
    return e, r
end
local E1, e1 = elf("ari", "highelf", 1)
B.Server.grantLore(E1, e1)
check(E1.recipes.RVF_BakeWaybread and not E1.recipes.RVF_ForgeMoonsteel and not E1.recipes.RVF_SewElvenCloak and not Fletcher.taught["ari:elven_eye"], "a level 1 elf knows waybread only")
e1.genes.level = 5
B.Server.grantLore(E1, e1)
check(E1.recipes.RVF_ForgeElvenLongsword and E1.recipes.RVF_ForgeElvenGlaive and E1.recipes.RVF_ForgeMoonsteel and Fletcher.taught["ari:elven_eye"] and not Fletcher.taught["ari:elven_hush"], "a level 5 elf forges longswords and has the elven eye")
check(E1.recipes.RVF_SewElvenCloak and E1.recipes.RVF_ForgeElvenMail, "a level 5 elf sews the cloak and forges moonsteel mail")
check(E1.recipes.RVF_SewElvenRobe, "a level 5 elf sews the battle robe")
local E2, e2 = elf("hal", "halfelf", 3)
B.Server.grantLore(E2, e2)
check(Fletcher.taught["hal:elven_eye"] and not E2.recipes.RVF_ForgeMoonsteel and not E2.recipes.RVF_ForgeElvenLongsword, "a level 3 half-elf has the elven eye but no forging yet")
check(E2.recipes.RVF_SewElvenCloak and not E2.recipes.RVF_ForgeElvenMail, "a level 3 half-elf sews the cloak but forges no mail")
check(not E2.recipes.RVF_SewElvenRobe, "a half-elf sews no battle robe before level 4")
local E3, e3 = elf("hum", "human", 10)
B.Server.grantLore(E3, e3)
check(table.isempty(E3.recipes), "humans learn no elven lore")
local W, w = elf("wyn", "woodelf", 4)
local stave = item("Fletcher.LongbowStave"); stave.id = 7; table.insert(W.inv, stave)
local stick = item("Base.LongStick"); stick.id = 8; table.insert(W.inv, stick)
cur = W
check(B.Server.singStave(W, 7, "ironbark") and stave.md.fl_wood == "ironbark", "a wood elf sings a stave into ironbark")
check(not B.Server.singStave(W, 8, "sunbark"), "only bow staves can be sung")
local stave2 = item("Fletcher.BowStave"); stave2.id = 9; table.insert(E1.inv, stave2)
cur = E1
check(not B.Server.singStave(E1, 9, "ironbark") and B.Server.singStave(E1, 9, "sunbark"), "a high elf sings sunbark, not ironbark")

require "RVFBody/Forge"
check(B.gradeFor(0).id == "rough" and B.gradeFor(13).id == "rough" and B.gradeFor(14).id == "common" and B.gradeFor(46).id == "fine" and B.gradeFor(200).id == "masterwork", "grades rise with the score and never roll heirloom")
check(B.gradeScore(-2, 0, true, 0, 0) == 0 and B.gradeScore(2, 5, true, 5, 10) == 51 and B.gradeScore(2, 5, false, 5, 10) == 41, "score = skill margin, lore (full elves count double), tools and the roll")
check(B.lookType("RVFBody.ElvenLongsword", "woodelf") == "RVFBody.ElvenLongswordWood" and B.lookType("RVFBody.ElvenDaggerWood", "darkelf") == "RVFBody.ElvenDaggerDark"
    and B.lookType("RVFBody.ElvenGlaive", "highelf") == "RVFBody.ElvenGlaive" and B.lookType("RVFBody.ElvenMail", "woodelf") == "RVFBody.ElvenMailWood"
    and B.lookType("RVFBody.ElvenCloak", "darkelf") == "RVFBody.ElvenCloakDark" and B.lookType("RVFBody.ElvenCloak", "halfelf") == "RVFBody.ElvenCloak", "each lineage forges and sews its own look")
check(B.heirloomName(0, 0) == "Aeranor" and B.heirloomName(13, 12) == "Vaewen", "heirloom names come from elven syllables")
local function weapon(ft, id)
    local it = item(ft); it.cls = "HandWeapon"; it.id = id; it.min, it.max, it.crit, it.clc = 2, 3, 25, 35
    function it:getID() return self.id end
    function it:getMinDamage() return self.min end
    function it:setMinDamage(v) self.min = v end
    function it:getMaxDamage() return self.max end
    function it:setMaxDamage(v) self.max = v end
    function it:getCriticalChance() return self.crit end
    function it:setCriticalChance(v) self.crit = v end
    function it:getConditionLowerChance() return self.clc end
    function it:setConditionLowerChance(v) self.clc = v end
    function it:getConditionMax() return 100 end
    return it
end
local sw = weapon("RVFBody.ElvenLongsword", 31)
B.setGrade(sw, "masterwork", "Ari Moon")
check(math.abs(sw.max - 3.48) < 1e-9 and sw.crit == 30 and sw.clc == 53 and sw.custom and sw.name:find("masterwork") and sw.md.rvfMaker == "Ari Moon" and sw.md.Tooltip == "Tooltip_RVFBody_Blade_masterwork", "masterwork: more damage, crit and wear life, named and signed")
sw.crit, sw.clc = 25, 35
check(B.applyGrade(sw) and sw.crit == 30 and sw.clc == 53 and not B.applyGrade(sw), "a piece whose stats came back from its script gets its grade again, and only when they differ")
B.applyGrade(sw, true)
check(sw.crit == 30 and sw.clc == 53 and math.abs(sw.max - 3.48) < 1e-9, "re-applying uses the saved base stats, so it never stacks")
check(B.isMasterworkPiece(sw) and B.isMasterworkPiece(item("Base.Charcoal")) and not B.isMasterworkPiece(weapon("RVFBody.ElvenDagger", 32)), "only masterwork pieces can be tempered")
local smithBag = {}
local bag = { Remove = function(_, it) for i, x in ipairs(smithBag) do if x == it then table.remove(smithBag, i) end end end,
    AddItem = function(_, it) table.insert(smithBag, it) end }
local raw = weapon("RVFBody.ElvenShortsword", 33)
function raw:getContainer() return bag end
table.insert(smithBag, raw)
function instanceItem(ft) return weapon(ft, 34) end
local sent = {}
function sendRemoveItemFromContainer(_, it) table.insert(sent, "-" .. it.ft) end
function sendAddItemToContainer(_, it) table.insert(sent, "+" .. it.ft) end
function getItemNameFromFullType(t) return t end
local WS, ws = elf("wren", "woodelf", 6)
WS.perks.Blacksmith = 6
function WS:getDescriptor() return { getForename = function() return "Wren" end, getSurname = function() return "Ash" end } end
local hammer = item("Base.BallPeenHammer", 10)
function hammer:getConditionMax() return 10 end
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local data = { getRecipe = function() return { getName = function() return "RVF_ForgeElvenShortsword" end } end,
    getAllKeepInputItems = function() return list({ hammer }) end, getAllCreatedItems = function() return list({ raw }) end, getCharacter = function() return WS end }
rolls = { 30 }
B.onElvenForge(data, WS)
local made = smithBag[1]
check(#smithBag == 1 and made.ft == "RVFBody.ElvenShortswordWood" and made.md.rvfGrade == "masterwork" and made.md.rvfMaker == "Wren Ash" and sent[1] == "-RVFBody.ElvenShortsword" and sent[2] == "+RVFBody.ElvenShortswordWood",
    "a wood elf's forge swaps in the wood look, graded and signed (margin 2, lore 6, good tools, roll 30 = masterwork)")
local tdata = { getAllKeepInputItems = function() return list({ made, hammer }) end, getCharacter = function() return WS end }
rolls = { 0, 0 }
B.onTemperHeirloom(tdata, WS)
check(made.md.rvfGrade == "heirloom" and made.md.rvfGiven == "Aeranor" and made.name:find("Aeranor") and not B.isMasterworkPiece(made), "tempering makes a named heirloom, once")
B.Server.grantLore(WS, ws)
check(not WS.recipes.RVF_TemperHeirloom, "heirloom tempering needs elven lore level 8")
ws.genes.level = 8
B.Server.grantLore(WS, ws)
check(WS.recipes.RVF_TemperHeirloom, "a level 8 elf can temper heirlooms")
local HE, he = elf("hale", "halfelf", 5)
B.Server.grantLore(HE, he)
check(HE.recipes.RVF_ForgeElvenMail and not HE.recipes.RVF_TemperHeirloom, "a level 5 half-elf (their top level) forges mail but never heirlooms")
check(HE.recipes.RVF_ForgeElvenVambrace and HE.recipes.RVF_ForgeElvenGreave and not HE.recipes.RVF_ForgeElvenCuirass and not HE.recipes.RVF_ForgeElvenHelm,
    "a half-elf forges vambraces and greaves but never the cuirass or helm")
local P7, p7 = elf("pell", "highelf", 6)
B.Server.grantLore(P7, p7)
check(P7.recipes.RVF_ForgeElvenHelm and P7.recipes.RVF_ForgeElvenPauldron and P7.recipes.RVF_ForgeElvenCuisse and not P7.recipes.RVF_ForgeElvenCuirass, "a level 6 elf forges helm, pauldrons and cuisses")
p7.genes.level = 7
B.Server.grantLore(P7, p7)
check(P7.recipes.RVF_ForgeElvenCuirass, "the cuirass needs elven lore level 7")
check(P7.recipes.RVF_ForgeElvenBoots and P7.recipes.RVF_ForgeElvenGorget and P7.recipes.RVF_ForgeElvenGauntlets
    and HE.recipes.RVF_ForgeElvenBoots and not HE.recipes.RVF_ForgeElvenGauntlets and not HE.recipes.RVF_ForgeElvenGorget, "elves learn boots, gorget and gauntlets; half-elves learn the boots")
check(B.lookType("RVFBody.ElvenBoots", "woodelf") == "RVFBody.ElvenBootsWood" and B.isGradable(item("RVFBody.ElvenGauntletsDark"))
    and B.FORGE_SKILL.RVF_ForgeElvenBoots == 4, "the new pieces are graded and take the smith's look")

local realRequire = require
require = function() return true end
dofile(ROOT .. "/media/lua/server/Items/RVFBody_Distributions.lua")
require = realRequire
local cyberType
for fullType, def in pairs(B.implants) do if def.kind == "cyber" then cyberType = fullType end end
local found = item(cyberType)
local ok = pcall(fire, "OnFillContainer", "medical", "crate", { cls = "ItemContainer", getItems = function() return list({ found }) end })
check(ok and found.md[B.TIER_ITEM_KEY] ~= nil, "an implant found in a container gets its tier")
check(pcall(fire, "OnFillContainer", "Container", "Bag_DuffelBag", {}), "a bag's loot table, which the game passes in place of the bag, is left alone")
check(B.lookType("RVFBody.ElvenVambraceLeft", "darkelf") == "RVFBody.ElvenVambraceLeftDark" and B.lookType("RVFBody.ElvenHelm", "woodelf") == "RVFBody.ElvenHelmWood"
    and B.isGradable(item("RVFBody.ElvenGreaveRightWood")) and not B.isGradable(item("Base.Greave_Left")), "plate pieces are graded and take the smith's lineage look")
local function plate(ft, id)
    local it = item(ft); it.cls = "Clothing"; it.id = id; it.bite, it.scratch, it.bullet, it.clc = 85, 95, 20, 6
    function it:getID() return self.id end
    function it:getBiteDefense() return self.bite end
    function it:setBiteDefense(v) self.bite = v end
    function it:getScratchDefense() return self.scratch end
    function it:setScratchDefense(v) self.scratch = v end
    function it:getBulletDefense() return self.bullet end
    function it:setBulletDefense(v) self.bullet = v end
    function it:getConditionLowerChance() return self.clc end
    function it:setConditionLowerChance(v) self.clc = v end
    return it
end
local cu = plate("RVFBody.ElvenCuirass", 41)
B.setGrade(cu, "fine", "Pell")
check(math.abs(cu.bite - 93.5) < 1e-9 and cu.scratch == 100 and cu.clc == 8 and cu.name:find("fine"), "a fine cuirass guards better (capped at 100) and wears slower")
local swapped = plate("RVFBody.ElvenVambraceRight", 42)
swapped.md = { rvfGrade = "masterwork", rvfBase = { bite = 100, scratch = 100, bullet = 20, clc = 6 } }
B.applyGrade(swapped)
check(swapped.custom and swapped.name:find("masterwork") and swapped.clc == 9, "a piece moved to the other arm keeps its grade name and stats")

local dark, human = B.skinTones("darkelf"), B.skinTones("human")
local hasGame = false
for _, t in ipairs(dark) do hasGame = hasGame or t.game ~= nil end
check(#dark == 4 and dark[2].id == "DarkElfAsh" and dark[2].nameKey == "UI_rvfbody_tone_DarkElfAsh" and not hasGame and #human == 5 and human[3].game == 3,
    "dark elves pick from their own four tones; humans keep the game's five")
local half
for _, l in ipairs(B.lineages()) do if l.id == "halfelf" then half = l end end
check(half and #half.tones == 11 and #B.skinTones("nobody") == 5, "lineages carry their tones; an unknown heritage gets the human ones")
local ui = io.open(ROOT .. "/media/lua/shared/Translate/EN/UI.json"):read("*a")
local named = true
for _, t in ipairs(B.SKIN_TONES) do named = named and ui:find('"UI_rvfbody_tone_' .. t.id .. '"', 1, true) ~= nil end
check(named, "every skin tone has a name")

local SCRIPTS = ROOT .. "/media/scripts/"
local plateText = io.open(SCRIPTS .. "rvfbody_elven_plate.txt"):read("*a")
local clothingCount, missing = 0, nil
for item, ci in plateText:gmatch("item (Elven%w+)\n%s*{.-ClothingItem = ([%w_]+),") do
    clothingCount = clothingCount + 1
    local f = io.open(ROOT .. "/media/clothing/clothingItems/" .. ci .. ".xml")
    if f then
        local x = f:read("*a"); f:close()
        for model in x:gmatch("<m_%a+Model>media\\(models_X\\[%w_\\]+%.x)</m_") do
            local path = ROOT .. "/media/" .. model:gsub("\\", "/")
            if not io.open(path) then missing = missing or path end
        end
    else
        missing = missing or ci
    end
    if not B.isElvenPlateType("RVFBody." .. item) then missing = missing or item end
end
check(clothingCount == 39 and missing == nil, "39 plate items, each with its clothing file and Bob/Kate meshes (" .. clothingCount .. (missing and (", missing " .. missing) or "") .. ")")
local guids = io.open(ROOT .. "/media/fileGuidTable.xml"):read("*a")
check(select(2, guids:gsub("RVFBody_Elven", "")) == 51, "every elven clothing file is in the guid table")
local meshFiles = {}
for _, folder in ipairs({ "Skinned", "Static" }) do
    local dir = "models_X/" .. folder .. "/Clothes/"
    for name in io.popen('ls "' .. ROOT .. "/media/" .. dir .. '"'):lines() do meshFiles[(dir .. name):lower()] = true end
end
local emptyModel, lostMesh, files = nil, nil, 0
for name in guids:gmatch("clothingItems/(RVFBody_Elven%w+)%.xml") do
    files = files + 1
    local x = io.open(ROOT .. "/media/clothing/clothingItems/" .. name .. ".xml"):read("*a")
    if x:find("<m_%a+Model></m_") then emptyModel = emptyModel or name end
    for model in x:gmatch("<m_%a+Model>([^<]+)</m_") do
        local path = model:gsub("\\", "/"):lower()
        path = path:find("^media/") and path:sub(7) or ("models_x/" .. path .. ".x")
        if not meshFiles[path] then lostMesh = lostMesh or (name .. " " .. model) end
    end
end
check(files == 51 and emptyModel == nil, "no elven clothing file names an empty mesh: the game draws nothing when it switches to an empty second mesh"
    .. (emptyModel and (" (" .. emptyModel .. ")") or ""))
check(lostMesh == nil, "every mesh an elven clothing file names is in the mod" .. (lostMesh and (": " .. lostMesh) or ""))
local secondMeshes = 0
for item, ci in plateText:gmatch("item (Elven%w+)\n%s*{.-ClothingItem = ([%w_]+),") do
    local x = io.open(ROOT .. "/media/clothing/clothingItems/" .. ci .. ".xml"):read("*a")
    local alt = x:find("<m_AltMaleModel>[^<]+_ALT%.x</m_") and x:find("<m_AltFemaleModel>[^<]+_ALT%.x</m_")
    if item:find("^ElvenHelm") or item:find("^ElvenBoots") or item:find("^ElvenGauntlets") or item:find("^ElvenGorget") then
        if not x:find("m_Alt") then secondMeshes = secondMeshes + 1 end
    elseif alt then
        secondMeshes = secondMeshes + 1
    end
end
check(secondMeshes == 39, "plate worn over trousers or a jacket has a roomier second mesh; helm, boots, gauntlets and gorget fit under them and name none (" .. secondMeshes .. " of 39)")
local function clothingXml(name) return io.open(ROOT .. "/media/clothing/clothingItems/" .. name .. ".xml"):read("*a") end
check(clothingXml("RVFBody_ElvenBootsDark"):find("<m_Masks>8</m_Masks>\r?\n%s*<m_Masks>10</m_Masks>")
    and clothingXml("RVFBody_ElvenGauntlets"):find("<m_Masks>4</m_Masks>\r?\n%s*<m_Masks>6</m_Masks>")
    and not clothingXml("RVFBody_ElvenGorgetWood"):find("<m_Masks>", 1, true), "boots and gauntlets hide the bare feet and hands inside them")

local COVERS = {
    Jumper = { "Torso", "UpperArms", "ForeArms" }, ShirtNoSleeves = { "Torso" }, FullHelmet = { "Head" }, Shoes = { "Feet" }, Hands = { "Hands" },
    UpperArm_L = { "UpperArms" }, ForeArm_L = { "ForeArms" }, UpperLeg_L = { "UpperLegs" }, LowerLeg_L = { "LowerLegs" }, Neck = { "Neck" }, Groin = { "Groin" },
}
local armourText = io.open(SCRIPTS .. "rvfbody_elven_armour.txt"):read("*a") .. io.open(SCRIPTS .. "rvfbody_elven_lineages.txt"):read("*a")
for _, look in ipairs({ "", "Wood", "Dark" }) do
    local bite = {}
    for _, piece in ipairs({ "Mail", "Cuirass", "Helm", "Gorget", "PauldronLeft", "VambraceLeft", "Gauntlets", "CuisseLeft", "GreaveLeft", "Boots" }) do
        local block = (plateText .. armourText):match("item Elven" .. piece .. look .. "\n%s*(%b{})")
        for part in block:match("BloodLocation = ([^,]+),"):gmatch("[^;]+") do
            for _, zone in ipairs(COVERS[part]) do bite[zone] = (bite[zone] or 0) + tonumber(block:match("BiteDefense = (%d+)")) end
        end
    end
    local weakest, zones = 100, 0
    for _, v in pairs(bite) do zones, weakest = zones + 1, math.min(weakest, v) end
    check(zones == 10 and weakest >= 80, "the full " .. (look == "" and "High" or look) .. " set guards all ten zones from head to feet (weakest " .. weakest .. "% against bites)")
end
local mailXml = io.open(ROOT .. "/media/clothing/clothingItems/RVFBody_ElvenMailWood.xml"):read("*a")
local masks = {}
for m in mailXml:gmatch("<m_Masks>(%d+)</m_Masks>") do table.insert(masks, m) end
check(table.concat(masks, ",") == "12,13,14,3,5" and not mailXml:find("m_MasksFolder") and mailXml:find("bob_rvfelvenmail_alt", 1, true),
    "mail hides chest, waist, belt and arms beneath it, keeps the body's mask layout, and has its skirtless mesh for under jackets")
for _, name in ipairs({ "RVFBody_ElvenCloak", "RVFBody_ElvenCloakHoodDark", "RVFBody_ElvenRobe", "RVFBody_ElvenRobeWood", "RVFBody_ElvenCuirassDark" }) do
    local x = io.open(ROOT .. "/media/clothing/clothingItems/" .. name .. ".xml"):read("*a")
    local own = {}
    for m in x:gmatch("<m_Masks>(%d+)</m_Masks>") do table.insert(own, m) end
    check(x:find("<m_MasksFolder>none</m_MasksFolder>", 1, true), name .. " has its own texture layout, so no item worn over it may mask it")
    check(table.concat(own, ",") == (name:find("ElvenRobe") and "11,15" or ""), name .. " takes only what it covers off the clothes beneath: the robe the skirt sheets, the others nothing")
end

local order = { "SHIRT", "PANTS", "SWEATER", "PANTS_EXTRA", "JACKET", "CUIRASS", "ZED_DMG" }
local exclusive, altModel, hidden = {}, {}, {}
local function at(loc) for i, l in ipairs(order) do if l == loc then return i - 1 end end return -1 end
local fakeGroup = {
    getOrCreateLocation = function(_, loc) if at(loc) < 0 then table.insert(order, loc) end end,
    indexOf = function(_, loc) return at(loc) end,
    moveLocationToIndex = function(_, loc, index)
        if index < 0 or index >= #order then return end
        table.insert(order, index + 1, table.remove(order, at(loc) + 1))
    end,
    setExclusive = function(_, a, b) exclusive[a .. ">" .. b] = true end,
    setAltModel = function(_, over, target) altModel[over .. ">" .. target] = true end,
    setHideModel = function(_, over, target) hidden[over .. ">" .. target] = true end,
}
local savedLocations, savedRequire = ItemBodyLocation, require
ItemBodyLocation = setmetatable({ get = function(id) return id end }, { __index = function(_, k) return k end })
BodyLocations = { getGroup = function() return fakeGroup end }
function require(name) if name ~= "NPCs/BodyLocations" then return savedRequire(name) end end
dofile(ROOT .. "/media/lua/shared/NPCs/RVFBody_BodyLocations.lua")
ItemBodyLocation, require = savedLocations, savedRequire
check(table.concat(order, " ") == "SHIRT PANTS SWEATER PANTS_EXTRA rvfbody:mail rvfbody:robe JACKET CUIRASS ZED_DMG rvfbody:cloak rvfbody:cloakhood",
    "mail, then the robe, go over shirts, trousers and sweaters and under jackets; cloak and raised hood go on top (" .. table.concat(order, " ") .. ")")
check(altModel["JACKET>rvfbody:mail"] and altModel["BATH_ROBE>rvfbody:mail"] and not altModel["SWEATER>rvfbody:mail"],
    "a jacket over the mail swaps in the skirtless mesh; a sweater under it does not")
check(hidden["BOILERSUIT>rvfbody:mail"] and not altModel["BOILERSUIT>rvfbody:mail"], "a boiler suit hides the mail under it instead of showing its second mesh")
check(hidden["rvfbody:cloakhood>HAT"] and hidden["rvfbody:cloakhood>FULL_HAT"] and not hidden["rvfbody:cloakhood>SHOULDERPAD_LEFT"] and not exclusive["rvfbody:cloakhood>HAT"],
    "the raised hood hides hats and helmets under it without taking them off, and leaves shoulder plates in sight")
check(altModel["SHOULDERPAD_LEFT>rvfbody:cloak"] and altModel["SHOULDERPAD_RIGHT>rvfbody:cloakhood"] and exclusive["rvfbody:cloakhood>rvfbody:cloak"],
    "over shoulder plates both cloaks draw their armour mesh, and only one of hood up or hood down is worn")
check(altModel["JACKET>rvfbody:cloak"] and altModel["JACKET_BULKY>rvfbody:cloakhood"] and not altModel["SWEATER_HAT>rvfbody:cloak"],
    "jackets draw the roomier cloak too, so they no longer come through it")
check(altModel["CUIRASS>rvfbody:cloakhood"] and altModel["CUIRASS>rvfbody:cloak"],
    "a breastplate alone is enough for the armour mesh, so its back plate stays under the cloth")
check(altModel["CUIRASS>rvfbody:robe"] and altModel["THIGH_LEFT>rvfbody:robe"] and altModel["THIGH_RIGHT>rvfbody:robe"] and not altModel["JACKET>rvfbody:robe"],
    "a breastplate or a thigh plate loosens the robe; alone or under a jacket it fits the waist")
check(exclusive["rvfbody:robe>LONG_SKIRT"] and exclusive["rvfbody:robe>BATH_ROBE"] and exclusive["rvfbody:mail>LEFT_ARM"] and not exclusive["rvfbody:robe>PANTS"],
    "the robe replaces long skirts and long coats but goes over trousers")
local registries = io.open(ROOT .. "/media/registries.lua"):read("*a")
local armourText = io.open(SCRIPTS .. "rvfbody_elven_armour.txt"):read("*a")
check(registries:find('ItemBodyLocation.register("rvfbody:robe")', 1, true) and armourText:find("item ElvenRobe\n.-BodyLocation = rvfbody:robe,"),
    "the robe has its own registered body slot")
check(B.lookType("RVFBody.ElvenRobe", "darkelf") == "RVFBody.ElvenRobeDark" and B.lookType("RVFBody.ElvenRobe", "woodelf") == "RVFBody.ElvenRobeWood"
    and B.lookType("RVFBody.ElvenRobe", "highelf") == "RVFBody.ElvenRobe"
    and not B.isGradable(item("RVFBody.ElvenRobe")), "the robe takes its maker's lineage look and has no grade")
check(B.isGradable(item("RVFBody.ElvenMailDark")) and not B.isGradable(item("RVFBody.ElvenCloakWood")), "lineage mail is graded, cloaks are not")
local lineageText = io.open(SCRIPTS .. "rvfbody_elven_lineages.txt"):read("*a")
check(lineageText:find("item ElvenCloakHoodWood\n.-ClothingItemExtra = RVFBody.ElvenCloakWood,") and io.open(ROOT .. "/media/clothing/clothingItems/RVFBody_ElvenMailDark.xml"),
    "lineage cloaks swap hoods within their own look, and each look has its clothing file")
local sewBag = {}
local sbag = { Remove = function(_, it) for i, x in ipairs(sewBag) do if x == it then table.remove(sewBag, i) end end end,
    AddItem = function(_, it) table.insert(sewBag, it) end }
local cl = item("RVFBody.ElvenCloak")
function cl:getContainer() return sbag end
table.insert(sewBag, cl)
local oldInstance = instanceItem
function instanceItem(ft) return item(ft) end
B.onElvenSew({ getAllCreatedItems = function() return list({ cl }) end, getCharacter = function() return WS end }, WS)
instanceItem = oldInstance
check(#sewBag == 1 and sewBag[1].ft == "RVFBody.ElvenCloakWood" and not sewBag[1].md.rvfGrade, "a wood elf's sewn cloak comes out in the wood look, ungraded")

local function translation(file) return io.open(ROOT .. "/media/lua/shared/Translate/EN/" .. file):read("*a") end
local names, tips, recipeNames, unnamed = translation("ItemName.json"), translation("Tooltip.json"), translation("Recipes.json"), nil
for _, f in ipairs({ "rvfbody_elven_arms.txt", "rvfbody_elven_armour.txt", "rvfbody_elven_lineages.txt", "rvfbody_elven_plate.txt" }) do
    local text = io.open(SCRIPTS .. f):read("*a")
    for it in text:gmatch("\n    item (%w+)\n") do
        if not names:find('"RVFBody.' .. it .. '"', 1, true) then unnamed = unnamed or it end
    end
    for tip in text:gmatch("Tooltip = ([%w_]+),") do
        if not tips:find('"' .. tip .. '"', 1, true) then unnamed = unnamed or tip end
    end
    for r in text:gmatch("craftRecipe ([%w_]+)") do
        if not recipeNames:find('"' .. r .. '"', 1, true) then unnamed = unnamed or r end
    end
end
check(unnamed == nil, "every elven item, tooltip and recipe has its English text" .. (unnamed and (": " .. unnamed) or ""))

for _, f in ipairs({ "rvfbody_elven_arms.txt", "rvfbody_elven_armour.txt", "rvfbody_elven_lineages.txt", "rvfbody_elven_plate.txt", "rvfbody_items.txt" }) do
    local inInputs, bare = false, nil
    for line in io.lines(ROOT .. "/media/scripts/" .. f) do
        local word = line:match("^%s*(%a+)%s*$")
        if word == "inputs" or word == "outputs" then inInputs = word == "inputs" end
        if inInputs and line:match("^%s*item %d+ [%w_]+%.[%w_]+") then bare = bare or line end
    end
    check(bare == nil, f .. ": recipe inputs name items in brackets (42.23 refuses a bare Module.Item there)" .. (bare and (": " .. bare) or ""))
end

function getPlayer() return nil end
local DY = makePlayer("dee", {})
cur = DY
local dyr = B.Server.record(DY)
dyr.slots.spine = { item = "RVFBody.LoadSpine", cond = 100, tier = "medical", power = 100 }
fire("EveryOneMinute")
local DY2 = makePlayer("dee", {})
DY2.hours = DY.hours
cur = DY2
fire("EveryOneMinute")
check(DY.maxW == 11 and DY2.maxW == 11, "relog: the new player object gets the load spine's carry bonus again")
B.Server.toggle(DY2, "spine")
check(DY2.maxW == 8, "relog: switching the spine off afterwards returns to 8, not 5")
DY2.dead = true
fire("EveryOneMinute")
local DY3 = makePlayer("dee", {})
DY3.hours = 0.1
cur = DY3
fire("EveryOneMinute")
check(DY3.maxW == 8 and B.Server.record(DY3).slots.spine == nil, "a death in the first minutes: the next character starts with no implants and carry 8")

local LE = makePlayer("lee", {})
LE.hours = 0.2
cur = LE
local ler = B.Server.record(LE)
ler.slots.heart = { item = "RVFBody.SyntheticHeart", cond = 100, tier = "medical", power = 100 }
ler.started = true
fire("OnCharacterDeath", LE)
local LE2 = makePlayer("lee", {})
LE2.hours = 0
cur = LE2
local le2 = B.Server.record(LE2)
check(le2.slots.heart == nil and not le2.started, "the death event gives the next character a fresh record, however early the death")

local NPC = makePlayer("npc", {})
fire("OnPlayerGetDamage", NPC, "CARHITDAMAGE", 60)
check(ModData.get(B.key("npc")) == nil, "a player object from another mod that is not a real player gets no body record")
cur = makePlayer("rider", {})
fire("OnPlayerGetDamage", cur, "CARCRASHDAMAGE", 60)
check(ModData.get(B.key("rider")).concussion ~= nil, "a crash while riding concusses like being hit by a car")

local reload = plate("RVFBody.ElvenMail", 77)
B.setGrade(reload, "masterwork", "Ari")
local again = plate("RVFBody.ElvenMail", 77)
again.md = reload.md
check(B.applyGrade(again) and again.bite == reload.bite and again.clc == reload.clc, "an item loaded again (same id, script stats) gets its grade back")

local function zombie(outfit)
    local z = { outfit = outfit }
    function z:getOutfitName() return self.outfit end
    function z:hasModData() return self.md ~= nil end
    function z:getModData() self.md = self.md or {}; return self.md end
    return z
end
local function corpseOf(z, x)
    local c = { x = x or 11.5, y = 10.5, sent = 0, outfit = z.outfit }
    function c:getOutfitName() return self.outfit end
    if z.md then c.md = {}; for k, v in pairs(z.md) do c.md[k] = v end end
    function c:hasModData() return self.md ~= nil end
    function c:getModData() self.md = self.md or {}; return self.md end
    function c:getStaticMovingObjectIndex() return 0 end
    function c:isAnimal() return false end
    function c:getZ() return 0 end
    function c:DistTo(o) return math.sqrt((self.x - o.x) ^ 2 + (self.y - o.y) ^ 2) end
    function c:transmitModData() self.sent = self.sent + 1 end
    return c
end
do
local ZD = makePlayer("zed", {})
ZD.doctor = 2
cur = ZD
local patientZ = zombie("HospitalPatient")
rolls = { 39, 0, 80, 40, 99 }
fire("OnZombieDead", patientZ)
local found = patientZ.md and patientZ.md[B.CORPSE_IMPLANT_KEY]
check(found and found.item == "RVFBody.SyntheticHeart" and found.tier == "medical" and found.cond == 70 and found.fault == nil,
    "a hospital patient zombie can carry a machine implant (4 in 100)")
local missZ = zombie("HospitalPatient")
rolls = { 40 }
fire("OnZombieDead", missZ)
check(missZ.md[B.CORPSE_IMPLANT_KEY] == nil and missZ.md[B.CORPSE_ROLLED_KEY], "a patient zombie that rolls no implant is marked as rolled")
rolls = { 0, 0, 50, 40, 99 }
check(not B.Server.searchCorpse(ZD, corpseOf(missZ)) and #rolls == 5, "searching its body gives no second chance")
local placed = corpseOf(zombie("HospitalPatient"))
check(B.Server.searchCorpse(ZD, placed) and placed.md[B.CORPSE_IMPLANT_KEY].item == "RVFBody.SyntheticHeart",
    "a body the game placed itself, with no death to roll at, rolls when it is searched")
local officeZ = zombie("OfficeWorker")
rolls = { 0 }
fire("OnZombieDead", officeZ)
check(officeZ.md == nil and #rolls == 1, "an office worker zombie never carries one")
local lateZ = zombie("Survivalist03_Late")
rolls = { 0, 0, 10, 0, 0, 1 }
fire("OnZombieDead", lateZ)
local lateFound = lateZ.md and lateZ.md[B.CORPSE_IMPLANT_KEY] or {}
check(lateFound.item == "RVFBody.KineticCore" and lateFound.tier == "crude" and lateFound.cond == 30 and lateFound.fault == "twitch",
    "a late survivalist can carry a crude power implant, sometimes faulty")
SandboxVars.RVFBody.ZombieImplants = 0
local offZ = zombie("Agent")
rolls = { 0 }
fire("OnZombieDead", offZ)
check(offZ.md[B.CORPSE_IMPLANT_KEY] == nil, "sandbox 0 turns implants in zombies off")
SandboxVars.RVFBody.ZombieImplants = nil
local risen = zombie("Agent")
risen.md = { [B.CORPSE_IMPLANT_KEY] = found }
rolls = { 0, 3 }
fire("OnZombieDead", risen)
check(risen.md[B.CORPSE_IMPLANT_KEY] == found and #rolls == 2, "a zombie that rose again keeps what it carried")
local notMachine
for _, def in pairs(B.ZOMBIE_POOLS) do
    for _, t in ipairs(def.items) do
        if not (B.implants[t] and B.implants[t].kind == "cyber") then notMachine = t end
    end
end
check(notMachine == nil, "zombies carry only machine implants" .. (notMachine and (", not " .. notMachine) or ""))

local body = corpseOf(patientZ)
check(not B.Server.dissect(ZD, body), "a body nobody has searched can't be cut")
check(B.Server.searchCorpse(ZD, body) and body.md[B.CORPSE_SEARCHED_KEY] and said[#said] == "+UI_rvfbody_scar_heart",
    "searching the body finds a scar down the breastbone")
check(not B.Server.dissect(ZD, body) and body.md[B.CORPSE_IMPLANT_KEY], "cutting needs a scalpel or a surgical kit")
table.insert(ZD.inv, item("Base.Scalpel"))
check(B.dissectChance(ZD, B.findTools(ZD)) == 56, "cut chance: 40 + 6 per Doctor level + 2 per Electrical level")
rolls = { 55 }
check(B.Server.dissect(ZD, body) and body.md[B.CORPSE_IMPLANT_KEY] == nil, "a clean cut takes the implant out")
local cutOut = ZD.inv[#ZD.inv]
check(cutOut.ft == "RVFBody.SyntheticHeart" and cutOut.cond == 70 and cutOut.md[B.TIER_ITEM_KEY] == "medical",
    "the part keeps the condition and grade it had in the body")
check(not B.Server.dissect(ZD, body), "a body gives up its implant only once")
local wornOut = zombie("Agent")
wornOut.md = { [B.CORPSE_IMPLANT_KEY] = { item = "RVFBody.ThreatLens", tier = "military", cond = 30 } }
local wornBody = corpseOf(wornOut)
B.Server.searchCorpse(ZD, wornBody)
local before = #ZD.inv
rolls = { 99 }
check(not B.Server.dissect(ZD, wornBody) and #ZD.inv == before and said[#said] == "-UI_rvfbody_cutRuined(RVFBody.ThreatLens)",
    "a bad cut ruins a worn part")
local faulty = zombie("Agent")
faulty.md = { [B.CORPSE_IMPLANT_KEY] = { item = "RVFBody.ThreatLens", tier = "prototype", cond = 80, fault = "static" } }
local faultyBody = corpseOf(faulty)
B.Server.searchCorpse(ZD, faultyBody)
rolls = { 99 }
B.Server.dissect(ZD, faultyBody)
cutOut = ZD.inv[#ZD.inv]
check(cutOut.ft == "RVFBody.ThreatLens" and cutOut.cond == 40 and cutOut.md[B.FAULT_ITEM_KEY] == "static",
    "a bad cut damages the part, and its fault comes out with it")
local farBody = corpseOf(zombie("Agent"), 20)
check(not B.Server.searchCorpse(ZD, farBody) and farBody.md == nil, "a body across the room can't be searched")
check(not B.Server.searchCorpse(ZD, corpseOf(zombie("OfficeWorker"))) and said[#said] == "-UI_rvfbody_noScar", "an empty body shows no scars")
cur = P
end

local SV = makePlayer("sv", {})
cur = SV
local svr = B.Server.record(SV)
svr.slots.skin = { item = "RVFBody.SubdermalArmour", cond = 100, tier = "medical", power = 100 }
local clothingSent, synced = {}, {}
function isServer() return true end
function getOnlinePlayers() return { size = function() return 1 end, get = function() return SV end } end
ModData.transmit = function() end
function sendClothing(p, loc, it) table.insert(clothingSent, it == nil and "none" or it.ft) end
function syncItemFields(p, it) table.insert(synced, it.ft) end
function syncPlayerStats() end
function sendSyncPlayerFields() end
sent = {}
fire("EveryOneMinute")
local plating = B.Server.wornImplantItem(SV, "RVFBody.SubdermalPlating")
plating.cond = 3
fire("EveryOneMinute")
check(plating.cond == 100 and synced[1] == "RVFBody.SubdermalPlating", "server: worn plating is mended every minute and sent, so it never wears through")
svr.slots.skin = nil
fire("EveryOneMinute")
check(#SV.worn == 0 and clothingSent[#clothingSent] == "none" and sent[#sent] == "-RVFBody.SubdermalPlating",
    "server: plating comes off its many-item slot (removeWornItem does nothing there) and the change is sent")

loaded["TimedActions/ISBaseTimedAction"] = true
ISBaseTimedAction = { derive = function(self, name) return setmetatable({ Type = name }, { __index = self }) end,
    new = function(cls, character) return setmetatable({ character = character }, { __index = cls }) end }
require "TimedActions/RVFBodySurgery"
require "TimedActions/RVFBodyDissect"
do
    local cutter = { character = SV, corpse = corpseOf(zombie("Agent")), mode = "cut" }
    local isValid = RVFBodyDissect.isValid
    table.insert(SV.inv, item("Base.Scalpel"))
    check(not isValid(cutter), "cutting a body with no implant in it can't start")
    cutter.corpse:getModData()[B.CORPSE_IMPLANT_KEY] = { item = "RVFBody.ThreatLens" }
    check(isValid(cutter), "cutting runs while the implant is there")
    cutter.corpse:getModData()[B.CORPSE_IMPLANT_KEY] = nil
    check(not isValid(cutter), "and stops when another player has taken it")
    table.remove(SV.inv)
end
local now, online, toClient = 0, {}, {}
function getTimestampMs() return now end
function getPlayerByOnlineID(id) return online[id] end
function sendServerCommand(p, module, command, args) table.insert(toClient, { to = p, command = command, args = args }) end
function syncBodyPart() end
local function onlinePlayer(name, id, x)
    local q = makePlayer(name, {})
    q.x = x
    function q:getOnlineID() return id end
    function q:getDisplayName() return name end
    function q:DistTo(o) return math.sqrt((self.x - o.x) ^ 2 + (self.y - o.y) ^ 2) end
    function q:isTimedActionInstant() return false end
    online[id] = q
    return q
end
local DOC, PAT, BY = onlinePlayer("doc", 1, 10.5), onlinePlayer("pat", 2, 12.5), onlinePlayer("by", 3, 11.5)
local function lastTo(p) for i = #toClient, 1, -1 do if toClient[i].to == p then return toClient[i] end end end
local function operate(mode, slotId, it) RVFBodySurgery:new(DOC, PAT, it, slotId, mode):complete() end
do
require "TimedActions/RVFBodyDissect"
local docBody = corpseOf(zombie("Doctor"))
docBody.md = { [B.CORPSE_IMPLANT_KEY] = { item = "RVFBody.MemoryChip", tier = "medical", cond = 90 } }
table.insert(DOC.inv, item("Base.Scalpel"))
RVFBodyDissect:new(DOC, docBody, "search"):complete()
check(docBody.sent == 1 and lastTo(DOC).command == "msg" and lastTo(DOC).args.key == "UI_rvfbody_scar_brain",
    "server: a search sends the body's data to nearby players and tells the searcher")
rolls = { 0 }
RVFBodyDissect:new(DOC, docBody, "cut"):complete()
check(docBody.sent == 2 and docBody.md[B.CORPSE_IMPLANT_KEY] == nil and sent[#sent] == "+RVFBody.MemoryChip",
    "server: the cut part is sent to the surgeon's inventory and the emptied body to nearby players")
check(RVFBodyDissect:new(DOC, docBody, "cut"):getDuration() == 610 and RVFBodyDissect:new(DOC, docBody, "search"):getDuration() == 150,
    "cutting takes 700 ticks less 30 per Doctor level, a search 150")
end
local function drawFromPat()
    local bag = item("Base.BloodBagEmpty"); table.insert(DOC.inv, bag)
    operate("draw", "blood", bag)
    return B.Server.record(PAT).blood.ml
end
local function agree(mode, slotId, yes)
    B.Server.ask(DOC, { patient = 2, mode = mode, slot = slotId })
    return B.Server.answer(PAT, { from = 1, yes = yes })
end
local fullBlood = B.Server.record(PAT).blood.ml
check(drawFromPat() == fullBlood and lastTo(DOC).args.key == "UI_rvfbody_noConsent", "server: no blood is taken from another player who was not asked")
B.Server.ask(DOC, { patient = 2, mode = "draw", slot = "blood" })
check(lastTo(PAT).command == "ask" and lastTo(PAT).args.from == 1 and lastTo(PAT).args.mode == "draw", "server: the patient is asked first")
check(not B.Server.answer(BY, { from = 1, yes = true }), "server: only the patient can say yes")
B.Server.answer(PAT, { from = 1, yes = true })
check(lastTo(DOC).command == "answer" and lastTo(DOC).args.yes == true, "server: the surgeon hears the yes")
check(drawFromPat() == fullBlood - B.BLOOD_BAG_ML, "server: after the patient's yes the blood is drawn")
check(drawFromPat() == fullBlood - B.BLOOD_BAG_ML, "server: one yes covers one operation")
local pr = B.Server.record(PAT)
pr.slots.heart = { item = "RVFBody.SyntheticHeart", cond = 100, tier = "medical", power = 100 }
pr.slots.eyes = { item = "RVFBody.ZoomOptic", cond = 100, tier = "medical", power = 100 }
table.insert(DOC.inv, item("Base.Scalpel")); table.insert(DOC.inv, item("Base.SutureNeedle"))
agree("remove", "eyes", true)
check(lastTo(PAT).command == "ask" and lastTo(PAT).args.item == "RVFBody.ZoomOptic", "server: the patient is told which implant comes out")
rolls = { 0 }
operate("remove", "heart")
check(pr.slots.heart ~= nil, "server: a yes to removing the eyes does not let the heart come out")
rolls = { 0 }
operate("remove", "eyes")
check(pr.slots.eyes == nil, "server: the eyes come out as agreed")
agree("remove", "heart", false)
check(lastTo(DOC).args.yes == false, "server: the surgeon hears the no")
operate("remove", "heart")
check(pr.slots.heart ~= nil, "server: after a no nothing is removed")
agree("remove", "heart", true)
PAT.x = 30
operate("remove", "heart")
check(pr.slots.heart ~= nil, "server: a patient who walked away is not operated on")
check(not B.Server.ask(DOC, { patient = 2, mode = "draw", slot = "blood" }), "server: no asking from across the map")
PAT.x = 12.5
B.Server.ask(DOC, { patient = 2, mode = "draw", slot = "blood" })
now = now + B.CONSENT_MS + 1
check(not B.Server.answer(PAT, { from = 1, yes = true }), "server: a yes given more than two minutes later is too late")
function isServer() return false end
ModData.transmit = function() error("transmit in SP") end

local floorBag = {}
local square = { transmitRemoveItemFromSquare = function(_, wi) wi.item.gone = true end,
    AddWorldInventoryItem = function(_, it) table.insert(floorBag, it); return it end }
local dropped = weapon("RVFBody.ElvenDagger", 51)
function dropped:getWorldItem() return { getSquare = function() return square end, item = self } end
local fdata = { getRecipe = function() return { getName = function() return "RVF_ForgeElvenDagger" end } end,
    getAllKeepInputItems = function() return list({ hammer }) end, getAllCreatedItems = function() return list({ dropped }) end, getCharacter = function() return WS end }
rolls = { 30 }
B.onElvenForge(fdata, WS)
check(dropped.gone and #floorBag == 1 and floorBag[1].ft == "RVFBody.ElvenDaggerWood" and floorBag[1].md.rvfGrade ~= nil,
    "forged with no room: the piece on the floor is swapped for the smith's look and graded")

local heirloomInputs = io.open(ROOT .. "/media/scripts/rvfbody_elven_arms.txt"):read("*a"):match("craftRecipe RVF_TemperHeirloom.-item 1 %[([^%]]+)%]")
local gradable, missing = 0, nil
for _, f in ipairs({ "rvfbody_elven_arms.txt", "rvfbody_elven_armour.txt", "rvfbody_elven_lineages.txt", "rvfbody_elven_plate.txt" }) do
    for name in io.open(ROOT .. "/media/scripts/" .. f):read("*a"):gmatch("\n    item (Elven%w+)\n") do
        if B.isGradable(item("RVFBody." .. name)) then
            gradable = gradable + 1
            if not heirloomInputs:find("RVFBody." .. name .. ";", 1, true) and not heirloomInputs:find("RVFBody." .. name .. "$") then missing = missing or name end
        end
    end
end
check(gradable == 54 and missing == nil, "every graded piece can be tempered into an heirloom (" .. gradable .. " pieces" .. (missing and (", missing " .. missing) or "") .. ")")

local at, n = {}, 0
for id in io.open("installer/playset-mods.txt"):read("*a"):gmatch("[^;%s]+") do
    n = n + 1
    at[id] = n
end
for _, id in ipairs({ "TheOnlyCurePlus", "FieldMedicine" }) do
    check(at[id] and at.RVFBody and at[id] < at.RVFBody, id .. " is above RVFBody on the setup's mod list")
end
print(failed == 0 and "all passed" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
