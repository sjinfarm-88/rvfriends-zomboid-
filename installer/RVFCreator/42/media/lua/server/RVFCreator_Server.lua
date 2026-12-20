require "RVFCreator/Kit"
require "RVFCreator/Mirror"
require "RVFCreator/FaceKit"

local K = RVFCreator.Kit
local Mi = RVFCreator.Mirror
local FK = RVFCreator.FaceKit
local again = {}
local lastMirror = {}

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
        if job.player:isAlive() then
            if job.injuries and job.minutes % 2 == 0 then K.applyInjuries(job.player, job.injuries, true) end
            if job.mood and job.minutes == 1 then K.applyMood(job.player, job.mood) end
        end
        if job.minutes >= 4 then table.remove(again, i) end
    end
end

local function reply(player, ok, reason)
    if isServer() then
        sendServerCommand(player, K.MODULE, "mirrorDone", { ok = ok, reason = reason })
    else
        triggerEvent("OnServerCommand", K.MODULE, "mirrorDone", { ok = ok, reason = reason })
    end
end

local function validStyle(female, id, beard)
    if type(id) ~= "string" or #id > 80 then return false end
    if beard then return not female and getBeardStylesInstance():FindStyle(id) ~= nil end
    local style = female and getHairStylesInstance():FindFemaleStyle(id) or getHairStylesInstance():FindMaleStyle(id)
    return style ~= nil and not style:isNoChoose()
end

local function validColour(c)
    if type(c) ~= "table" then return false end
    for _, k in ipairs({ "r", "g", "b" }) do
        if type(c[k]) ~= "number" or c[k] < 0 or c[k] > 1 then return false end
    end
    return true
end

local function lookChange(player, args)
    local female = player:isFemale()
    local change = {}
    if args.hair ~= nil then
        if not validStyle(female, args.hair, false) then return nil, "style" end
        change.hair = args.hair
    end
    if args.beard ~= nil then
        if not validStyle(female, args.beard, true) then return nil, "style" end
        change.beard = args.beard
    end
    if args.colour ~= nil then
        if not validColour(args.colour) then return nil, "colour" end
        change.colour = args.colour
    end
    local desc = player:getDescriptor()
    if args.face ~= nil then
        local entry = Mi.faces(desc)[tostring(args.face)]
        if not entry or entry.locked then return nil, "face" end
        change.face = { name = tostring(args.face), id = entry.id, texture = entry.texture }
    end
    if type(args.details) == "table" then
        local all = Mi.details(desc)
        change.details = {}
        for _, name in ipairs(args.details) do
            local entry = all[tostring(name)]
            if not entry or entry.locked then return nil, "detail" end
            table.insert(change.details, { name = tostring(name), id = entry.id, texture = entry.texture })
        end
    end
    if args.body ~= nil then
        if type(args.body) ~= "string" or #args.body > 40 or not args.body:match("^[%w_]+$") then return nil, "body" end
        change.body = args.body
    end
    if args.faceKit ~= nil then
        local look = FK.clean(args.faceKit)
        if not look then return nil, "kit" end
        change.faceKit = look
    end
    return change
end

local function mirror(player, args)
    if not Mi.enabled() then return reply(player, false, "off") end
    if not Mi.nearMirror(player) then return reply(player, false, "noMirror") end
    local who = player:getUsername() or tostring(player:getOnlineID())
    local now = getTimestampMs()
    if lastMirror[who] and now - lastMirror[who] < Mi.WAIT_MS then return reply(player, false, "wait") end
    local change, bad = lookChange(player, args)
    if not change then return reply(player, false, bad) end
    local missing = Mi.missing(player, change)
    if missing then return reply(player, false, missing) end
    lastMirror[who] = now
    local hv = player:getHumanVisual()
    if change.hair then hv:setHairModel(change.hair) end
    if change.beard then hv:setBeardModel(change.beard) end
    if change.colour then
        local c = change.colour
        hv:setHairColor(ImmutableColor.new(c.r, c.g, c.b, 1))
        hv:setBeardColor(ImmutableColor.new(c.r, c.g, c.b, 1))
        Mi.useDye(player)
    end
    if change.faceKit and RVFCreator.ServerFaces then RVFCreator.ServerFaces.wear(player, change.faceKit) end
    if change.body and RVFBody and RVFBody.Server and RVFBody.Server.setLook then RVFBody.Server.setLook(player, { body = change.body }) end
    player:resetModel()
    sendHumanVisual(player)
    triggerEvent("OnClothingUpdated", player)
    reply(player, true)
    if change.face or change.details then
        local ok, FM = pcall(require, "CharacterCustomisation/FaceManager/Main")
        if ok and type(FM) == "table" and FM.SetCustomisation then
            local data = player:getModData().SPNCharCustom or {}
            FM.SetCustomisation(player, { face = change.face or data.face, bodyDetails = change.details or data.bodyDetails,
                muscleVisuals = data.muscleVisuals, bodyHairGrowth = data.bodyHairGrowthEnabled })
        end
    end
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= K.MODULE or not player or type(args) ~= "table" then return end
    if command == "startKit" then startKit(player, args) end
    if command == "mirror" then mirror(player, args) end
end)
Events.EveryOneMinute.Add(reapply)
