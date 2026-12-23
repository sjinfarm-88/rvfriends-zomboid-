RVFCreator = RVFCreator or {}
local K = {}
RVFCreator.Kit = K

K.MODULE = "RVFCreator"
K.DONE_KEY = "RVFCreatorKitDone"
K.START_HOURS = 1

K.WOUNDS = { "scratch", "cut", "deep", "burn", "fracture" }
K.CARE = { bandage = true, stitch = true, splint = true }
K.TRUNK = { Head = true, Neck = true, Torso_Upper = true, Torso_Lower = true, Groin = true }

K.MOODS = {
    { id = "rested", set = {} },
    { id = "tired", set = { FATIGUE = 0.6, ENDURANCE = 0.65 } },
    { id = "hungry", set = { HUNGER = 0.45, THIRST = 0.35 } },
    { id = "low", set = { UNHAPPINESS = 0.45, BOREDOM = 0.4 } },
    { id = "stressed", set = { STRESS = 0.6, UNHAPPINESS = 0.2 } },
    { id = "roughNight", set = { FATIGUE = 0.45, THIRST = 0.4, UNHAPPINESS = 0.25 } },
}

function K.option(key, default)
    local sv = SandboxVars and SandboxVars.RVFCreator
    local v = sv and sv[key]
    if v == nil then return default end
    return v
end

function K.mood(id)
    for _, m in ipairs(K.MOODS) do
        if m.id == id then return m end
    end
end

function K.partCount()
    return BodyPartType.ToIndex(BodyPartType.MAX)
end

function K.partName(index)
    return BodyPartType.ToString(BodyPartType.FromIndex(index))
end

function K.allowed(index, key)
    if key == "splint" then return not K.TRUNK[K.partName(index)] end
    return key == "bandage" or key == "stitch" or key == "scratch" or key == "cut" or key == "deep" or key == "burn" or key == "fracture"
end

function K.pocketItem(fullType)
    local script = getScriptManager():FindItem(tostring(fullType))
    if not script or script:isHidden() or script:getObsolete() then return nil end
    local weight = script:getActualWeight()
    if weight <= 0 or weight > K.option("PocketItemWeight", 0.3) then return nil end
    return script, weight
end

local function wound(part, index, state)
    if state.scratch then part:setScratched(true, true) end
    if state.cut then part:setCut(true, true) end
    if state.deep then
        part:setDeepWounded(true)
        part:setDeepWoundTime(ZombRandFloat(15, 20))
    end
    if state.burn then part:setBurned() end
    if state.fracture then part:setFractureTime(ZombRandFloat(30, 50)) end
    if state.stitch and state.deep then
        part:setStitched(true)
        part:setStitchTime(ZombRandFloat(1, 2.5))
    end
    if state.splint and state.fracture and K.allowed(index, "splint") then
        part:setSplint(true, 1)
        part:setSplintItem("Base.Splint")
    end
    if state.bandage then
        part:setBandaged(true, ZombRandFloat(2, 4), false, "Base.Bandage")
    elseif state.scratch or state.cut or state.deep then
        part:setBleeding(true)
        part:setBleedingTime(ZombRandFloat(4, 8))
    end
end

local function hurt(part)
    return part:HasInjury() or part:getFractureTime() > 0 or part:bandaged() or part:getBurnTime() > 0
end

function K.applyInjuries(player, injuries, onlyMissing)
    local bd = player:getBodyDamage()
    local n = 0
    for key, state in pairs(injuries) do
        local index = tonumber(key)
        if index and index >= 0 and index < K.partCount() and type(state) == "table" then
            local part = bd:getBodyPart(BodyPartType.FromIndex(index))
            if part and not (onlyMissing and hurt(part)) then
                wound(part, index, state)
                n = n + 1
                if isServer() then syncBodyPart(part, -1) end
            end
        end
    end
    return n
end

function K.applyMood(player, id)
    local mood = K.mood(id)
    if not mood then return 0 end
    local stats = player:getStats()
    local n = 0
    for statId, frac in pairs(mood.set) do
        local stat = CharacterStat[statId]
        if stat then
            local low, high = stat:getMinimumValue(), stat:getMaximumValue()
            stats:set(stat, low + (high - low) * frac)
            n = n + 1
        end
    end
    if n > 0 and isServer() then syncPlayerStats(player, 0xFFFFFF) end
    return n
end

function K.applyPockets(player, pockets)
    local inv = player:getInventory()
    local room = K.option("PocketWeight", 0.5)
    local given, refused = 0, 0
    for fullType, count in pairs(pockets) do
        local n = math.floor(tonumber(count) or 0)
        local _, weight = K.pocketItem(fullType)
        for _ = 1, math.min(n, 20) do
            if weight and weight <= room then
                local item = inv:AddItem(tostring(fullType))
                if item then
                    room = room - weight
                    given = given + 1
                    if isServer() then sendAddItemToContainer(inv, item) end
                end
            else
                refused = refused + 1
            end
        end
    end
    return given, refused
end

return K
