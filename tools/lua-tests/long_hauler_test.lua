local G = dofile("tools/lua-tests/game.lua")
require "RVFCareers_LongHauler"
local R = RVFCareers
local OURS, JOB_FAIRS = { "ours" }, { "Job Fair's" }
G.traits = { ["rvfriendscareers:rvf_longhauler2"] = OURS }

local driver, passenger = G.player({ num = 0 }), G.player({ num = 1 })
driver.traits[OURS], driver.vehicle, passenger.vehicle = true, {}, {}
G.players = { driver, passenger }
local function minute(added)
    for _, p in ipairs(G.players) do p.stats.fatigue = p.stats.fatigue + added end
    G.fire("EveryOneMinute")
end
local function near(got, want, what) G.check(math.abs(got - want) < 1e-9, what .. " (" .. got .. ")") end

driver.stats.fatigue, passenger.stats.fatigue = 0.3, 0.3
G.fire("EveryOneMinute")
near(driver.stats.fatigue, 0.3, "the tiredness a driver starts with stays")
for _ = 1, 30 do minute(0.003) end
near(driver.stats.fatigue, 0.36, "half an hour at the wheel tires a third less")
near(passenger.stats.fatigue, 0.39, "someone without the trait tires as always")
driver.vehicle = nil
for _ = 1, 10 do minute(0.003) end
near(driver.stats.fatigue, 0.39, "on foot the driver tires as always")
driver.vehicle = {}
minute(-0.05)
near(driver.stats.fatigue, 0.34, "sleeping in the vehicle rests as always")
G.client = true
minute(0.003)
near(driver.stats.fatigue, 0.343, "a player's own game leaves it to the server")
G.client = false

local apart = {}
CharacterTraitDefinition = {
    getCharacterTraitDefinition = function(t) return { t } end,
    setMutualExclusive = function(a, b) apart[#apart + 1] = { a, b } end,
}
G.fire("OnGameBoot")
G.same(#apart, 0, "without Job Fair there is nothing to keep apart")
G.traits["hydecojobfair:longhauler"] = JOB_FAIRS
G.fire("OnGameBoot")
G.check(#apart == 1 and apart[1][1] == OURS and apart[1][2] == JOB_FAIRS, "with it the two Long Haulers exclude each other")

G.finish()
