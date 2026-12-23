RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.CHECK_EVERY_MS = 1000
local lastCheck = 0
local lastModel = {}

local function lookOf(player)
    local client = RVFBody and RVFBody.Client
    return client and client.lookOf and client.lookOf(player) or nil
end

function M.heightFor(player)
    local client = RVFBody and RVFBody.Client
    return M.heightIn(client and client.get and client.get(player))
end

function M.bodyFor(player)
    local client = RVFBody and RVFBody.Client
    local rec = client and client.get and client.get(player)
    return M.bodyNameFor(lookOf(player), rec and rec.heritage, player:isFemale())
end

function M.apply(player)
    if not player or player:isDead() or not RVFBodyModel_choose then return end
    local body = M.bodyFor(player)
    local changed = RVFBodyModel_choose(player:getUsername(), body)
    local model = body and RVFBodyModel_modelFor(player, body) or nil
    local visual = player:getHumanVisual()
    local name = player:getUsername() or ""
    if (changed and not model) or (model and (visual:getModel() ~= model or lastModel[name] ~= model)) then
        visual:setForceModel(model)
        changed = true
    end
    lastModel[name] = model
    if changed then player:resetModelNextFrame() end
    if RVFBodyModel_setHeight then RVFBodyModel_setHeight(player:getUsername(), M.heightFor(player) / 100) end
end

local lastPieces = {}

function M.refreshPieces(player)
    if player:isDead() then return end
    local name = player:getUsername() or ""
    local now = tostring(M.earsLieFlat(player)) .. (M.bodyFor(player) or "")
    if lastPieces[name] == now then return end
    lastPieces[name] = now
    if isClient() then
        sendClientCommand(player, "RVFBodyModel", "pieces", {})
    else
        M.applyPieces(player)
    end
end

local function eachOwn(fn)
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p then fn(p) end
    end
end

local function each(fn)
    eachOwn(fn)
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
    eachOwn(M.refreshPieces)
    if RVFBodyModel_redrawFallen then RVFBodyModel_redrawFallen() end
end

local function onReceive(key)
    if type(key) == "string" and key:sub(1, 8) == "RVFBody_" then lastCheck = 0 end
end

Events.OnTick.Add(check)
Events.OnReceiveGlobalModData.Add(onReceive)
