local G = dofile("tools/lua-tests/game.lua")

local SHARED = "mods/Vehicles/RVFRoadworthy/42/media/lua/shared/"
local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFRoadworthy/") then return end
    loaded[name] = true
    dofile(SHARED .. name .. ".lua")
end

local hours, luck = 1000, 0.5
function ZombRandFloat(low, high) return low + (high - low) * luck end
function getGameTime()
    return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end,
        getYear = function() return 1993 end, getMonth = function() return 6 end, getDayPlusOne = function() return 9 end }
end
function getText(key) return key end
Perks = { Mechanics = "Mechanics", Electricity = "Electricity", Maintenance = "Maintenance", MetalWelding = "MetalWelding" }
Fluid = {}
ISBaseTimedAction = { derive = function() return {} end }

require "RVFRoadworthy/State"
require "RVFRoadworthy/Jobs"
local R = RVFRW
local State, Swap, Engine = R.State, R.Swap, R.Engine

local refreshed = 0
RVFVehicles = {
    engines = { i4_23 = { fuel = "gasoline" }, v6_40 = { fuel = "gasoline" }, v8_50 = { fuel = "gasoline" }, d4_39 = { fuel = "diesel" }, d8_73 = { fuel = "diesel" } },
    factoryEngine = function(vehicle) return vehicle.ours and "i4_23" or nil end,
    refresh = function() refreshed = refreshed + 1 end,
}

local function truck(script, ours)
    local v = G.vehicle({ script = "Base." .. script })
    v.ours = ours
    function v:getScript() return { getName = function() return script end, getEngineForce = function() return 4000 end } end
    v.block = { condition = 70, getCondition = function(self) return self.condition end, setCondition = function(self, c) self.condition = c end }
    function v:getPartById(id) return (id == "Engine" or id == "GasTank") and self.block or nil end
    function v:transmitPartCondition() end
    return v, State.of(v)
end

