local G = dofile("tools/lua-tests/game.lua")

local ROOT = "mods/Vehicles/RVFRoadworthy/42/media/lua/shared/"
local loaded = {}
local gameRequire = require
function require(name)
    if not name:find("^RVFRoadworthy") then return gameRequire(name) end
    if loaded[name] then return end
    loaded[name] = true
    dofile(ROOT .. name .. ".lua")
end
function ZombRandFloat(low, high) return (low + high) / 2 end
function getGameTime() return { getWorldAgeHours = function() return 1000 end } end
require "RVFRoadworthy/State"

local R = RVFRoadworthy
local Exhaust, State = R.Exhaust, R.State
local TANK = 400

local function found(kind)
    local state = { kind = kind, miles = 1000, engineHours = 10, done = {}, codes = {} }
    R.Engine.found(state)
    return state
end
local coach, semi = found("coach"), found("semi")
G.check(coach.def > 0.1 and coach.def < 1, "a found coach has some exhaust fluid left")
G.check(semi.def == nil and Exhaust.view(semi) == nil, "a truck from before 2010 knows none")
Exhaust.step(semi, 500, 0, 0, TANK)
G.check(semi.def == nil and Exhaust.power(semi) == 1 and State.used(semi, "exhaustFluid", 1000) == nil, "and needs none")

coach.def = 1
for _ = 1, 100 do Exhaust.step(coach, 4, 0, 0, TANK) end
G.check(math.abs(coach.def - 0.5) < 0.001, "a full tank of diesel takes half the exhaust fluid: " .. coach.def)
G.check(math.abs(coach.defHolds - 32) < 0.001, "which is 4 percent of the diesel")
G.same(State.used(coach, "exhaustFluid", 1000), 0, "topping up is offered then")
Exhaust.step(coach, 0.39 * 800, 0, 0, TANK)
G.check(Exhaust.isLow(coach) and Exhaust.power(coach) == 1, "at 11 percent the lamp lights and the engine still pulls")
G.same(State.word(State.used(coach, "exhaustFluid", 1000)), "due", "topping up is due")
Exhaust.step(coach, 100, 0, 0, TANK)
G.same(coach.def, 0, "it runs out")
G.same(Exhaust.power(coach), 0.75, "a quarter of the power goes")
G.check(not Exhaust.view(coach).crawls, "but it still drives")
G.same(State.word(State.used(coach, "exhaustFluid", 1000)), "overdue", "topping up is overdue")
Exhaust.step(coach, 0, 0, 15, TANK)
G.check(not coach.crawls, "a short stop changes nothing")
Exhaust.step(coach, 0, 0, 6, TANK)
G.check(coach.crawls and Exhaust.view(coach).crawls, "after 20 minutes of standing it only crawls")
R.Engine.DONE.exhaustFluid(coach)
G.check(not coach.crawls and Exhaust.power(coach) == 1 and math.abs(coach.def - 9.5 / 32) < 0.001, "one jug brings it all back")
coach.def = 0
Exhaust.step(coach, 0, 100, 0, TANK)
G.check(coach.crawls, "filling up with diesel alone ends in a crawl too")
G.check(Exhaust.key(Exhaust.view(coach)) ~= Exhaust.key({ level = 0, crawls = false }), "clients hear about it")
coach.def = 0.95
G.same(State.used(coach, "exhaustFluid", 1000), nil, "a full tank takes no more")
G.finish()
