require "RVFRoadworthy/Swap"

-- The engine hoist and engines outside a vehicle. An engine is one item that keeps { id, miles, hours, condition, on, hoist, work }
local R = RVFRoadworthy
local Hoist = {}
R.Hoist = Hoist

Hoist.ITEM, Hoist.ENGINE, Hoist.PALLET = "RVFRoadworthy.EngineHoist", "RVFRoadworthy.LooseEngine", "RVFRoadworthy.EnginePallet"
Hoist.REACH = 8

-- Sizes in tiles, from the hoist's and the pallet's own models
local HOOK_AHEAD, CHAIN_END, PALLET_TOP, BESIDE, CLEAR = 0.46, 1, 0.12, 1.3, 0.35
local LEVEL = 2.44949
local KG_A_UNIT = 5
-- The game draws loose items half as large again as vehicles, and these models are made to a vehicle's size
local LOOSE_SCALE = 2 / 3
local HEIGHTS = { i4_23 = 0.559, v6_29 = 0.482, v6_30 = 0.486, v6_40 = 0.486, v8_50 = 0.489, d4_39 = 0.667, d8_73 = 0.542 }

-- What a game vehicle has under its hood, by the engine force in its script. The diesels are the ones such vans really had
local SMALL_CAR, BIG_CAR = 3700, 4800
local DIESELS = { { "^StepVan", "d4_39" }, { "^VanAmbulance", "d8_73" } }
local OFFROADERS = { "OffRoad", "SUV", "[Jj]eep", "[Bb]ronco", "[Tt]rooper", "4Runner", "Ranger", "S10", "Hilux", "Tacoma" }

local function matches(name, patterns)
    for _, pattern in ipairs(patterns) do
        if string.find(name, pattern) then return true end
    end
    return false
end

function Hoist.engineIn(kind, name, force)
    for _, diesel in ipairs(DIESELS) do
        if string.find(name, diesel[1]) then return diesel[2] end
    end
    if kind == "pickup" then return matches(name, OFFROADERS) and "v6_40" or "v8_50" end
    if kind == "van" then return "v8_50" end
    if kind ~= "car" then return nil end
    return force <= SMALL_CAR and "i4_23" or force >= BIG_CAR and "v8_50" or "v6_30"
end

-- nil for vehicles whose engines we have no model of, and for our own, which know their engine themselves
function Hoist.donor(vehicle, kind)
    if not RVFVehicles or not R.enginesOurs() or RVFVehicles.factoryEngine(vehicle) then return nil end
    local script = vehicle:getScript()
    local id = Hoist.engineIn(kind, script:getName(), script:getEngineForce())
    return id and RVFVehicles.engines[id] and id
end

local function engineOf(item)
    return item:getModData().RVFEngine
end

local function near(ax, ay, x, y, reach)
    return math.abs(ax - x) <= reach and math.abs(ay - y) <= reach
end

