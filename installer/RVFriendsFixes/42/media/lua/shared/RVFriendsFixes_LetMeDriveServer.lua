-- Let Me Drive 0.5.0 sizes its budget from the gaps between ticks; a server's fixed 100 ms tick starves it
if not isServer() then return end

local function apply()
  local LMD = rawget(_G, "LetMeDrive")
  local S = LMD and LMD.Scheduler
  if type(S) ~= "table" or type(S.budget) ~= "function" then return false end
  local orig = S.budget
  S.budget = function(state, config, paused, inGame, lastFrameMs, arrivals, ...)
    -- The original still runs for its frame history; only its answer is replaced by the configured ceiling
    local b = orig(state, config, paused, inGame, lastFrameMs, arrivals, ...)
    if not inGame or paused or type(config) ~= "table" then return b end
    if type(arrivals) == "number" and type(config.arrivalGate) == "number" and arrivals >= config.arrivalGate then return 0 end
    local cap = tonumber(config.maxBudgetMs) or 4
    if cap > 8 then cap = 8 end
    if cap < 1 then cap = 1 end
    return cap
  end
  print("[RVFriendsFixes] Let Me Drive server budget fix on (fixed " .. tostring(LMD.Config and LMD.Config.maxBudgetMs or 4) .. " ms per tick)")
  return true
end

if not apply() then
  print("[RVFriendsFixes] Let Me Drive server budget fix NOT applied: LetMeDrive.Scheduler.budget was not found (Let Me Drive must be above RVFriendsFixes on the mod list)")
end
