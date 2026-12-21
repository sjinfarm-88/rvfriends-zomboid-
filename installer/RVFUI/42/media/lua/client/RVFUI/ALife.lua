require "RVFUI/Core"

local UI = RVFUI
if UI.ALife then return end

local ALife = {}
UI.ALife = ALife

local LOCAL_MS, REMOTE_MS, SHELLS_MS = 1000, 2000, 1000
local MARGIN = 20
local SHELL_SLICES, SHELL_MIN = 15, 64
local STANCES = { "hostile", "careful", "neutral", "friendly" }

function ALife.isPerson(z)
    local Interop = ProjectALife and ProjectALife.Interop
    return Interop ~= nil and type(Interop.isNpc) == "function" and Interop.isNpc(z) == true
end

function ALife.mapMod()
    local M = ALifeNpcMap
    if type(M) == "table" and type(M.rows) == "table" then return M end
    return nil
end

function ALife.theirMapsShow()
    local world = ISWorldMap_instance
    if world and world:isVisible() then return true end
    local mini = getPlayerMiniMap and getPlayerMiniMap(0)
    return mini ~= nil and mini:isReallyVisible() == true
end

function ALife.filter(reach)
    local options = PZAPI and PZAPI.ModOptions and PZAPI.ModOptions:getOptions("ALifeNpcMap")
    local ticks = options and options:getOption("stances")
    local stances = {}
    for i, name in ipairs(STANCES) do
        stances[name] = not (ticks and ticks.values and ticks.values[i]) or ticks:getValue(i) == true
    end
    local slider = options and options:getOption("radius")
    local radius = math.floor(tonumber(slider and slider:getValue()) or 0)
    local wanted = math.ceil(reach) + MARGIN
    if radius <= 0 or radius > wanted then radius = wanted end
    return { radius = radius, stances = stances }
end

function ALife.shells(list)
    local out = {}
    if not list then return out end
    return ALife.shellsRange(list, 0, list:size() - 1, out)
end

function ALife.shellsRange(list, first, last, out)
    for i = first, last do
        local z = list:get(i)
        if z and not z:isDead() and z:hasModData() then
            local data = z:getModData()
            local uid, generation = data.ProjectALifeUID, tonumber(data.ProjectALifeGeneration)
            if type(uid) == "string" and uid ~= "" and generation and data.ProjectALifeCorpseOf == nil then
                local known = out[uid]
                if not known or generation > known.generation then out[uid] = { shell = z, generation = generation } end
            end
        end
    end
    return out
end

function ALife.clearMap()
    local M = ALife.mapMod()
    if not M or ALife.theirMapsShow() or M.rows == ALife.cleared then return end
    ALife.cleared = {}
    M.rows = ALife.cleared
end

function ALife.feedMap(player, now, reach, view)
    local M = ALife.mapMod()
    if not M or ALife.theirMapsShow() then return false end
    if not ALife.shellScan and now - (ALife.shellsAt or 0) >= SHELLS_MS then
        ALife.shellsAt = now
        local cell = getCell()
        local list = cell and cell:getZombieList()
        if list then ALife.shellScan = { list = list, i = 0, out = {} } else M.shells = {} end
    end
    local scan = ALife.shellScan
    if scan then
        local n = scan.list:size()
        local last = math.min(n, scan.i + math.max(SHELL_MIN, math.ceil(n / SHELL_SLICES))) - 1
        ALife.shellsRange(scan.list, scan.i, last, scan.out)
        scan.i = last + 1
        if scan.i >= n then M.shells = scan.out; ALife.shellScan = nil end
    end
    local remote = isClient()
    if now - (ALife.rowsAt or 0) < (remote and REMOTE_MS or LOCAL_MS) then return false end
    ALife.rowsAt = now
    local filter = ALife.filter(reach(view, player))
    if remote then
        sendClientCommand(player, M.MODULE or "ALifeNpcMap", "snapshot", filter)
    elseif type(M.collect) == "function" and type(M.readFilter) == "function" then
        M.rows = M.collect(player, M.readFilter(filter))
    end
    return true
end

return ALife
