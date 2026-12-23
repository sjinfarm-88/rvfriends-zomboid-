if isClient() then return end

require "RVFUI/Thermal"

local Thermal = RVFUI.Thermal
local lastAsked = {}

local function onClientCommand(module, command, player, args)
    if module ~= Thermal.MODULE or command ~= Thermal.COMMAND or not player then return end
    local key = player:getOnlineID()
    local now = getTimestampMs()
    if lastAsked[key] and now - lastAsked[key] < Thermal.MIN_GAP_MS then return end
    lastAsked[key] = now
    local thermos = player:getBodyDamage():getThermoregulator()
    if thermos then sendServerCommand(player, Thermal.MODULE, Thermal.COMMAND, Thermal.sample(thermos)) end
end

Events.OnClientCommand.Add(onClientCommand)
