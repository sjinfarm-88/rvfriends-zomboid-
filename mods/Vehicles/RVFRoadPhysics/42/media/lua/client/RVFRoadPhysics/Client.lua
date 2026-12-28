require "RVFRoadPhysics/Figures"
require "RVFRoadPhysics/RVFCrash"

local R = RVFRoadPhysics

local HELP = { 0.7, 0.35, 0 }

local function whoMoves(vehicle)
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and RVFCrash.isMovedBy(vehicle, player) then return player end
    end
    return getPlayer()
end

function R.crashed(vehicle, report)
    report.vehicle = vehicle:getId()
    sendClientCommand(whoMoves(vehicle), "RVFRoadPhysics", "crash", report)
end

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

--- Forced by the game: joining a server starts its Lua anew, and our Java functions come a moment later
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

local function showText(module, command, args)
    if module ~= "RVFRoadPhysics" or command ~= "text" then return end
    local person = getPlayerByOnlineID(args.to)
    if person then HaloTextHelper.addText(person, args.text) end
end

Events.OnGameStart.Add(startSoon)
Events.OnServerCommand.Add(showText)
