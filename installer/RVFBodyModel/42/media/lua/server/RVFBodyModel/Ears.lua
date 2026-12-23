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
local modHeadgear

local function modLocations()
    if not modHeadgear then
        modHeadgear = {}
        for _, id in ipairs(MOD_HEADGEAR) do
            local loc = ItemBodyLocation.get and ItemBodyLocation.get(ResourceLocation.of(id))
            if loc then modHeadgear[#modHeadgear + 1] = loc end
        end
    end
    return modHeadgear
end

local function wearsHeadgear(player)
    for _, key in ipairs(HEADGEAR) do
        local loc = ItemBodyLocation[key]
        if loc and player:getWornItem(loc) then return true end
    end
    for _, loc in ipairs(modLocations()) do
        if player:getWornItem(loc) then return true end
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
    local want = wearsHeadgear(player) and "Tucked" or moodPose(player, last and last.pose)
    if last and want ~= last.pose and want ~= "Tucked" and last.pose ~= "Tucked" and now - last.at < M.POSE_HOLD_MINUTES then
        return last.pose
    end
    if not last or last.pose ~= want then shownPose[key] = { pose = want, at = now } end
    return want
end

local function earType(player, set, pose)
    return "RVFBodyModel.Ears_" .. (player:isFemale() and "F_" or "M_") .. set .. "_" .. pose
end

local function isEarType(itemType)
    return type(itemType) == "string" and itemType:sub(1, 18) == "RVFBodyModel.Ears_"
end

function M.applyEars(player)
    if not player or player:isDead() then return end
    local human = player:getHumanVisual()
    local set = M.earSetFor(player)
    local target = set and earType(player, set, M.earPoseFor(player)) or nil
    local changed = false
    if target and not human:hasBodyVisualFromItemType(target) then
        local ears = human:addBodyVisualFromItemType(target)
        if ears then
            ears:setTextureChoice(math.max(0, math.min(4, human:getSkinTextureIndex())))
            changed = true
        end
    end
    local visuals = human:getBodyVisuals()
    for i = visuals:size() - 1, 0, -1 do
        local itemType = visuals:get(i):getItemType()
        if isEarType(itemType) and itemType ~= target then
            human:removeBodyVisualFromItemType(itemType)
            changed = true
        end
    end
    if not changed then return end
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

Events.EveryOneMinute.Add(function() eachPlayer(M.applyEars) end)
