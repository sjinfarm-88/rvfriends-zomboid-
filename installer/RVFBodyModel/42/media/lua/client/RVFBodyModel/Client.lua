RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.CHECK_EVERY_MS = 1000
local lastCheck = 0

local function sandboxDefault()
    local opts = SandboxVars and SandboxVars.RVFBodyModel
    return not opts or opts.EveryoneAverage ~= false
end

local function pickedBody(player)
    local client = RVFBody and RVFBody.Client
    local look = client and client.lookOf and client.lookOf(player)
    return look and look.body
end

local function isElf(player)
    local client = RVFBody and RVFBody.Client
    local rec = client and client.get and client.get(player)
    local h = rec and RVFBody.heritages and RVFBody.heritages[rec.heritage]
    return h and h.elven == true and rec.heritage ~= "halfelf"
end

function M.bodyFor(player)
    local picked = pickedBody(player)
    if picked then
        return RVFBodyModel_isKnown(picked) and picked or nil
    end
    if sandboxDefault() then
        return (player:isFemale() and "F_" or "M_") .. (isElf(player) and "ElfSlender" or "Average")
    end
    return nil
end

function M.apply(player)
    if not player or player:isDead() or not RVFBodyModel_choose then return end
    local body = M.bodyFor(player)
    local changed = RVFBodyModel_choose(player:getUsername(), body)
    local model = body and RVFBodyModel_model(body) or nil
    local visual = player:getHumanVisual()
    if changed or (model and visual:getModel() ~= model) then visual:setForceModel(model) end
    if changed then player:resetModelNextFrame() end
end

local function each(fn)
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p then fn(p) end
    end
    if isClient() then
        local list = getOnlinePlayers()
        for i = 0, (list and list:size() or 0) - 1 do
            local p = list:get(i)
            if p and not p:isLocalPlayer() then fn(p) end
        end
    end
end

local function check()
    local now = getTimestampMs()
    if now - lastCheck < M.CHECK_EVERY_MS then return end
    lastCheck = now
    each(M.apply)
end

local function onReceive(key)
    if type(key) == "string" and key:sub(1, 8) == "RVFBody_" then lastCheck = 0 end
end

Events.OnTick.Add(check)
Events.OnReceiveGlobalModData.Add(onReceive)
