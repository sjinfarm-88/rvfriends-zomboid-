local F = {}
local BASE = "mods/Body/RVFBody/42/media/lua/"
F.mode = "server"
if not table.isempty then function table.isempty(t) for _ in pairs(t) do return false end return true end end
local loaded = {}
function require(name)
    if name:find("^ISUI") or name == "TimedActions/ISBaseTimedAction" or name == "Items/ProceduralDistributions" or name == "NPCs/BodyLocations" then return true end
    if loaded[name] then return true end
    for _, d in ipairs({ "shared/", "server/", "client/" }) do
        local f = io.open(BASE .. d .. name .. ".lua")
        if f then f:close() loaded[name] = true return dofile(BASE .. d .. name .. ".lua") or true end
    end
    error("module '" .. name .. "' not found")
end
F.handlers = {}
Events = setmetatable({}, { __index = function(t, k) local e = { Add = function(f) F.handlers[k] = F.handlers[k] or {} table.insert(F.handlers[k], f) end } rawset(t, k, e) return e end })
F.errors = {}
function F.fire(name, ...)
    local a = { ... }
    for _, f in ipairs(F.handlers[name] or {}) do
        local ok, err = pcall(f, a[1], a[2], a[3], a[4], a[5])
        if not ok then table.insert(F.errors, name .. ": " .. tostring(err)) end
    end
end
function getModInfoByID() return nil end
function isClient() return false end
function isServer() return F.mode == "server" end
SandboxVars = { RVFBody = {} }
ResourceLocation = { of = function(id) return id end }
local traits = {}
CharacterTrait = { get = function(id) traits[id] = traits[id] or { id = id } return traits[id] end }
CharacterTraitDefinition = { getCharacterTraitDefinition = function() return nil end }
CharacterStat = {}
local MAX = { WETNESS = 100, UNHAPPINESS = 100, PANIC = 100, FOOD_SICKNESS = 100, POISON = 100, INTOXICATION = 100, PAIN = 100 }
for _, n in ipairs({ "HUNGER", "THIRST", "PANIC", "ENDURANCE", "STRESS", "FOOD_SICKNESS", "POISON", "INTOXICATION", "PAIN", "FATIGUE", "UNHAPPINESS", "WETNESS" }) do
    CharacterStat[n] = { name = n, getMinimumValue = function() return 0 end, getMaximumValue = function() return MAX[n] or 1 end }
end
BodyPartType = { Head = "Head", Torso_Upper = "Torso_Upper", Torso_Lower = "Torso_Lower", UpperArm_L = "UpperArm_L" }
Perks = setmetatable({}, { __index = function(_, k) return k end })
ItemTag, ItemBodyLocation = { HAS_METAL = "m" }, { EYES = "Eyes" }
F.hour = 100
function getGameTime() return { getWorldAgeHours = function() return F.hour end, getMinutesPerDay = function() return 90 end } end
F.ms = 1000000
function getTimestampMs() return F.ms end
function getClimateManager() return { getDayLightStrength = function() return 0 end } end
function getCell() return { getGridSquare = function() return nil end } end
function instanceof(o, cls) return type(o) == "table" and o.cls == cls end
F.store, F.transmits = {}, 0
ModData = { get = function(k) return F.store[k] end, add = function(k, v) F.store[k] = v end, transmit = function() F.transmits = F.transmits + 1 end }
F.rand = nil
function ZombRand(a, b) if F.rand then return F.rand(a, b) end if b then return a + math.random(b - a) - 1 end return math.random(math.floor(a)) - 1 end
function ZombRandFloat(a, b) return a + math.random() * (b - a) end
function getText(k) return k end
function getItemNameFromFullType(t) return t end
F.msgs = {}
function sendServerCommand(p, mod, cmd, args) if type(p) == "string" then p, mod, cmd, args = nil, p, mod, cmd end
    table.insert(F.msgs, { to = p and p.name, cmd = cmd, args = args }) end
HaloTextHelper = { addGoodText = function(p, t) table.insert(F.msgs, { to = p.name, cmd = "msg", args = { key = t, good = true } }) end, addBadText = function(p, t) table.insert(F.msgs, { to = p.name, cmd = "msg", args = { key = t } }) end }
F.xp = {}
function addXp(p, perk, n) F.xp[perk] = (F.xp[perk] or 0) + n end
function addXpMultiplier(p, perk, mul) p.multipliers[perk] = mul end
for _, n in ipairs({ "syncPlayerStats", "syncBodyPart", "sendSyncPlayerFields", "syncItemFields", "syncItemModData", "sendAddItemToContainer", "sendRemoveItemFromContainer", "sendClothing", "addSound", "sendHumanVisual" }) do _G[n] = function() end end

