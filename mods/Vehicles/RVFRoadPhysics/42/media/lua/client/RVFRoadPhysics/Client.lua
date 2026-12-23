require "RVFRoadPhysics/Figures"

local R = RVFRoadPhysics

-- The first three presets of the driving help, as shown on the design page: Steady saves you from most mistakes.
local HELP = { 0.7, 0.35, 0 }

--- Java calls this when a vehicle that this machine moves was hit
function R.crashed(vehicle, report)
    report.vehicle = vehicle:getId()
    sendClientCommand(getPlayer(), "RVFRoadPhysics", "crash", report)
end

--- Java asks once a second: RVF Roadworthy's slip of the gearbox (0 to 1) and the speed a car is held to (crawls, km/h)
function R.wear(vehicle)
    return RVFRoadworthy and RVFRoadworthy.driving and RVFRoadworthy.driving(vehicle) or nil
end

local function readOptions()
    local options = PZAPI and PZAPI.ModOptions and PZAPI.ModOptions:getOptions("RVFRoadPhysics")
    local help = options and options:getOption("help")
    if RVFRoadPhysics_setHelp then RVFRoadPhysics_setHelp(HELP[help and help:getValue() or 1] or HELP[1]) end
end

if PZAPI and PZAPI.ModOptions then
    local options = PZAPI.ModOptions:create("RVFRoadPhysics", "RVF Road Physics")
    local help = options:addComboBox("help", "Driving help (how much a steady driver behind the keys saves you from skids)")
    for i, name in ipairs({ "Steady (recommended)", "Light", "Off, the keys do exactly what they say" }) do help:addItem(name, i == 1) end
    options.apply = readOptions
    Events.OnMainMenuEnter.Add(readOptions)
end

local MOST_TICKS = 300

local function start()
    if not RVFRoadPhysics_switch then return false end
    readOptions()
    local vars = SandboxVars.RVFRoadPhysics or {}
    RVFRoadPhysics_switch(vars.Driving ~= false, vars.Crashes ~= false)
    return true
end

--- After joining a server the Java part gives Lua its functions a moment later
local function startSoon()
    if start() then return end
    local ticks = 0
    local function again()
        ticks = ticks + 1
        local started = start()
        if not started and ticks < MOST_TICKS then return end
        Events.OnTick.Remove(again)
        if not started then
            print("[RVFRoadPhysics] the Java part is not loaded, so cars drive and crash as in the unmodded game. Approve RVFRoadPhysics in ZombieBuddy.")
        end
    end
    Events.OnTick.Add(again)
end

Events.OnGameStart.Add(startSoon)
