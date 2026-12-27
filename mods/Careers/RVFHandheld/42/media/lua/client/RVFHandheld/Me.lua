require "RVFHandheld/State"

local H = RVFHandheld
if H.Me then return end

local Me = {}
H.Me = Me

local LOOK_MS = 500
local FARTHEST = 40
local NEAR, NEAR_FOR_FULL = 15, 10
local DANGER_STEPS = { 1, 3, 6, 10, 18 }

local NEEDS = { { id = "food", icon = "need-food", stat = "HUNGER" }, { id = "water", icon = "need-water", stat = "THIRST" },
    { id = "rest", icon = "need-rest", stat = "FATIGUE" }, { id = "wind", icon = "need-wind", stat = "ENDURANCE", isGood = true },
    { id = "calm", icon = "need-calm", stat = "STRESS" }, { id = "mood", icon = "need-mood", stat = "UNHAPPINESS" } }

local function isBandaged(part) return part:bandaged() end

local WOUNDS = {
    { id = "bleeding", rank = 9, has = function(part) return part:bleeding() and not part:bandaged() end },
    { id = "bullet", rank = 8, has = function(part) return part:haveBullet() end },
    { id = "glass", rank = 7, has = function(part) return part:haveGlass() end },
    { id = "deep", rank = 6, has = function(part) return part:deepWounded() end },
    { id = "bite", rank = 6, has = function(part) return part:bitten() end, isTended = isBandaged },
    { id = "dirty", rank = 5, has = function(part) return part:bandaged() and part:isBandageDirty() end },
    { id = "infected", rank = 5, has = function(part) return part:isInfectedWound() end },
    { id = "fracture", rank = 4, has = function(part) return part:getFractureTime() > 0 end, isTended = function(part) return part:isSplint() end },
    { id = "burn", rank = 4, has = function(part) return part:getBurnTime() > 0 end, isTended = isBandaged },
    { id = "cut", rank = 3, has = function(part) return part:isCut() end, isTended = isBandaged },
    { id = "scratch", rank = 2, has = function(part) return part:scratched() end, isTended = isBandaged },
    { id = "sore", rank = 1, has = function(part) return part:getStiffness() > 20 end },
}
local URGENT = 7

local function kept(make)
    local value, at, whose
    return function(player)
        local now = getTimestampMs()
        if not at or now - at >= LOOK_MS or whose ~= player then value, at, whose = make(player), now, player end
        return value
    end
end

function Me.stat(player, name)
    local stat = CharacterStat[name]
    return player:getStats():get(stat) / stat:getMaximumValue()
end

Me.needs = kept(function(player)
    local out = {}
    for i, need in ipairs(NEEDS) do
        local value = Me.stat(player, need.stat)
        out[i] = { id = need.id, icon = need.icon, share = H.clamp(need.isGood and value or 1 - value, 0, 1) }
    end
    return out
end)

Me.wounds = kept(function(player)
    local out, parts = {}, player:getBodyDamage():getBodyParts()
    for i = 0, parts:size() - 1 do
        local part = parts:get(i)
        for _, wound in ipairs(WOUNDS) do
            if wound.has(part) then
                local kind = part:getType()
                out[#out + 1] = { part = BodyPartType.ToString(kind), name = BodyPartType.getDisplayName(kind), id = wound.id, rank = wound.rank,
                    isUrgent = wound.rank >= URGENT, isTended = wound.isTended ~= nil and wound.isTended(part), pain = part:getPain() }
                break
            end
        end
    end
    table.sort(out, function(a, b)
        if a.isTended ~= b.isTended then return b.isTended end
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.part < b.part
    end)
    return out
end)

Me.dead = kept(function(player)
    local out, list = {}, getCell():getZombieList()
    for i = 0, list:size() - 1 do
        local zombie = list:get(i)
        local dx, dy = zombie:getX() - player:getX(), zombie:getY() - player:getY()
        local far = math.sqrt(dx * dx + dy * dy)
        if far <= FARTHEST and not zombie:isDead() then out[#out + 1] = { dx = dx, dy = dy, far = far } end
    end
    return out
end)

function Me.scopeRange(player)
    return H.clamp(NEAR + H.bonus(player, "scope"), NEAR, FARTHEST)
end

function Me.danger(player)
    local near, inScope, level = 0, 0, 0
    for _, zombie in ipairs(Me.dead(player)) do
        if zombie.far <= Me.scopeRange(player) then near, inScope = near + (zombie.far <= NEAR_FOR_FULL and 1 or 0.5), inScope + 1 end
    end
    for i, from in ipairs(DANGER_STEPS) do
        if near >= from then level = i end
    end
    return level, inScope
end

local RESTING_PULSE, PANIC_PULSE, TIRED_PULSE = 68, 60, 45

function Me.pulse(player)
    return math.floor(RESTING_PULSE + Me.stat(player, "PANIC") * PANIC_PULSE + (1 - Me.stat(player, "ENDURANCE")) * TIRED_PULSE + 0.5)
end

function Me.days(player)
    return math.floor(player:getHoursSurvived() / 24) + 1
end

Me.crew = kept(function(player)
    local out, players = {}, isClient() and getOnlinePlayers() or nil
    for i = 0, (players and players:size() or 0) - 1 do
        local other = players:get(i)
        if other ~= player then
            local dx, dy = other:getX() - player:getX(), other:getY() - player:getY()
            out[#out + 1] = { name = other:getDisplayName(), x = other:getX(), y = other:getY(), far = math.sqrt(dx * dx + dy * dy), isAsleep = other:isAsleep(), isDead = other:isDead() }
        end
    end
    table.sort(out, function(a, b) return a.far < b.far end)
    return out
end)

function H.clock()
    local time = getGameTime()
    local hour, minute = time:getHour(), time:getMinutes()
    if getCore():getOptionClock24Hour() then return string.format("%d:%02d", hour, minute) end
    return string.format("%d:%02d %s", (hour + 11) % 12 + 1, minute, hour < 12 and "AM" or "PM")
end
