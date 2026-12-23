require "RVFRoadworthy_Client"

-- Tells the driver what a mechanic would hear when the starter only clicks
local R = RVFRoadworthy
local heard = {}

local function tick()
    local player = getSpecificPlayer(0)
    local vehicle = player and player:getVehicle()
    local snap = vehicle and vehicle:isDriver(player) and R.Client.of(vehicle)
    if not snap then return end
    local id, clicks = vehicle:getId(), snap.clicks or 0
    if heard[id] and clicks > heard[id] then HaloTextHelper.addBadText(player, getText("IGUI_RVFRoadworthy_Clicks")) end
    heard[id] = clicks
end

Events.OnTick.Add(tick)
