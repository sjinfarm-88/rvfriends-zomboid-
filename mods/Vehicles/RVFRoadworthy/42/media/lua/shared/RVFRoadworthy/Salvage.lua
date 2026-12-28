require "RVFRoadworthy/Parts"

local R = RVFRW
local Parts = R.Parts
local Salvage = {}
R.Salvage = Salvage

local JUNKYARD = "https://www.slashgear.com/2287740/car-parts-to-buy-avoid-from-junkyard/ (what is worth taking); hours: half of our time to replace it"

Salvage.PARTS = {
    alternator = { take = "takeAlternator", wears = "altWorn", tested = true },
    starter = { take = "takeStarter", wears = "starterWorn", tested = true },
    waterPump = { take = "takeWaterPump", wears = "pumpWorn" },
    fuelPump = { take = "takeFuelPump", wears = "fuelPumpWorn" },
    radiator = { take = "takeRadiator" },
}
Salvage.ORDER = { "alternator", "starter", "waterPump", "fuelPump", "radiator" }
Salvage.METER, Salvage.READS_METER = "RVFRoadworthy.Multimeter", 2
local ON_THE_ENGINE = { "alternator", "starter", "waterPump", "fuelPump" }

local byItem = {}

function Salvage.gone(state, id)
    return state.gone ~= nil and state.gone[id] == true
end

local function lose(state, id)
    state.gone = state.gone or {}
    state.gone[id] = true
end

local EMPTIED = { waterPump = true, radiator = true }
local function missing(state, id)
    local part = Salvage.PARTS[id]
    if part.wears then state[part.wears] = 1 end
    if id == "radiator" then state.radiatorLeak = true end
    if id == "starter" then state.starterStuck, state.starterTapped = nil, nil end
    if EMPTIED[id] then state.coolantLevel = 0 end
    lose(state, id)
end

local function there(state, id)
    if Salvage.gone(state, id) or R.Swap.isOut(state) and id ~= "radiator" then return false end
    if id == "radiator" then return not state.radiatorLeak end
    return R.SERVICES[id].on[state.kind] ~= nil
end

for _, id in ipairs(Salvage.ORDER) do
    local part, service = Salvage.PARTS[id], R.SERVICES[id]
    byItem[service.items[1][1]] = id
    R.SERVICES[part.take] = {
        name = "Take off: " .. id, icon = service.icon, manual = service.manual, engine = true, exact = true, on = {}, strip = id,
        offered = function(state) return there(state, id) end, source = JUNKYARD, place = service.place,
        hours = { service.hours[1] / 2, service.hours[2] / 2 }, tools = service.tools, skill = "Mechanics", xp = math.floor(service.xp / 3),
    }
    R.SERVICE_ORDER[#R.SERVICE_ORDER + 1] = part.take
    Parts.DONE[part.take] = function(state) missing(state, id) end
end

local NEEDS = { tapStarter = { "starter" }, rebuildStarter = { "starter" }, rebuildAlternator = { "alternator" }, radiatorSolder = { "radiator" }, topUp = { "waterPump", "radiator" } }
for id, parts in pairs(NEEDS) do
    local field = R.SERVICES[id].faulty and "faulty" or "offered"
    local before = R.SERVICES[id][field]
    R.SERVICES[id][field] = function(state)
        for _, part in ipairs(parts) do
            if Salvage.gone(state, part) then return false end
        end
        return before(state)
    end
end

function Salvage.partOf(type)
    return byItem[type]
end

function Salvage.wear(item)
    return tonumber(item:getModData().RVFWorn)
end

function Salvage.best(bag, type)
    local items, best, least = bag:getAllTypeRecurse(type), nil, nil
    for i = 0, items:size() - 1 do
        local worn = Salvage.wear(items:get(i)) or 0
        if not best or worn < least then best, least = items:get(i), worn end
    end
    return best, least
end

function Salvage.make(id, worn)
    local item = instanceItem(R.SERVICES[id].items[1][1])
    if worn then item:getModData().RVFWorn = worn end
    item:setName(getText("IGUI_RVFRoadworthy_UsedPart", item:getDisplayName()))
    item:setCustomName(true)
    return item
end

local function hand(character, item)
    local bag = character:getInventory()
    bag:AddItem(item)
    sendAddItemToContainer(bag, item)
end

function Salvage.before(state, job, character)
    local id = R.SERVICES[job].strip or job
    local part = Salvage.PARTS[id]
    if not part then return nil end
    local worn = part.wears and state[part.wears] or not part.wears and state.radiatorLeak and 1 or 0
    local change = { id = id, wears = part.wears, worn = part.wears and worn or nil }
    if job ~= id then
        change.off = true
    else
        change.off = worn < Parts.FAILS_FROM and not Salvage.gone(state, id)
        local _, fresh = Salvage.best(character:getInventory(), R.SERVICES[id].items[1][1])
        change.on = fresh
    end
    return change
end

function Salvage.after(state, change, character)
    if not change then return end
    if change.on then
        if state.gone then state.gone[change.id] = nil end
        if change.wears then state[change.wears] = change.on end
        if Salvage.gone(state, "waterPump") or Salvage.gone(state, "radiator") then state.coolantLevel = 0 end
    end
    if change.off then hand(character, Salvage.make(change.id, change.worn)) end
end

function Salvage.leaves(state)
    local list
    for _, id in ipairs(ON_THE_ENGINE) do
        if Salvage.gone(state, id) then
            list = list or {}
            list[id] = true
        end
    end
    return list
end

function Salvage.arrives(state, without)
    for _, id in ipairs(ON_THE_ENGINE) do
        if state.gone then state.gone[id] = nil end
        if without and without[id] then missing(state, id) end
    end
end

function Salvage.hasMeter(character)
    return character:getPerkLevel(Perks.Electricity) >= Salvage.READS_METER and character:getInventory():containsTypeRecurse(Salvage.METER)
end

function Salvage.volts(id, worn)
    local failing = math.max(0, math.min(1, (worn - Parts.FAILS_FROM) / (1 - Parts.FAILS_FROM)))
    return id == "alternator" and 14.2 - 2 * failing or 10.6 - 2.4 * failing
end

function Salvage.shown(state)
    local worn = {}
    for id, part in pairs(Salvage.PARTS) do worn[id] = part.wears and math.floor((state[part.wears] or 0) * 100 + 0.5) / 100 or nil end
    return worn
end
