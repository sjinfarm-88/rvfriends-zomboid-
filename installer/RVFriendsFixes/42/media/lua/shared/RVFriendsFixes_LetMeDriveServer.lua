-- RVFriendsFixes_LetMeDriveServer.lua
-- Server-only fix for Let Me Drive! 0.5.0 (Workshop 3805307651) on a hosted
-- or dedicated server. Does nothing on a client or in single player.
--
-- Problem (measured on Trevor's hosted RVFriendsSPMP, 12-12): Let Me Drive
-- queues every other mod's LoadGridsquare/LoadChunk work and runs it in each
-- tick's spare time. Its budget controller judges spare time from the gap
-- between ticks. A PZ server ticks on a fixed 100 ms timer
-- (GameServer: UpdateLimit(100), FPS = 10) and catches up after a slow tick,
-- so gaps swing 60-150 ms. The controller reads that swing as overload and
-- holds the budget near zero: fed the server's real tick gaps, the mod's own
-- Scheduler gives 0.05 ms per tick (budget > 0 on 6% of ticks). Result in
-- the logs: 1.56 million squares queued, 25,056 run (1.6%), 1.49 million
-- dropped unrun when their chunk unloaded, queue stuck at 60-130k.
-- So server-side mod setup (53 handlers: Arcadia RV plumbing, Claimable
-- Outposts territory, ADW base safety, Fence Sheets, Railroader, ...)
-- mostly never runs on the server.
--
-- Fix: on the server only, once in game, give the drain its configured
-- per-tick ceiling (maxBudgetMs, default 4 ms of each 100 ms tick) instead
-- of the starved controller value. The arrival gate (no drain on a tick
-- that just received a chunk burst) and pausing are kept as the mod has them.
-- Clients keep Let Me Drive exactly as it is.
--
-- Undo: delete this file (or take RVFriendsFixes off the server list).

if not isServer() then return end

local PATCH_TAG = "RVFriendsLMDServer"

local function apply()
  local LMD = rawget(_G, "LetMeDrive")
  local S = LMD and LMD.Scheduler
  if type(S) ~= "table" or type(S.budget) ~= "function" then return false end
  if S[PATCH_TAG] then return true end
  local orig = S.budget
  S.budget = function(state, config, paused, inGame, lastFrameMs, arrivals)
    -- Keep the original bookkeeping (frame history), then override its answer.
    local b = orig(state, config, paused, inGame, lastFrameMs, arrivals)
    if not inGame or paused then return b end
    if arrivals ~= nil and config.arrivalGate ~= nil and arrivals >= config.arrivalGate then return 0 end
    local cap = tonumber(config.maxBudgetMs) or 4
    if cap > 8 then cap = 8 end
    if cap < 1 then cap = 1 end
    return cap
  end
  S[PATCH_TAG] = true
  print("[RVFriendsFixes] Let Me Drive server budget fix on (fixed " .. tostring(LMD.Config and LMD.Config.maxBudgetMs or 4) .. " ms per tick)")
  return true
end

-- Let Me Drive's shared files may load before or after this one.
if not apply() then
  if Events and Events.OnGameBoot then Events.OnGameBoot.Add(apply) end
  if Events and Events.OnServerStarted then Events.OnServerStarted.Add(apply) end
end