local function lookOnGround(x, y, z, reach, found)
    local cell = getCell()
    for sx = math.floor(x - reach), math.floor(x + reach) do
        for sy = math.floor(y - reach), math.floor(y + reach) do
            local square = cell:getGridSquare(sx, sy, z)
            local objects = square and square:getWorldObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                local object = objects:get(i)
                local item = object:getItem()
                local type = item and item:getFullType()
                if type == Hoist.ITEM then
                    found.hoists[#found.hoists + 1] = { item = item, object = object }
                elseif type == Hoist.ENGINE and engineOf(item) then
                    found.engines[#found.engines + 1] = { item = item, object = object, engine = engineOf(item), on = engineOf(item).on or "ground" }
                elseif type == Hoist.PALLET then
                    found.pallets[#found.pallets + 1] = { item = item, object = object }
                end
            end
        end
    end
end

local function lookInBeds(x, y, reach, found)
    local vehicles = getCell():getVehicles():iterator()
    while vehicles:hasNext() do
        local vehicle = vehicles:next()
        if near(vehicle:getX(), vehicle:getY(), x, y, reach) then
            for i = 0, vehicle:getPartCount() - 1 do
                local container = vehicle:getPartByIndex(i):getItemContainer()
                if container then
                    found.beds[#found.beds + 1] = { vehicle = vehicle, container = container }
                    local items = container:getAllTypeRecurse(Hoist.ENGINE)
                    for j = 0, items:size() - 1 do
                        local item = items:get(j)
                        if engineOf(item) then
                            found.engines[#found.engines + 1] = { item = item, container = container, vehicle = vehicle, engine = engineOf(item), on = "bed" }
                        end
                    end
                end
            end
        end
    end
end

local LOOK_AGAIN_MS = 400
local looks = {}

-- Every hoist, engine, pallet and truck bed within reach
function Hoist.look(x, y, z, reach)
    reach = reach or Hoist.REACH
    local key, ms = math.floor(x) .. "|" .. math.floor(y) .. "|" .. z .. "|" .. reach, getTimestampMs()
    local last = looks[key]
    if last and ms - last.at < LOOK_AGAIN_MS then return last end
    for old, look in pairs(looks) do
        if ms - look.at >= LOOK_AGAIN_MS then looks[old] = nil end
    end
    local found = { at = ms, hoists = {}, engines = {}, pallets = {}, beds = {} }
    lookOnGround(x, y, z, reach, found)
    lookInBeds(x, y, reach, found)
    looks[key] = found
    return found
end

function Hoist.lookBy(vehicle)
    return Hoist.look(vehicle:getX(), vehicle:getY(), math.floor(vehicle:getZ()))
end

local function moved() looks = {} end

function Hoist.holds(look, hoist)
    for _, entry in ipairs(look.engines) do
        if entry.on == "hoist" and entry.engine.hoist == hoist.item:getID() then return entry end
    end
    return nil
end

function Hoist.free(look)
    for _, hoist in ipairs(look.hoists) do
        if not Hoist.holds(look, hoist) then return hoist end
    end
    return nil
end

-- The engine to fit: one that hangs ready goes first, then the best of its kind
function Hoist.wanted(look, id)
    local best, rank
    for _, entry in ipairs(look.engines) do
        if entry.engine.id == id then
            local this = entry.engine.condition + (entry.on == "hoist" and 1000 or 0)
            if not best or this > rank then best, rank = entry, this end
        end
    end
    return best
end

-- What stands in the way of a job that needs the hoist; nil when nothing does. id = the engine it takes, if any
function Hoist.missing(vehicle, service, id)
    if not service.hoist then return nil end
    local look = Hoist.lookBy(vehicle)
    if #look.hoists == 0 then return "NoHoist" end
    local entry = service.hoist == "brings" and Hoist.wanted(look, id)
    if service.hoist == "brings" and not entry then return "NoEngine" end
    if entry and entry.on == "hoist" or Hoist.free(look) then return nil end
    return "HoistBusy"
end

local function heading(dx, dy)
    return math.deg(math.atan2(dx, -dy)) % 360
end

local function facing(item)
    local angle = math.rad(item:getWorldZRotation())
    return math.sin(angle), -math.cos(angle)
end

local function open(x, y, z)
    local square = getCell():getGridSquare(math.floor(x), math.floor(y), z)
    return square and square:isFree(false) and square or nil
end

local function put(item, x, y, z, height, dx, dy)
    local square = getCell():getGridSquare(math.floor(x), math.floor(y), z)
    item:setWorldXRotation(0)
    item:setWorldYRotation(0)
    item:setWorldZRotation(heading(dx, dy))
    square:AddWorldInventoryItem(item, x - math.floor(x), y - math.floor(y), height / LEVEL, false)
    local object = item:getWorldItem()
    object:setIgnoreRemoveSandbox(true)
    object:transmitCompleteItemToClients()
    moved()
    return { item = item, object = object }
end

local function lift(entry)
    if entry.container then
        entry.container:Remove(entry.item)
        sendRemoveItemFromContainer(entry.container, entry.item)
    else
        local object, square = entry.object, entry.object:getSquare()
        square:transmitRemoveItemFromSquare(object)
        object:removeFromWorld()
        object:removeFromSquare()
        object:setSquare(nil)
        entry.item:setWorldItem(nil)
    end
    moved()
end

local function takeAway(entry, look)
    lift(entry)
    if entry.on ~= "pallet" then return end
    for _, pallet in ipairs(look.pallets) do
        if near(pallet.object:getWorldPosX(), pallet.object:getWorldPosY(), entry.object:getWorldPosX(), entry.object:getWorldPosY(), 0.3) then
            return lift(pallet)
        end
    end
end

local function hookOf(hoist)
    local dx, dy = facing(hoist.item)
    return hoist.object:getWorldPosX() + dx * HOOK_AHEAD, hoist.object:getWorldPosY() + dy * HOOK_AHEAD, dx, dy
end

-- Rolls the hoist up to the vehicle's nose, unless something is in the way there
function Hoist.roll(hoist, vehicle)
    local nose = vehicle:getAreaCenter("Engine")
    if not nose then return hoist end
    local dx, dy = nose:getX() - vehicle:getX(), nose:getY() - vehicle:getY()
    local far = math.sqrt(dx * dx + dy * dy)
    if far < 0.5 then return hoist end
    dx, dy = dx / far, dy / far
    local hookX, hookY, z = nose:getX() + dx * CLEAR, nose:getY() + dy * CLEAR, math.floor(vehicle:getZ())
    local x, y = hookX + dx * HOOK_AHEAD, hookY + dy * HOOK_AHEAD
    if not open(hookX, hookY, z) or not open(x, y, z) then return hoist end
    lift(hoist)
    return put(hoist.item, x, y, z, 0, -dx, -dy)
end

function Hoist.name(id)
    return getText("IGUI_RVFRoadworthy_EngineItem", RVFVehicles.engines[id].name)
end

local function weighed(item, id)
    local weight = math.floor(RVFVehicles.engines[id].kg / KG_A_UNIT + 0.5)
    item:setWeight(weight)
    item:setActualWeight(weight)
    item:setCustomWeight(true)
end

function Hoist.make(engine)
    local item = instanceItem(Hoist.ENGINE)
    item:getModData().RVFEngine = engine
    item:setName(Hoist.name(engine.id))
    item:setCustomName(true)
    item:setWorldStaticModel("Base.RVF_Ranger91_" .. engine.id .. "_loose")
    item:setWorldScale(LOOSE_SCALE)
    item:setCondition(math.floor(engine.condition), false)
    weighed(item, engine.id)
    return item
end

function Hoist.hang(item, hoist)
    local engine = engineOf(item)
    local x, y, dx, dy = hookOf(hoist)
    engine.on, engine.hoist = "hoist", hoist.item:getID()
    return put(item, x, y, hoist.object:getSquare():getZ(), CHAIN_END - HEIGHTS[engine.id], -dx, -dy)
end

-- Puts an engine that hangs down on a pallet, beside the hoist where there is room
local function setDown(entry, look)
    local hoist
    for _, one in ipairs(look.hoists) do
        if one.item:getID() == entry.engine.hoist then hoist = one end
    end
    local x, y = entry.object:getWorldPosX(), entry.object:getWorldPosY()
    local z, dx, dy = entry.object:getSquare():getZ(), 0, 1
    if hoist then
        x, y, dx, dy = hookOf(hoist)
        for _, side in ipairs({ BESIDE, -BESIDE }) do
            local sx, sy = x - dy * side, y + dx * side
            if open(sx, sy, z) then
                x, y = sx, sy
                break
            end
        end
    end
    lift(entry)
    entry.engine.on, entry.engine.hoist = "pallet", nil
    put(instanceItem(Hoist.PALLET), x, y, z, 0, dx, dy)
    put(entry.item, x, y, z, PALLET_TOP, dx, dy)
end

-- The truck bed or trailer with the most room for this engine
function Hoist.bed(look, item)
    local best, most
    for _, bed in ipairs(look.beds) do
        local room = bed.container:getCapacity() - bed.container:getCapacityWeight()
        if room >= item:getActualWeight() and (not best or room > most) then best, most = bed, room end
    end
    return best
end

local function load(entry, look)
    local bed = Hoist.bed(look, entry.item)
    lift(entry)
    entry.engine.on, entry.engine.hoist = nil, nil
    bed.container:AddItem(entry.item)
    sendAddItemToContainer(bed.container, entry.item)
end

-- Clients only learn what has changed about an engine on its pallet when it is put there anew
function Hoist.showAgain(entry)
    local object = entry.object
    local x, y, z, dx, dy = object:getWorldPosX(), object:getWorldPosY(), object:getSquare():getZ(), facing(entry.item)
    lift(entry)
    put(entry.item, x, y, z, PALLET_TOP, dx, dy)
end

local function rebuilt(entry)
    local engine = entry.engine
    engine.condition, engine.miles, engine.hours, engine.work = 100, 0, 0, nil
    entry.item:setCondition(100, false)
    Hoist.showAgain(entry)
end

-- What can be done with an engine that is out of its vehicle. from = where it has to be
Hoist.WORKS = {
    down = { hours = { 0.2, 0.4 }, from = { hoist = true }, run = setDown },
    load = { hours = { 0.3, 0.6 }, from = { hoist = true }, bed = true, run = load },
    lift = { hours = { 0.2, 0.4 }, from = { pallet = true, ground = true, bed = true }, hook = true, run = function(entry, look)
        local hoist = Hoist.free(look)
        takeAway(entry, look)
        Hoist.hang(entry.item, hoist)
    end },
    rebuild = { hours = { 20, 34 }, from = { pallet = true }, level = 10, xp = 200, tools = { "Base.Wrench", "Base.Ratchet", "Base.Screwdriver" },
        items = { { "RVFRoadworthy.EngineKit", 1 } }, offered = function(engine) return engine.condition < 95 or engine.miles > 1000 end, run = rebuilt },
}
Hoist.WORK_ORDER = { "down", "load", "lift", "rebuild" }

function Hoist.offers(work, entry)
    local rules = Hoist.WORKS[work]
    return rules.from[entry.on] == true and (not rules.offered or rules.offered(entry.engine))
end

function Hoist.find(id, x, y, z)
    local look = Hoist.look(x, y, z)
    for _, entry in ipairs(look.engines) do
        if entry.item:getID() == id then return entry, look end
    end
    return nil
end

-- What keeps this character from doing it: a text key and what goes into it
function Hoist.why(character, work, entry, look)
    local rules, bag = Hoist.WORKS[work], character:getInventory()
    if #look.hoists == 0 and (rules.hook or rules.bed) then return "NoHoist" end
    if rules.hook and not Hoist.free(look) then return "HoistBusy" end
    if rules.bed and not Hoist.bed(look, entry.item) then return "NoBed" end
    if rules.level and character:getPerkLevel(Perks.Mechanics) < rules.level then return "Skill", Perks.Mechanics:getName(), tostring(rules.level) end
    local names = {}
    for _, tool in ipairs(rules.tools or {}) do
        if bag:getItemCountRecurse(tool) < 1 then names[#names + 1] = getItemNameFromFullType(tool) end
    end
    for _, item in ipairs(rules.items or {}) do
        if bag:getItemCountRecurse(item[1]) < item[2] then names[#names + 1] = getItemNameFromFullType(item[1]) end
    end
    if #names > 0 then return "Need", table.concat(names, ", ") end
    return nil
end

-- A finished job that pulls an engine hands it over here; one that fits an engine asks for it first
function Hoist.pulled(vehicle, engine)
    local hoist = Hoist.free(Hoist.lookBy(vehicle))
    if not hoist then return false end
    Hoist.hang(Hoist.make(engine), Hoist.roll(hoist, vehicle))
    return true
end

function Hoist.fetch(vehicle, id)
    local look = Hoist.lookBy(vehicle)
    local entry = Hoist.wanted(look, id)
    if not entry then return nil end
    local engine = entry.engine
    takeAway(entry, look)
    return { id = engine.id, miles = engine.miles, hours = engine.hours, condition = engine.condition }
end

-- Engines are moved with the hoist, never by hand, and a hoist or pallet stays put while an engine is on it
function Hoist.stuck(item)
    local type = item:getFullType()
    if type == Hoist.ENGINE then return true end
    local object = (type == Hoist.ITEM or type == Hoist.PALLET) and item:getWorldItem()
    if not object then return false end
    local look = Hoist.look(object:getWorldPosX(), object:getWorldPosY(), object:getSquare():getZ(), 3)
    if type == Hoist.ITEM then return Hoist.holds(look, { item = item }) ~= nil end
    for _, entry in ipairs(look.engines) do
        if entry.on == "pallet" and near(entry.object:getWorldPosX(), entry.object:getWorldPosY(), object:getWorldPosX(), object:getWorldPosY(), 0.3) then return true end
    end
    return false
end
