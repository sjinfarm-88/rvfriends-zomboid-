RVFHandheld = RVFHandheld or {}
local H = RVFHandheld

H.MODULE = "RVFHandheld"
H.VERSION = 1
H.ITEM = "RVFHandheld.Handheld"
H.OTHER_PDA = "ProjectRPGExpanded"
H.SMALL_XP_STEP, H.FIRST_LEVEL_XP, H.TOP_LEVEL_XP = 60, 150, 2400
H.MAX_LEVEL = 200
H.FREE_RESET_LEVEL = 20
H.RESET_DAYS = 7
H.UNDO_HOURS = 1

function H.isSingle()
    return not (isClient() or isServer())
end

-- Only this side may change points, XP and rewards: the server, or the game itself in single player
function H.hasAuthority()
    return not isClient()
end

function H.sandbox(name, default)
    local page = SandboxVars and SandboxVars.RVFHandheld
    local value = page and page[name]
    if value == nil then return default end
    return value
end

function H.clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function H.nameOf(player)
    return tostring(player:getUsername() or "")
end

H.modsOn = {}

function H.modIsOn(id)
    if H.modsOn[id] == nil then H.modsOn[id] = getActivatedMods():contains(id) end
    return H.modsOn[id]
end

function H.otherPDAIsOn()
    return H.modIsOn(H.OTHER_PDA)
end

-- Two PDAs that both hand out bonuses would stack, so ours rests while the Survivor PDA runs, unless the host allows both
function H.isResting()
    return not H.sandbox("RunBesideOtherPDA", false) and H.otherPDAIsOn()
end

function H.xpForNext(level)
    return math.min(H.FIRST_LEVEL_XP + H.SMALL_XP_STEP * (level - 1), H.TOP_LEVEL_XP)
end

function H.levelFor(xp)
    local level, left = 1, math.max(0, tonumber(xp) or 0)
    while level < H.MAX_LEVEL and left >= H.xpForNext(level) do
        left = left - H.xpForNext(level)
        level = level + 1
    end
    return level, left, H.xpForNext(level)
end

function H.players()
    local out = {}
    if H.isSingle() then
        for i = 0, getNumActivePlayers() - 1 do out[#out + 1] = getSpecificPlayer(i) end
        return out
    end
    local online = getOnlinePlayers()
    for i = 0, (online and online:size() or 0) - 1 do out[#out + 1] = online:get(i) end
    return out
end

function H.livingPlayers()
    local out = {}
    for _, player in ipairs(H.players()) do
        if not player:isDead() then out[#out + 1] = player end
    end
    return out
end

function H.careerOf(player)
    local profession = player:getDescriptor() and player:getDescriptor():getCharacterProfession()
    return profession and tostring(profession:getName()) or ""
end

function H.careerPoints(career)
    for _, road in ipairs(H.ROADS) do
        if road.career == career then return 1 end
    end
    return 0
end

function H.pointsEarned(xp, career)
    return H.levelFor(xp) - 1 + H.careerPoints(career)
end

function H.day()
    return math.floor(getGameTime():getWorldAgeHours() / 24)
end

function H.log(text)
    print("[RVFHandheld] " .. text)
end

local stopped = {}

function H.guard(what, fn)
    if stopped[what] then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    stopped[what] = true
    H.log(what .. " stopped until the next start after an error: " .. tostring(result))
    return nil
end

local SETTINGS = { "BonusStrength", "XPSpeed", "KeepOnDeath", "GiveDevice", "ImportOtherPDA", "RunBesideOtherPDA", "BoardSize", "JobPay" }

local function logSettings()
    local parts = {}
    for _, name in ipairs(SETTINGS) do parts[#parts + 1] = name .. "=" .. tostring(H.sandbox(name)) end
    H.log("settings: " .. table.concat(parts, ", ") .. ", resting=" .. tostring(H.isResting()))
end

Events.OnGameStart.Add(logSettings)
Events.OnServerStarted.Add(logSettings)

local info = getModInfoByID("RVFHandheld")
H.log(tostring(info and info:getModVersion()) .. " ready")