local function part(name)
    local p = { pain = 0, health = 100, frac = 0, bleed = 0, lvl = 0 }
    return setmetatable(p, { __index = { getHealth = function(s) return s.health end, getFractureTime = function(s) return s.frac end, setFractureTime = function(s, v) s.frac = v end,
        getBleedingTime = function(s) return s.bleed end, setBleedingTime = function(s, v) s.bleed = v end, setBleeding = function() end, AddHealth = function(s, v) s.health = s.health + v end,
        bleeding = function(s) return s.bleed > 0 end, bandaged = function() return false end, isDeepWounded = function(s) return s.deep == true end, bitten = function() return false end,
        scratched = function() return false end, isCut = function(s) return s.cut == true end, getAdditionalPain = function(s) return s.pain end, setAdditionalPain = function(s, v) s.pain = v end,
        setCut = function(s, v) s.cut = v end, generateDeepWound = function(s) s.deep = true end, setInfectedWound = function(s, v) s.inf = v end,
        getWoundInfectionLevel = function(s) return s.lvl end, setWoundInfectionLevel = function(s, v) s.lvl = v end } })
end
local USES = { ImplantRepairKit = 4, SutureNeedle = 10, AlcoholWipes = 4, Battery = 10, Halothane = 4 }
local nextId = 0
function F.item(ft, cond)
    nextId = nextId + 1
    local it = { ft = ft, cond = cond or 100, id = nextId, md = {}, name = ft, cls = "InventoryItem", idx = 0, usesLeft = USES[ft:match("%.(.+)$")] or 1 }
    function it:getFullType() return self.ft end
    function it:getType() return (self.ft:gsub("^.-%.", "")) end
    function it:getModData() return self.md end
    function it:getCondition() return self.cond end
    function it:getConditionMax() return 100 end
    function it:setCondition(c) assert(c == math.floor(c), "condition must be whole") self.cond = math.max(0, math.min(100, c)) end
    function it:setName(n) self.name = n end
    function it:setCustomName() end
    function it:getID() return self.id end
    function it:getContainer() return self.box end
    function it:getCurrentUses() return self.usesLeft end
    function it:getCurrentUsesFloat() return self.usesLeft / (USES[self:getType()] or 1) end
    function it:UseAndSync() self.usesLeft = self.usesLeft - 1 if self.usesLeft <= 0 and self.box then self.box:Remove(self) end end
    function it:getWorldStaticModelsByIndex()
        local def = RVFBody.implants[self.ft]
        return def and def.kind == "cyber" and { size = function() return 6 end } or nil
    end
    function it:getModelIndex() return self.idx end
    function it:setModelIndex(i) self.idx = i end
    function it:getBodyLocation() return "ZedDmg" end
    function it:hasTag() return false end
    function it:getModule() return self.ft:match("^(.-)%.") end
    return it
