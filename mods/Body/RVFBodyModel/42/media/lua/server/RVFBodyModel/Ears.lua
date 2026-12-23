RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.EAR_SETS = { HighElf = true, WoodElf = true, DarkElf = true, HalfElf = true }
M.EARS_BY_HERITAGE = { highelf = "HighElf", woodelf = "WoodElf", darkelf = "DarkElf", halfelf = "HalfElf" }
M.GRAFT_EARS = { ["RVFBody.ElvenEarGraft"] = "HighElf" }
M.EAR_POSES = { "Neutral", "Tucked", "Droop", "Perk" }

local HEADGEAR = { "HAT", "FULL_HAT", "FULL_SUIT_HEAD", "FULL_SUIT_HEAD_SCBA", "JACKET_HAT", "JACKET_HAT_BULKY", "SWEATER_HAT" }

local function record(player)
    if not RVFBody or not RVFBody.key then return nil end
    local rec = ModData.get(RVFBody.key(player:getUsername()))
    return type(rec) == "table" and rec or nil
end

function M.earSetFor(player)
    local rec = record(player)
    if not rec or not M.wearsOurBody(rec.look) then return nil end
    local picked = rec.look and rec.look.ears
    if picked == "none" then return nil end
    if picked and M.EAR_SETS[picked] then return picked end
    local fromHeritage = M.EARS_BY_HERITAGE[rec.heritage]
    if fromHeritage then return fromHeritage end
    local graft = rec.slots and rec.slots.ears
    return graft and not graft.off and M.GRAFT_EARS[graft.item] or nil
end

local MOD_HEADGEAR = { "rvfbody:cloakhood" }
local MOD_FACES = { "rvfcreator:facebase", "SPNCC:Face" }
local found = {}

local function modLocations(ids)
    if not found[ids] then
        found[ids] = {}
        for _, id in ipairs(ids) do
            local loc = ItemBodyLocation.get and ItemBodyLocation.get(ResourceLocation.of(id))
            if loc then table.insert(found[ids], loc) end
        end
    end
    return found[ids]
end

-- a balaclava sits in the mask slot; the game calls whatever covers the hair a hat
local function coversHair(player)
    local worn = player:getWornItems()
    for i = 0, worn:size() - 1 do
        local clothing = worn:getItemByIndex(i):getClothingItem()
        if clothing and clothing:isHat() then return true end
    end
    return false
end

local function wearsHeadgear(player)
    for _, key in ipairs(HEADGEAR) do
        local loc = ItemBodyLocation[key]
        if loc and player:getWornItem(loc) then return true end
    end
    for _, loc in ipairs(modLocations(MOD_HEADGEAR)) do
        if player:getWornItem(loc) then return true end
    end
    return coversHair(player)
end

function M.earsLieFlat(player)
    return wearsHeadgear(player) or M.hairOverEars(player:getHumanVisual(), player:isFemale())
end

function M.hasPaintedFace(player)
    for _, loc in ipairs(modLocations(MOD_FACES)) do
        local face = player:getWornItem(loc)
        if face and not face:getFullType():find("Default", 1, true) then return true end
    end
    return false
end

M.POSE_HOLD_MINUTES = 10
local shownPose = {}

local function moodPose(player, last)
    local stats = player:getStats()
    local panic = stats:get(CharacterStat.PANIC)
    if panic > (last == "Perk" and 40 or 60) then return "Perk" end
    local unhappy = stats:get(CharacterStat.UNHAPPINESS)
    local endurance = stats:get(CharacterStat.ENDURANCE)
    if last == "Droop" then
        if unhappy > 30 or endurance < 0.4 then return "Droop" end
    elseif unhappy > 50 or endurance < 0.25 then
        return "Droop"
    end
    return "Neutral"
end

function M.earPoseFor(player)
    local key = player:getUsername() or ""
    local now = getGameTime():getWorldAgeHours() * 60
    local last = shownPose[key]
    local want = M.earsLieFlat(player) and "Tucked" or moodPose(player, last and last.pose)
    if last and want ~= last.pose and want ~= "Tucked" and last.pose ~= "Tucked" and now - last.at < M.POSE_HOLD_MINUTES then
        return last.pose
    end
    if not last or last.pose ~= want then shownPose[key] = { pose = want, at = now } end
    return want
end

local function earType(player, set, pose)
    return M.EAR_ITEM .. (player:isFemale() and "F_" or "M_") .. set .. "_" .. pose
end

-- A head brings its own ears, so a player wears either a head or a pair of ear pieces.
local function pieceFor(player)
    local rec = record(player)
    local head = rec and M.headItemFor(rec.look, rec.heritage, player:isFemale(), M.earsLieFlat(player), M.hasPaintedFace(player))
    if head then return head end
    local set = M.earSetFor(player)
    return set and earType(player, set, M.earPoseFor(player)) or nil
end

function M.applyPieces(player)
    if not player or player:isDead() then return end
    local human = player:getHumanVisual()
    local rec = record(player)
    local pieceChanged = M.wearPiece(human, pieceFor(player), rec and rec.look, rec and rec.heritage)
    local markChanged = M.markBody(human, M.markFor(rec, player:isFemale()))
    if not pieceChanged and not markChanged then return end
    if isServer() then
        sendHumanVisual(player)
    else
        player:resetModelNextFrame()
    end
end

local function eachPlayer(fn)
    if isServer() then
        local list = getOnlinePlayers()
        for i = 0, (list and list:size() or 0) - 1 do fn(list:get(i)) end
    elseif not isClient() then
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            if p then fn(p) end
        end
    end
end

Events.EveryOneMinute.Add(function() eachPlayer(M.applyPieces) end)
Events.OnClientCommand.Add(function(module, command, player)
    if module == "RVFBodyModel" and command == "pieces" then M.applyPieces(player) end
end)
