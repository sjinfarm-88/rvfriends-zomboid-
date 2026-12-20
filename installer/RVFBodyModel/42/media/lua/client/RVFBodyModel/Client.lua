RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.CHECK_EVERY_MS = 1000
local lastCheck = 0

local function sandboxDefault()
    local opts = SandboxVars and SandboxVars.RVFBodyModel
    return opts ~= nil and opts.EveryoneAverage == true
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

M.HEIGHTS = {
    human = { min = 95, max = 105, default = 100 },
    halfelf = { min = 97, max = 107, default = 102 },
    highelf = { min = 103, max = 110, default = 106 },
    woodelf = { min = 94, max = 101, default = 97 },
    darkelf = { min = 98, max = 105, default = 101 },
}

function M.heightRange(heritage)
    if RVFBody and type(RVFBody.heightRange) == "function" then
        local range = RVFBody.heightRange(heritage)
        if type(range) == "table" and range.min and range.max and range.default then return range end
    end
    return M.HEIGHTS[heritage] or M.HEIGHTS.human
end

function M.heightFor(player)
    local client = RVFBody and RVFBody.Client
    local rec = client and client.get and client.get(player)
    local range = M.heightRange(rec and rec.heritage)
    local picked = tonumber(rec and rec.look and rec.look.height)
    if not picked then return range.default end
    return math.max(range.min, math.min(range.max, picked))
end

function M.bodyFor(player)
    local picked = pickedBody(player)
    if picked and RVFBodyModel_isKnown(picked) then return picked end
    if picked or sandboxDefault() then
        return (player:isFemale() and "F_" or "M_") .. (isElf(player) and "ElfSlender" or "Average")
    end
    return nil
end

function M.apply(player)
    if not player or player:isDead() or not RVFBodyModel_choose then return end
    local body = M.bodyFor(player)
    local changed = RVFBodyModel_choose(player:getUsername(), body)
    local model = body and RVFBodyModel_modelFor(player, body) or nil
    local visual = player:getHumanVisual()
    if (changed and not model) or (model and visual:getModel() ~= model) then
        visual:setForceModel(model)
        changed = true
    end
    if changed then player:resetModelNextFrame() end
    if RVFBodyModel_setHeight then RVFBodyModel_setHeight(player:getUsername(), M.heightFor(player) / 100) end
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
