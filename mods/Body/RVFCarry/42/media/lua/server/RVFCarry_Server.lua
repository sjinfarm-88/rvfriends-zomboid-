if isClient() then return end

local C = RVFCarry
local GAME_BASE = 8
local LOWER_AFTER = 3
local records = {}

local function recordOf(player)
    local key = isServer() and player:getUsername() or player:getPlayerNum()
    local record = records[key]
    if not record or record.player ~= player then
        record = { player = player, bonus = 0, lower = 0 }
        records[key] = record
    end
    return record
end

-- Unified Carry Weight Framework writes the base anew every hour, so with it on the list the bonus goes through it
local function applyBonus(player, record)
    local bonus = C.bonus(player)
    if UnifiedCarryWeightFramework then
        if bonus ~= record.bonus then UnifiedCarryWeightFramework.recomputeAll(player) end
    else
        local base = player:getMaxWeightBase()
        local wiped = base == GAME_BASE and record.bonus ~= 0
        local bare = wiped and base or base - record.bonus
        if base ~= bare + bonus then player:setMaxWeightBase(bare + bonus) end
    end
    record.bonus = bonus
end

-- Carry mods reset the numbers for a moment while they recalculate, so the stop only goes down when it stays lower
local function applyStop(player, record, minutePassed)
    local inventory, stop = player:getInventory(), C.stopFor(player)
    local current = inventory:getCapacity()
    if stop >= current then record.lower = 0 elseif minutePassed then record.lower = record.lower + 1 end
    if stop > current or record.lower >= LOWER_AFTER then
        inventory:setCapacity(stop)
        record.lower = 0
        print("[RVFCarry] " .. player:getUsername() .. ": stop " .. current .. " -> " .. stop
            .. ", comfortable " .. C.healthyComfort(player) .. ", bonus " .. record.bonus)
    end
end

local function tell(player, record)
    record.told = player:getInventory():getCapacity()
    sendServerCommand(player, "RVFCarry", "stop", { id = player:getOnlineID(), stop = record.told })
end

local function update(player, minutePassed)
    if player:isDead() then return end
    local record = recordOf(player)
    applyBonus(player, record)
    applyStop(player, record, minutePassed)
    if isServer() and record.told ~= player:getInventory():getCapacity() then tell(player, record) end
end

function C.refresh(player)
    update(player, false)
end

local function everyone()
    if isServer() then
        local online = getOnlinePlayers()
        for i = 0, online:size() - 1 do update(online:get(i), true) end
        return
    end
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player then update(player, true) end
    end
end

if UnifiedCarryWeightFramework then
    UnifiedCarryWeightFramework.registerBaseModifier({
        id = "RVFCarry.bonus",
        resolve = function(context) return { add = C.bonus(context.player) } end,
    })
end

Events.EveryOneMinute.Add(everyone)
Events.OnClientCommand.Add(function(module, command, player)
    if module == "RVFCarry" and command == "ask" then tell(player, recordOf(player)) end
end)