end
function F.box()
    local b = { items = {} }
    function b:AddItem(x)
        if type(x) == "string" then if x:find("^Gone%.") then return nil end x = F.item(x) end
        x.box = self table.insert(self.items, x) return x
    end
    function b:Remove(x) for i, y in ipairs(self.items) do if y == x then table.remove(self.items, i) x.box = nil return end end end
    function b:getFirstTypeRecurse(t) for _, y in ipairs(self.items) do if y:getType() == t then return y end end end
    function b:getAllEvalRecurse(wanted)
        local found = {}
        for _, y in ipairs(self.items) do if wanted(y) then found[#found + 1] = y end end
        return { size = function() return #found end, get = function(_, i) return found[i + 1] end }
    end
    function b:containsRecursive(x) for _, y in ipairs(self.items) do if y == x then return true end end return false end
    function b:getItemWithIDRecursiv(id) for _, y in ipairs(self.items) do if y.id == id then return y end end end
    function b:count(ft) local n = 0 for _, y in ipairs(self.items) do if y.ft == ft then n = n + 1 end end return n end
    return b
end
F.online = {}
function F.player(name, o)
    o = o or {}
    local p = { name = name, cls = "IsoPlayer", id = #F.online + 1, inv = F.box(), perks = o.perks or {}, x = o.x or 10.5, y = o.y or 10.5, hours = o.hours or 10, traits = {}, base = 8, worn = {},
        stats = { HUNGER = 0.2, THIRST = 0.2, ENDURANCE = 0.8 }, parts = { Head = part(), Torso_Upper = part(), Torso_Lower = part(), UpperArm_L = part() }, overall = 100, multipliers = {} }
    for _, t in ipairs(o.traits or {}) do p.traits[CharacterTrait.get(t)] = true end
    function p:getXp() return { getMultiplier = function(_, perk) return p.multipliers[perk] or 0 end } end
    function p:getUsername() return self.name end
    function p:getDisplayName() return self.name end
    function p:getOnlineID() return self.id end
    function p:isDead() return self.dead == true end
    function p:getHoursSurvived() return self.hours end
    function p:getInventory() return self.inv end
    function p:getPerkLevel(k) return self.perks[k] or o.level or 5 end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:DistTo(q) return math.sqrt((self.x - q.x) ^ 2 + (self.y - q.y) ^ 2) end
    function p:hasTrait(t) return self.traits[t] == true end
    function p:getCharacterTraits() return { add = function(_, t) p.traits[t] = true end, remove = function(_, t) p.traits[t] = nil end } end
    function p:getStats() return { get = function(_, k) return p.stats[k.name] or 0 end, set = function(_, k, v) p.stats[k.name] = v end } end
    function p:getBodyDamage() return { getBodyPart = function(_, k) return p.parts[k] end, getOverallBodyHealth = function() return p.overall end, AddGeneralHealth = function(_, v) p.overall = p.overall + v end,
        getBodyParts = function() local l = {} for _, k in ipairs({ "Head", "Torso_Upper", "Torso_Lower" }) do l[#l + 1] = p.parts[k] end return { size = function() return #l end, get = function(_, i) return l[i + 1] end } end } end
    function p:getMaxWeightBase() return self.base end
    function p:setMaxWeightBase(v) self.base = v end
    function p:getWornItems() return { size = function() return #p.worn end, get = function(_, i) return { getItem = function() return p.worn[i + 1] end } end, getItem = function() end,
        remove = function(_, it) for i, x in ipairs(p.worn) do if x == it then table.remove(p.worn, i) return end end end } end
    function p:setWornItem(_, it) table.insert(self.worn, it) end
    function p:onWornItemsChanged() end
    function p:resetModelNextFrame() end
    function p:isOutside() return o.outside == true end
    function p:getVehicle() return nil end
    function p:isRunning() return false end
    function p:isSprinting() return false end
    function p:getKnownRecipes() return { contains = function() return true end } end
    function p:learnRecipe() end
    function p:getCell() return { getAnimals = function() return { size = function() return 0 end } end } end
    function p:isTimedActionInstant() return false end
    if not o.offline then table.insert(F.online, p) end
    return p
end
function getOnlinePlayers() return { size = function() return #F.online end, get = function(_, i) return F.online[i + 1] end } end
function getNumActivePlayers() return #F.online end
function getSpecificPlayer(i) return F.online[i + 1] end
function getPlayerByOnlineID(id) if type(id) ~= "number" then error("bad argument") end for _, p in ipairs(F.online) do if p.id == id then return p end end end
function F.cmd(p, command, args) F.fire("OnClientCommand", "RVFBody", command, p, args) end
ISBaseTimedAction = { new = function(cls, c) local o = setmetatable({}, { __index = cls }) o.character = c return o end, stop = function() end, perform = function() end,
    derive = function(self, n) local c = setmetatable({}, { __index = self }) c.Type = n return c end }
function F.rec(p) return F.store["RVFBody_" .. p.name] end
function F.last() local m = F.msgs[#F.msgs] return m and (m.to .. " " .. m.cmd .. " " .. tostring(m.args.key)) end
function F.load()
    local say = print
    print = function() end
    require("RVFBody/Content")
    require("RVFBody/Zombies")
    require("RVFBody/Workshop")
    require("TimedActions/RVFBodySurgery")
    require("RVFBody_Server")
    print = say
    return RVFBody, RVFBody.Server
end
function F.tools(p)
    for _, name in ipairs({ "Scalpel", "SutureNeedle", "Disinfectant" }) do p.inv:AddItem("Base." .. name) end
end
return F
