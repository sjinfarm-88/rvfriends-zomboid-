require "RVFBody/Content"
pcall(require, "MF_ISMoodle")

local B = RVFBody
local M = {}
B.Moodles = M

M.NAMES = { "RVFBloodLoss", "RVFConcussion", "RVFRejection", "RVFLowPower", "RVFOverload" }
local LEVEL_VALUE = { [0] = 0.5, 0.4, 0.3, 0.2, 0.1 }

local function bloodLevel(rec)
    local pct = B.bloodPct(rec)
    if pct >= 0.9 then return 0 elseif pct >= 0.75 then return 1 elseif pct >= 0.6 then return 2 elseif pct >= 0.45 then return 3 end
    return 4
end

local function concussionLevel(rec)
    if not rec.concussion then return 0 end
    local left = rec.concussion - getGameTime():getWorldAgeHours()
    if left <= 0 then return 0 elseif left < 2 then return 1 elseif left < 4 then return 2 end
    return 3
end

local function rejectionLevel(player, rec)
    local settling = false
    for _, e in pairs(rec.slots) do
        local def = B.implants[e.item]
        if def and def.kind == "bio" and (e.settle or 0) < 100 then settling = true end
    end
    if not settling then return 0 end
    if (rec.antiRej or 0) > getGameTime():getWorldAgeHours() then return 1 end
    return B.load(rec, B.tocLimbs(player)) > B.capacity(player) and 3 or 2
end

local function powerLevel(rec)
    local low
    for _, e in pairs(rec.slots) do
        if B.needsPower(B.implants[e.item]) and not e.off then low = math.min(low or 100, e.power or 0) end
    end
    if not low or low >= 25 then return 0 elseif low >= 10 then return 1 elseif low > 0 then return 2 end
    return 3
end

local function overloadLevel(player, rec)
    if table.isempty(rec.slots) then return 0 end
    local over = B.load(rec, B.tocLimbs(player)) - B.capacity(player)
    if over <= 0 then return 0 elseif over <= 3 then return 1 elseif over <= 7 then return 2 end
    return 3
end

function M.levels(player, rec)
    return {
        RVFBloodLoss = bloodLevel(rec),
        RVFConcussion = concussionLevel(rec),
        RVFRejection = rejectionLevel(player, rec),
        RVFLowPower = powerLevel(rec),
        RVFOverload = overloadLevel(player, rec),
    }
end

if not (MF and MF.createMoodle and MF.getMoodle) then return end

for _, name in ipairs(M.NAMES) do MF.createMoodle(name) end

local function update()
    local player = getPlayer()
    local rec = player and B.Client and B.Client.get(player)
    if not rec then return end
    for name, level in pairs(M.levels(player, rec)) do
        local moodle = MF.getMoodle(name, player:getPlayerNum())
        if moodle then moodle:setValue(LEVEL_VALUE[level]) end
    end
end

Events.EveryOneMinute.Add(update)