local function open(state)
    local list = {}
    for _, id in ipairs(R.SERVICE_ORDER) do
        if R.SERVICES[id].swap and State.used(state, id, hours) then list[#list + 1] = R.SERVICES[id].swap end
    end
    return table.concat(list, " ")
end

local function work(vehicle, state, step, level, engine)
    local id = Swap.id(state.swap.recipe, step)
    State.finish(state, id, hours)
    return Swap.finish(state, vehicle, id, level or 10, engine)
end

for name, total in pairs({ v6 = 29, v8 = 65, d4 = 82, d8 = 116 }) do G.same(Swap.hours(name), total, name .. " takes the shop hours on the design page") end

local ranger, state = truck("RVF_Ranger91_Long2WD", true)
G.same(state.kind .. " " .. state.timing, "pickup stops", "a stock Ranger is a gasoline pickup with a timing belt")
G.same(open(state), "", "without a plan there is no swap work")
local _, plain = truck("PickUpTruck", false)
G.same(Swap.plan(plain, _, "d8_73"), false, "the game's own pickup can't have a swap")
G.same(Swap.plan(state, ranger, "warp"), false, "nor can anything take an engine nobody knows")
G.check(Swap.plan(state, ranger, "v8_50") and Swap.cancel(state) and not state.swap, "a plan can be dropped before any work")
G.check(Swap.plan(state, ranger, "d8_73"), "a diesel V8 can be planned")
G.same(open(state), "out springs", "first the old engine comes out; the springs can be done any time")

state.miles = 100000
local old = work(ranger, state, "out")
G.check(ranger.block.condition == 0 and ranger:getModData().RVFRoadworthy.engine.id == "none", "without an engine it can't start")
G.same(R.kindOf(ranger), "pickup", "and is still the same truck")
G.same(open(state), "mounts firewall gearbox springs", "then the truck is made ready")
G.same(Swap.cancel(state), false, "now it is too late to drop the plan")
G.check(Swap.plan(state, ranger, "v6_40") and state.swap.recipe == "v6" and open(state) == "mounts gearbox", "but not to choose another engine")
G.check(Swap.plan(state, ranger, "d8_73"), "or to go back to the first choice")
G.check(old.id == "i4_23" and old.miles == 100000 and old.condition == 70 and not Swap.collect(state), "the old engine keeps its miles and wear, and there is one of it")
ranger.block.condition = 40
Swap.keepOff(ranger, state)
G.same(ranger.block.condition, 0, "repairing an engine that isn't there gets nobody anywhere")

work(ranger, state, "mounts", 4)
work(ranger, state, "firewall")
work(ranger, state, "gearbox")
G.same(open(state), "springs fit", "then the engine can go in")
G.check(Swap.takes(state, "swap_d8_fit") == "d8_73" and Swap.takes(state, "swap_d8_springs") == nil, "and only that job takes one")
G.same(Swap.bring(state, { id = "v8_50" }), false, "another engine than planned doesn't fit")
work(ranger, state, "fit", 10, { id = "d8_73", miles = 60000, hours = 2000, condition = 85 })
G.same(open(state), "springs cooling exhaust fuel wiring", "with the engine in, the rest can be done in any order")
for _, step in ipairs({ "exhaust", "fuel", "wiring" }) do work(ranger, state, step) end
G.same(open(state), "springs cooling start", "springs and radiator can be left out")
state.done.engineAir.miles = 90000
work(ranger, state, "start")
G.same(state.ran, false, "the new engine has not run yet, so the empty tank lets no air in")
G.check(state.kind == "dieselpickup" and R.kindOf(ranger) == "dieselpickup" and R.engineOf(state.kind) == Engine, "it is a diesel now, and looked after as one")
G.check(ranger.block.condition == 85 and not state.swap and refreshed == 2, "with the condition its new engine came with")
state.miles = 101000
G.same(Swap.age(state), 61000, "the engine counts its own miles")
G.check(State.used(state, "fuelFilter", hours) == 1000 / 15000 and State.used(state, "ignition", hours) == nil and State.used(state, "turbo", hours) == nil,
    "it wants fuel filters, no spark plugs, and this diesel has no turbo")
G.check(not state.timing and state.done.swap_d8_out == nil, "nothing of the old engine is left behind")

for _ = 1, 60 do Engine.step(state, true, 1, 70, hours) end
G.check(state.heat >= Engine.HOT and state.heat < Engine.DAMAGE, "on the small radiator it runs hot: " .. math.floor(state.heat))
state.towing = true
state.done.coolant.at = hours - 2 * 1095 * 24
for _ = 1, 60 do Engine.step(state, true, 1, 70, hours) end
G.check(state.heat >= Engine.DAMAGE, "and with a trailer and old coolant it cooks: " .. math.floor(state.heat))
state.dryMiles = 0
luck = 0
State.drive(state, 10, hours)
G.check(state.dryMiles >= 10, "on the factory springs the front wears out faster")
G.check(state.mountCracked and State.used(state, "mountWeld", hours) == R.OVERDUE, "poorly welded mounts crack")
Swap.finish(state, ranger, "mountWeld", 9)
G.check(not state.mountCracked and not state.weakMounts, "a good welder puts that right for good")

luck = 0.5
G.check(Swap.plan(state, ranger, "d8_73") and state.swap.recipe == "same", "the same engine again is a short job")
Swap.cancel(state)
G.check(Swap.plan(state, ranger, "i4_23") and state.swap.recipe == "stock", "and the factory engine can go back in")
work(ranger, state, "out")
G.same(R.kindOf(ranger), state.kind, "a diesel truck without its engine is still known")
for _, step in ipairs({ "mounts", "gearbox" }) do work(ranger, state, step) end
work(ranger, state, "fit", 10, old)
for _, step in ipairs({ "cooling", "exhaust", "fuel", "wiring", "start" }) do work(ranger, state, step) end
G.check(state.kind == "pickup" and state.timing == "stops" and not state.heats and not state.sags, "then all is as it was")

local needs = {}
for _, need in ipairs(R.Jobs.needs(Swap.id("d8", "mounts"), "pickup")) do needs[#needs + 1] = need.type .. "x" .. need.count end
G.same(table.concat(needs, " "), "Base.WeldingMaskx1 Base.MetalBarx4 Base.NutsBoltsx4 Base.BlowTorchx24 Base.WeldingRodsx24", "welding takes a mask, steel, gas and rods")

local IN_THE_GAME = {}
for name in ([[BakingSoda Bleach BlowTorch Bucket CopperScrap ElectricWire ElectronicsScrap Funnel Hammer Jack LugWrench MetalBar MetalPipe
    NormalBrake2 NormalSuspension2 NutsBolts Pliers Ratchet RubberHose Saw Screwdriver SheetMetal SmallSheetMetal Soap2 Sponge SteelWool
    WeldingMask WeldingRods Wrench]]):gmatch("%w+") do IN_THE_GAME["Base." .. name] = true end
local unknown, pictureless = {}, {}
function getTexture(name) return name end
for id, service in pairs(R.SERVICES) do
    for kind in pairs(R.KINDS) do
        for _, need in ipairs(service.on and service.on[kind] and R.Jobs.needs(id, kind) or service.swap and R.Jobs.needs(id, "dieselpickup") or {}) do
            if need.type:find("^Base") and not IN_THE_GAME[need.type] then unknown[#unknown + 1] = id .. " " .. need.type end
        end
    end
    for _, own in ipairs({ service, service.petrol or {} }) do
        local picture = own.icon and R.icon(own.icon)
        local file = picture and picture:find("RVF") and io.open("mods/Vehicles/RVFRoadworthy/42/" .. picture, "rb")
        if picture and picture:find("RVF") and not file then pictureless[#pictureless + 1] = id .. " " .. picture end
        if file then file:close() end
    end
end
G.same(table.concat(unknown, ", "), "", "no job asks for a tool the game doesn't have")
G.same(table.concat(pictureless, ", "), "", "our own pictures are asked for by their file, or the game finds none")
local bare = {}
for file in io.popen("ls mods/Vehicles/RVFRoadworthy/42/media/lua/client/*.lua"):lines() do
    for line in io.lines(file) do
        if line:find('getTexture%("Item_RVF') or line:find("getTexture%([%w%.]*[iI][cC][oO][nN]") then bare[#bare + 1] = file:match("[^/]+$") .. ": " .. line end
    end
end
G.same(table.concat(bare, "\n"), "", "and never past R.icon")
G.finish()
