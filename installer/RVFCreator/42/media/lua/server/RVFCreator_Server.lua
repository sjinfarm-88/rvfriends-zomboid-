require "RVFCreator/Kit"

local K = RVFCreator.Kit
local again = {}

local function startKit(player, args)
    local md = player:getModData()
    if md[K.DONE_KEY] or player:getHoursSurvived() > K.START_HOURS then return end
    md[K.DONE_KEY] = true
    local injuries = K.option("StartingInjuries", true) and type(args.injuries) == "table" and args.injuries or nil
    local mood = K.option("StartingMood", true) and type(args.mood) == "string" and args.mood or nil
    if injuries then K.applyInjuries(player, injuries) end
    if mood then K.applyMood(player, mood) end
    if K.option("StartingPockets", true) and type(args.pockets) == "table" then K.applyPockets(player, args.pockets) end
    if injuries or mood then table.insert(again, { player = player, injuries = injuries, mood = mood, minutes = 0 }) end
end

local function reapply()
    for i = #again, 1, -1 do
        local job = again[i]
        job.minutes = job.minutes + 1
        if job.minutes % 2 == 0 and job.player:isAlive() then
            if job.injuries then K.applyInjuries(job.player, job.injuries, true) end
            if job.mood then K.applyMood(job.player, job.mood) end
        end
        if job.minutes >= 4 then table.remove(again, i) end
    end
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module == K.MODULE and command == "startKit" and player and type(args) == "table" then startKit(player, args) end
end)
Events.EveryOneMinute.Add(reapply)
