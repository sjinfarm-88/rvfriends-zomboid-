local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Careers/RVFHandheld/42/media/lua/"

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    for _, side in ipairs({ "shared/", "server/" }) do
        local file = io.open(MOD .. side .. name .. ".lua")
        if file then
            file:close()
            dofile(MOD .. side .. name .. ".lua")
        end
    end
end

local hours, now = 9, 0
function getGameTime() return { getWorldAgeHours = function() return hours end } end
function getTimestampMs() return now end
function isMultiplayer() return G.client or G.server end
local activeMods = { RVFCarry = true }
local carrySources, carryRefreshed = {}, 0
RVFCarry = { addSource = function(id, source) carrySources[id] = source end, refresh = function() carryRefreshed = carryRefreshed + 1 end }
function getActivatedMods() return { contains = function(_, id) return activeMods[id] == true end } end
function instanceof(thing, class) return type(thing) == "table" and thing.classes ~= nil and thing.classes[class] == true end
local told = {}
function triggerEvent(name, module, command, args) told[#told + 1] = { name = name, module = module, command = command, args = args } end
function syncPlayerStats(_, mask) G.syncedMask = mask end
function syncBodyPart() G.count("syncBodyPart") end
SandboxVars = {}

CharacterStat = setmetatable({}, { __index = function(_, name) return name end })
Perks = { None = "None", getMaxIndex = function() return 6 end, fromIndex = function(i) return i end }
local SKILLS = { [0] = "None", "Strength", "Cooking", "Woodwork", "Aiming", "Doctor" }
PerkFactory = { getPerk = function(index)
    local id = type(index) == "number" and SKILLS[index] or index
    return { getId = function() return id end, getName = function() return id end, getType = function() return id end,
        getParent = function() return id == "None" and "None" or "Survival" end, getTotalXpForLevel = function(_, level) return level * 100 end }
end }

local function action(name) _G[name] = { Type = name } end
for _, name in ipairs({ "ISBaseTimedAction", "ISReloadWeaponAction", "ISLoadBulletsInMagazine", "ISEatFoodAction", "ISApplyBandage", "ISReadABook",
    "ISChopTreeAction", "ISMoveableSpriteProps" }) do action(name) end
function ISBaseTimedAction:adjustMaxTime(time) return time end
function ISReloadWeaponAction.setReloadSpeed(player) player.variables.ReloadSpeed = 1 end
function ISLoadBulletsInMagazine:initVars() ISReloadWeaponAction.setReloadSpeed(self.character, false) end
function ISLoadBulletsInMagazine:create() G.count("magazine create") end
function ISEatFoodAction:complete() self.character:Eat(self.item) return true end
function ISEatFoodAction:eat() self.character:Eat(self.item) end
function ISApplyBandage:complete() return true end
function ISReadABook.checkMultiplier(self) G.multiplier = self.maxMultiplier end
function ISReadABook:complete() G.multiplier = self.maxMultiplier return true end
function ISChopTreeAction:animEvent() G.count("chop") end
function ISMoveableSpriteProps:getScrapItemsList() return { usable = { "Base.Plank", "Base.Plank" }, unusable = {} } end
Vehicles = { Update = { GasTank = function(_, part) part.amount = part.amount - 1 end } }
forageSystem = { addOrDropItems = function(_, _, items) return items end }
local radio = { checkPlayer = function(player) G.fire("AddXP", player, "Cooking", 10) end }
ISRadioInteractions = { getInstance = function() return radio end }

for _, file in ipairs({ "shared/RVFHandheld/Actions", "server/RVFHandheld/Carry", "server/RVFHandheld/Experience", "server/RVFHandheld/Needs",
    "server/RVFHandheld/Rewards", "shared/RVFHandheld/Freight" }) do require(file:gsub("^%w+/", "")) end
local H = RVFHandheld
local Tree, Server = H.Tree, H.Server

local function newPart()
    local part = {}
    for _, wound in ipairs({ "ScratchTime", "CutTime", "DeepWoundTime", "BurnTime", "BiteTime", "FractureTime" }) do
        part[wound] = 0
        part["get" .. wound] = function(self) return self[wound] end
        part["set" .. wound] = function(self, value) self[wound] = value end
    end
    return part
end

local function newPlayer(name, profession)
    local p = G.player({ username = name, profession = profession })
    p.classes, p.variables, p.modData, p.xpGiven = { IsoPlayer = true }, {}, {}, {}
    p.z, p.hoursLived, p.health, p.weight = 0, 1, 100, 0
    p.values = { ENDURANCE = 0.5, FATIGUE = 0.5, PANIC = 50, HUNGER = 0.5, UNHAPPINESS = 50, BOREDOM = 50, FOOD_SICKNESS = 0, POISON = 0 }
    p.levels = { Strength = 5, Cooking = 1, Woodwork = 4, Aiming = 2, Doctor = 0 }
    function p:getStats()
        return { get = function(_, stat) return p.values[stat] end, set = function(_, stat, value) p.values[stat] = value end }
    end
    p.part = newPart()
    local body = { getOverallBodyHealth = function() return p.health end, getBodyParts = function() return G.list({ p.part }) end,
        setPainReduction = function(_, value) p.painReduction = value end }
    function p:getBodyDamage() return body end
    function p:getHoursSurvived() return self.hoursLived end
    function p:getModData() return self.modData end
    function p:getDisplayName() return name end
    function p:getFullName() return name .. " Smith" end
    function p:isDead() return self.dead == true end
    function p:isNpc() return false end
    function p:isAsleep() return self.asleep == true end
    function p:getVehicle() return self.vehicle end
    function p:getPerkLevel(id) return self.levels[id] end
    function p:getXp() return { getXP = function(_, id) return p.levels[id] * 100 + 5 end } end
    function p:DistTo(other) return math.abs(self.x - other.x) + math.abs(self.y - other.y) end
    function p:setVariable(key, value) self.variables[key] = value end
    function p:getVariableFloat(key, default) return self.variables[key] or default end
    function p:getCurrentSquare() return nil end
    function p:getPrimaryHandItem() return self.weapon end
    function p:Eat(food)
        self.values.HUNGER = self.values.HUNGER - food.hunger
        self.values.UNHAPPINESS = self.values.UNHAPPINESS - food.mood
        self.values.POISON = self.values.POISON + (food.poison or 0)
    end
    local inventory = p.inventory
    function inventory:containsTypeRecurse(fullType) return (" " .. self:types() .. " "):find(" " .. fullType .. " ", 1, true) ~= nil end
    return p
end
function addXpNoMultiplier(player, skill, amount)
    player.xpGiven[skill] = (player.xpGiven[skill] or 0) + amount
    G.fire("AddXP", player, skill, amount)
end

local function near(got, want, what) G.check(math.abs(got - want) < 0.0001, what .. " (" .. tostring(got) .. ")") end

-- The rules of the tree
G.same(#H.PERKS, 180, "twelve roads of 14 perks and 12 junctions")
local ranks, perRoad, live = 0, {}, 0
local opensJobs = {}
for _, list in ipairs({ H.Freight.GOODS, H.Freight.WANTED, { H.Freight.TOW } }) do
    for _, entry in ipairs(list) do
        for _, id in ipairs(entry.perks or {}) do opensJobs[id] = true end
    end
end
for _, perk in ipairs(H.PERKS) do
    if perk.road then
        ranks = ranks + perk.max
        perRoad[perk.road] = (perRoad[perk.road] or 0) + perk.max
    end
    if perk.stage == 1 then
        live = live + 1
        G.check(H.BONUSES[perk.id] ~= nil or opensJobs[perk.id], perk.id .. " works now, so it has a bonus")
        for key, steps in pairs(H.BONUSES[perk.id] or {}) do G.check(#steps == perk.max or #steps == 1, perk.id .. " has a number for every rank: " .. key) end
    end
end
for id in pairs(H.BONUSES) do G.check(H.perkById[id] and H.perkById[id].stage == 1, id .. " has a bonus, so it can be bought") end
for road, count in pairs(perRoad) do G.same(count, H.ROAD_RANKS, "ranks on the road " .. road) end
G.same(live, 59, "perks that work in this version")

local texts = io.open(MOD .. "shared/Translate/EN/UI.json"):read("*a")
for id, bonus in pairs(H.BONUSES) do
    local text = texts:match('"UI_RVFHandheld_' .. id:gsub("-", "_") .. '_text": "([^"]*)"')
    G.check(text ~= nil, id .. " has a text")
    local shown = text and text:match("{(.-)}")
    if shown then
        local i = 0
        for step in shown:gmatch("[^|]+") do
            i = i + 1
            local number = step:match("^[%d.]+")
            local found = false
            for _, steps in pairs(bonus) do
                if number and steps[i] and (math.abs(steps[i] - tonumber(number)) < 0.001 or math.abs(steps[i] * 100 - tonumber(number)) < 0.001) then found = true end
            end
            G.check(found or not number, id .. " rank " .. i .. " gives the " .. step .. " its text says")
        end
    end
end

local perk = H.perkById
G.same(Tree.lock({}, perk["gun-a1"]), nil, "the first stops of every road are open")
G.same(Tree.lock({}, perk["deal-a0"]), "later", "a perk of a later stage can't be bought yet")
G.same(Tree.lock({}, perk["gun-c1"]), "miles", "a stop further on needs points on its road")
G.same(Tree.lock({ ["gun-a1"] = 3 }, perk["gun-a1"]), "full", "a full perk takes no more")
G.same(Tree.lock({ ["gun-a1"] = 3, ["gun-a0"] = 1 }, perk["j10"]), "junction", "a junction needs both roads")
G.same(Tree.lock({ ["gun-a1"] = 3, ["gun-a0"] = 2, ["melee-a0"] = 3, ["melee-a1"] = 2 }, perk["j10"]), nil, "and opens with five points on each")
G.same(Tree.lock({ ["home-a1"] = 3, ["home-a3"] = 3, ["prof-a0"] = 3, ["prof-a1"] = 3, ["prof-k0"] = 1, ["home-k0"] = 1 }, perk["prof-k1"]), "keystones",
    "a third keystone is refused")
local route = Tree.routeTo({}, perk["melee-c2"])
G.same(#route, 8, "the shortest route to a mile 7 perk costs 8 points")
G.check(Tree.isValid(Tree.buyAll({}, route, 8)), "and every step of it is allowed")
G.same(Tree.buyAll({}, route, 7), nil, "it is refused with one point too few")
G.same(Tree.buyAll({}, { "melee-c2" }, 50), nil, "a jump ahead is refused")
G.same(Tree.buyAll({}, { "gun-a1", "nothing" }, 50), nil, "a perk that doesn't exist is refused")
for _, one in ipairs(H.PERKS) do
    local steps = Tree.works(one) and Tree.routeTo({}, one)
    if Tree.works(one) then G.check(steps and Tree.isValid(Tree.buyAll({}, steps, #steps)), one.id .. " can be reached with today's perks") end
end

-- Levels
G.same(H.levelFor(0), 1, "a new survivor is level 1")
G.same(H.levelFor(149), 1, "149 XP is not enough")
G.same(H.levelFor(150), 2, "150 XP is level 2")
G.same((H.levelFor(105915)), 63, "105,915 XP is level 63")
G.same(H.pointsEarned(150, "rvf_nomad"), 2, "one of our careers opens with a point")
G.same(H.pointsEarned(150, "unemployed"), 1, "other jobs start without one")

-- The server side
local ann = newPlayer("Ann", "rvf_nomad")
G.players = { ann }
local function command(name, args, player) G.fire("OnClientCommand", H.MODULE, name, player or ann, args or {}) end
command("hello")
G.same(ann.inventory:types(), H.ITEM, "a new survivor gets the device")
command("hello")
G.same(ann.inventory:types(), H.ITEM, "only once")
G.same(told[#told].command, "state", "and hears its state")
command("buy", { ids = { "gun-a1", "gun-a1" } })
G.same(Tree.pointsSpent(Server.record(ann).ranks), 0, "two ranks for one point are refused")
command("buy", { ids = "gun-a1" })
command("buy", { ids = { "gun-a1" } })
G.check(carryRefreshed > 0, "RVF Carry is asked to add up again after a purchase")
G.same(Server.record(ann).ranks["gun-a1"], 1, "one rank for one point is not")
near(H.bonus(ann, "gun"), 0.06, "and it works at once")
command("undo")
G.same(Server.record(ann).ranks["gun-a1"], nil, "undo takes it back")
command("buy", { ids = { "gun-a1" } })
hours = hours + 2
command("undo")
G.same(Server.record(ann).ranks["gun-a1"], 1, "but not after an hour")
command("reset")
G.same(Tree.pointsSpent(Server.record(ann).ranks), 0, "everything can be taken back")
Server.record(ann).xp = 50000
command("buy", { ids = { "gun-a1" } })
command("reset")
G.same(Server.record(ann).ranks["gun-a1"], 1, "above level 20 only once a week")
hours = hours + 24 * 7
command("reset")
G.same(Server.record(ann).ranks["gun-a1"], nil, "a week later again")

local function zombie(health, walk)
    local z = { classes = { IsoZombie = true }, health = health, walk = walk or "slow1" }
    function z:getHealth() return self.health end
    function z:setHealth(value) self.health = value end
    function z:isDead() return self.health <= 0 end
    function z:isCrawling() return self.crawls == true end
    function z:getWalkType() return self.walk end
    function z:getAttackedBy() return self.killer end
    function z:isRemoteZombie() return self.remote == true end
    return z
end
local function xpOf(player) return Server.record(player).xp end
local function gainFrom(z)
    z.killer = ann
    local before = xpOf(ann)
    G.fire("OnZombieDead", z)
    return xpOf(ann) - before
end
near(gainFrom(zombie(0)), 16, "a walker gives 16 XP")
near(gainFrom(zombie(0, "sprint3")), 32, "a sprinter gives 32 XP")
near(gainFrom(zombie(0, "2")), 22, "a fast one 22 XP")
local forJobs
Server.jobKill = function(z) forJobs = z end
local cleared = zombie(0)
gainFrom(cleared)
G.same(forJobs, cleared, "a kill reaches the clearing jobs")
local burned = zombie(0)
gainFrom(burned)
near(gainFrom(burned), 0, "the same body counts once")
now = now + 5000
G.fire("OnTick")
G.same(told[#told].command, "xp", "gains are told together")
G.same(told[#told].args.gain, 102, "with their sum")

-- Skill XP
local function set(player, list)
    Server.record(player).ranks = list
    Server.shareRanks(player)
end
local function extra(player, skill, amount)
    player.xpGiven = {}
    G.fire("AddXP", player, skill, amount)
    return player.xpGiven[skill] or 0
end
set(ann, {})
near(extra(ann, "Cooking", 10), 0, "no perk, no extra XP")
set(ann, { ["prof-k1"] = 1 })
near(extra(ann, "Cooking", 10), 1.5, "Open Mind adds 15%")
near(extra(ann, "Strength", 10), 0, "but not to strength")
set(ann, { ["prof-b3"] = 1, ["prof-a0"] = 2 })
near(extra(ann, "Doctor", 10), 5.2, "Cross-Training lifts a weak skill, on top of the road's habit")
near(extra(ann, "Woodwork", 10), 0.2, "and leaves the best one")
set(ann, { ["prof-k0"] = 1 })
command("skills", { ids = { "Cooking", "Strength" } })
G.same(Server.record(ann).picks[1], nil, "a specialist can't pick strength")
command("skills", { ids = { "Cooking", "Doctor" } })
near(extra(ann, "Cooking", 10), 10, "a picked skill learns twice as fast")
near(extra(ann, "Woodwork", 10), -2, "the others 20% slower")
near(extra(ann, "Woodwork", 100), -5, "but never lose the level just gained")
set(ann, { ["prof-a3"] = 3 })
ann.xpGiven = {}
radio.checkPlayer(ann)
near(ann.xpGiven.Cooking, 5.2, "Radio Ear works for broadcasts")
near(extra(ann, "Cooking", 10), 0.2, "and only for them")
local before = xpOf(ann)
for _ = 1, 100 do G.fire("AddXP", ann, "Cooking", 40) end
G.check(xpOf(ann) - before <= 200, "practicing gives at most 200 XP a day")

local bob = newPlayer("Bob", "unemployed")
G.players = { ann, bob }
command("hello", nil, bob)
set(ann, { ["prof-a2"] = 2 })
near(extra(bob, "Cooking", 10), 2, "Good Teacher helps a person nearby")
bob.x = 100
near(extra(bob, "Cooking", 10), 0, "not one far away")
bob.x = 3
set(ann, { ["prof-c0"] = 1 })
command("lecture")
near(extra(bob, "Woodwork", 10), 5, "a lecture teaches the best skill")
hours = hours + 3
near(extra(bob, "Woodwork", 10), 0, "for two hours")

-- Damage: the hit itself is the game's, only the health it works on changes
local gun = { classes = { HandWeapon = true }, isRanged = function() return true end }
local bat = { classes = { HandWeapon = true }, isRanged = function() return false end }
local function hit(z, weapon, damage)
    G.fire("OnWeaponHitCharacter", ann, z, weapon, damage)
    z.health = z.health - damage
    G.fire("OnWeaponHitXp", ann, weapon, z, damage, 1)
    G.fire("OnTick")
    return z.health
end
set(ann, {})
near(hit(zombie(2), gun, 1), 1, "without perks a hit does its own damage")
set(ann, { ["gun-a1"] = 3 })
near(hit(zombie(2), gun, 1), 2 - 1.19, "Center Mass and the road's habit add 19%")
near(hit(zombie(2), bat, 1), 1, "not to a bat")
G.check(hit(zombie(1.15), gun, 1) <= 0, "and the hit that now is enough kills")
G.client = true
local remote = zombie(2)
remote.remote = true
near(hit(remote, gun, 1), 1, "a player's PC leaves zombies of other PCs alone")
near(hit(zombie(2), gun, 1), 2 - 1.19, "and handles its own")
G.client = false
set(ann, { ["melee-k0"] = 1 })
ann.health = 40
near(hit(zombie(2), bat, 1), 2 - 1.4, "a berserker below half health hits 40% harder")
ann.health = 100
near(hit(zombie(2), bat, 1), 1, "above it as always")
set(ann, { ["j10"] = 1 })
local clubbed = zombie(0)
clubbed.killer, ann.weapon = ann, bat
G.fire("OnZombieDead", clubbed)
near(hit(zombie(2), gun, 1), 0.75, "Close Quarters lifts the next shot")
near(hit(zombie(2), gun, 1), 1, "only that one")

-- Endurance
local function swing()
    ann.values.ENDURANCE = 0.5
    G.fire("OnWeaponHitCharacter", ann, zombie(5), bat, 1)
    ann.values.ENDURANCE = 0.4
    G.fire("OnWeaponHitXp", ann, bat, nil, 1, 1)
    G.fire("OnTick")
    return ann.values.ENDURANCE
end
set(ann, { ["melee-a1"] = 3 })
near(swing(), 0.43, "Second Wind gives 30% of a swing back")
set(ann, { ["scav-k0"] = 1 })
near(swing(), 0.385, "Pack Rat takes 15% more")
set(ann, {})
set(bob, { ["melee-a1"] = 2, ["melee-c2"] = 1 })
near(swing(), 0.42, "Shoulder to Shoulder shares the saving")
set(bob, {})

-- Timed actions
local function time(name, target)
    return ISBaseTimedAction.adjustMaxTime({ Type = name, character = ann, otherPlayer = target }, 100)
end
set(ann, { ["prof-a0"] = 3, ["medic-k0"] = 1 })
near(time("ISReadABook"), 100 / 1.6, "Speed Reader")
near(time("ISEatFoodAction"), 100, "eating takes as long as ever")
near(time("ISStitch", bob), 50, "Combat Medic treats others twice as fast")
near(time("ISStitch", ann), 125, "and is slower on itself")
near(ISBaseTimedAction.adjustMaxTime({ Type = "ISReadABook", character = ann }, -1), -1, "an action without a length stays that way")
set(ann, { ["gun-a0"] = 3, ["gun-c1"] = 1 })
ISReloadWeaponAction.setReloadSpeed(ann, false)
near(ann.variables.ReloadSpeed, 1.25, "Steady Hands")
local fill = setmetatable({ character = ann, stopOnRun = true }, { __index = ISLoadBulletsInMagazine })
fill:initVars()
fill:create()
near(ann.variables.ReloadSpeed, 1.65, "Walking Reload fills magazines faster")
G.same(fill.stopOnRun, false, "and running doesn't stop it")

-- Needs and wounds, minute by minute
local function minute(changes)
    G.fire("EveryOneMinute")
    for stat, value in pairs(changes) do ann.values[stat] = value end
    G.fire("EveryOneMinute")
end
set(ann, { ["ghost-a2"] = 3, ["medic-k1"] = 1 })
ann.values.PANIC, ann.values.FATIGUE = 50, 0.5
minute({ PANIC = 40, FATIGUE = 0.54 })
near(ann.values.PANIC, 35, "Cool Head lets panic fade 50% faster")
near(ann.values.FATIGUE, 0.53, "Wired tires 25% slower")
ann.part.CutTime = 20
G.fire("EveryOneMinute")
ann.part.CutTime = 18
G.fire("EveryOneMinute")
near(ann.part.CutTime, 18.3, "and heals 15% slower")
set(ann, { ["j1"] = 1 })
ann.vehicle = { isDriver = function() return false end }
ann.part.CutTime = 16
G.fire("EveryOneMinute")
near(ann.part.CutTime, 16 - 2.3 * 0.25, "the Rolling Clinic heals faster in a vehicle")
ann.vehicle = nil
local carried = carrySources.RVFHandheld
set(ann, { ["nomad-a2"] = 3 })
G.same(carried(ann), 3, "RVF Carry hears 3 from Pack Light")
set(ann, { ["nomad-a2"] = 3, ["scav-k0"] = 1 })
G.same(carried(ann), 7, "and 4 more from Pack Rat")
set(ann, {})
G.same(carried(ann), 0, "and nothing once the points are back")
H.modsOn.RVFCarry = false
G.same(Tree.lock({}, perk["nomad-a2"]), "mod", "without RVF Carry the carry perks can't be bought")
H.modsOn.RVFCarry = nil

-- Food
local function food(spec)
    spec.classes = { Food = true }
    function spec:getChef() return self.chef end
    function spec:isPackaged() return self.packaged == true end
    function spec:isCooked() return self.cooked == true end
    function spec:isFresh() return self.fresh == true end
    return spec
end
local function eat(item)
    ann.values.HUNGER, ann.values.UNHAPPINESS, ann.values.POISON = 0.5, 50, 0
    ISEatFoodAction.complete({ character = ann, item = item })
end
set(ann, { ["home-k0"] = 1 })
eat(food({ hunger = 0.1, mood = 0, cooked = true }))
near(ann.values.HUNGER, 0.36, "cooked food fills 40% more")
eat(food({ hunger = 0.1, mood = 0, packaged = true, fresh = true }))
near(ann.values.HUNGER, 0.43, "packaged food 30% less")
set(ann, {})
set(bob, { ["home-a1"] = 3 })
eat(food({ hunger = 0.1, mood = 10, chef = "Bob" }))
near(ann.values.UNHAPPINESS, 35, "a good cook's meal lifts the mood 50% more")
set(ann, { ["home-k1"] = 1 })
eat(food({ hunger = 0.1, mood = 10, poison = 20 }))
G.same(ann.values.POISON, 0, "an iron belly is never poisoned by food")
G.same(ann.values.UNHAPPINESS, 50, "and never cheered up by it")

-- Books, trees, fuel, loot
set(ann, { ["prof-a1"] = 3, ["prof-k1"] = 1 })
local book = { character = ann, maxMultiplier = 8 }
ISReadABook.checkMultiplier(book)
near(G.multiplier, 8 * 1.3 * 0.5, "Field Notes and Open Mind change a skill book")
G.same(book.maxMultiplier, 8, "the book itself stays as it was")
set(ann, { ["melee-b2"] = 2 })
local tree = { health = 100, getHealth = function(t) return t.health end, setHealth = function(t, value) t.health = value end }
ISChopTreeAction.animEvent({ axe = { getTreeDamage = function() return 20 end }, tree = tree, character = ann }, "ChopTree")
G.same(tree.health, 90, "Timber adds half a chop")
G.same(G.calls.chop, 1, "and the game still does its own")
set(ann, { ["haul-a1"] = 3 })
local tank = { amount = 10, getContainerContentAmount = function(p) return p.amount end, setContainerContentAmount = function(p, value) p.amount = value end }
Vehicles.Update.GasTank({ getDriver = function() return ann end }, tank, 1)
near(tank.amount, 10 - 0.69, "Light Foot and the road's habit save 31% fuel")

local function box(count, category)
    local container = G.container()
    container.classes = { ItemContainer = true }
    for _ = 1, count do container:AddItem("Base.Nails") end
    for _, item in ipairs(container.items) do function item:getDisplayCategory() return category or "Material" end end
    container.getSourceGrid = function() return { getX = function() return 5 end, getY = function() return 5 end } end
    return container
end
set(ann, {})
set(bob, {})
local plain = box(400)
G.fire("OnFillContainer", "kitchen", "crate", plain)
G.same(#plain.items, 400, "without perks a container holds what the game put in")
set(bob, { ["scav-a0"] = 3 })
ann.x = 90
local more = box(400)
G.fire("OnFillContainer", "kitchen", "crate", more)
G.check(#more.items > 435 and #more.items < 490, "Sharp Eye adds about 16% (" .. #more.items .. ")")
G.fire("OnFillContainer", "kitchen", "crate", {})
ann.x = 0

-- A new character, and the Survivor PDA beside ours
ann.modData.RPGSkillTree = { totalXP = 900 }
ann.hoursLived = 50
Server.record(ann)
ann.hoursLived = 0
G.same(xpOf(ann), 0, "a new character starts over")
G.fire("OnCharacterDeath", bob)
SandboxVars.RVFHandheld = { KeepOnDeath = 50 }
Server.record(bob).xp = 0
local cy = newPlayer("Cy", "unemployed")
cy.modData.RPGSkillTree = { totalXP = 900 }
G.same(xpOf(cy), 900, "Survivor PDA XP comes along once")
Server.record(cy).xp = 1000
G.fire("OnCharacterDeath", cy)
G.same(xpOf(cy), 500, "the host can let a share live on")
set(cy, { ["gun-a1"] = 3 })
activeMods.ProjectRPGExpanded, H.modsOn = true, {}
G.same(H.bonus(cy, "gun"), 0, "our bonuses rest while the Survivor PDA runs")
SandboxVars.RVFHandheld.RunBesideOtherPDA = true
near(H.bonus(cy, "gun"), 0.19, "unless the host wants both")

G.server = true
G.same(Tree.lock({}, perk["build-a0"]), "single", "a perk for single player can't be bought on a server")
G.finish()
