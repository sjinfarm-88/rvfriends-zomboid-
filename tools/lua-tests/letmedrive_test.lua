local G = dofile("tools/lua-tests/game.lua")
local FIX = "installer/RVFriendsFixes/42/media/lua/shared/RVFriendsFixes_LetMeDriveServer.lua"

local seen
local function letMeDrive()
    seen = { calls = 0 }
    local function budget(...)
        seen.calls = seen.calls + 1
        seen.args = { n = select("#", ...), ... }
        return 0.05
    end
    LetMeDrive = { Config = { maxBudgetMs = 4, arrivalGate = 256 }, Scheduler = { budget = budget } }
    return budget
end

G.server = false
local own = letMeDrive()
dofile(FIX)
G.check(LetMeDrive.Scheduler.budget == own and #G.printed == 0, "in a game that is no server nothing is changed and nothing is said")

G.server = true
dofile(FIX)
local budget, config, state = LetMeDrive.Scheduler.budget, LetMeDrive.Config, {}
G.check(budget ~= own, "on a server Let Me Drive's budget function is replaced")
G.same(G.logged("Let Me Drive server budget fix on (fixed 4 ms per tick)"), 1, "and the log says the fix is on")
G.same(G.logged("NOT applied"), 0, "and nothing about a fix that was not applied")

G.same(budget(state, config, false, true, 100, 0), 4, "in the game and not paused the budget is the configured ceiling")
G.same(seen.calls, 1, "Let Me Drive's own function still runs once per call, for its frame history")
config.maxBudgetMs = 20
G.same(budget(state, config, false, true, 100, 0), 8, "a ceiling above 8 ms counts as 8")
config.maxBudgetMs = 0.2
G.same(budget(state, config, false, true, 100, 0), 1, "one below 1 ms counts as 1")
config.maxBudgetMs = "?"
G.same(budget(state, config, false, true, 100, 0), 4, "one that is no number counts as 4")
G.same(budget(state, config, false, true, 100, 256), 0, "a tick on which a burst of squares arrived gets no budget")
G.same(budget(state, config, true, true, 100, 0), 0.05, "paused: Let Me Drive's own answer")
G.same(budget(state, config, false, false, 100, 0), 0.05, "not in the game yet: Let Me Drive's own answer")

budget(state, config, false, true, 100, 0, "seventh", "eighth")
G.check(seen.args.n == 8 and seen.args[7] == "seventh" and seen.args[8] == "eighth",
    "arguments a newer Let Me Drive adds reach its own function")
local ok, answer = pcall(budget, state, 7, false, true, 100, {})
G.check(ok and answer == 0.05, "a call whose settings are no table gets Let Me Drive's own answer instead of an error")

G.printed = {}
LetMeDrive = { Scheduler = {} }
ok = pcall(dofile, FIX)
G.check(ok and G.logged("Let Me Drive server budget fix NOT applied") == 1, "a Let Me Drive without Scheduler.budget: one line says the fix was not applied")
G.printed = {}
LetMeDrive = nil
ok = pcall(dofile, FIX)
G.check(ok and G.logged("Let Me Drive server budget fix NOT applied") == 1 and G.logged("fix on") == 0, "no Let Me Drive loaded before this file: the same line")

G.finish()
