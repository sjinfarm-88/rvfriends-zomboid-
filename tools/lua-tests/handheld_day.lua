local S = dofile("tools/lua-tests/handheld_screen.lua")
local G = S.G
local H = S.loadPDA()
local player = S.player

function S.answer(command, args)
    args.user = "Rex"
    G.fire("OnServerCommand", H.MODULE, command, args)
end

function S.lastSent(command)
    for i = #S.sent, 1, -1 do
        if S.sent[i].command == command then return S.sent[i].args end
    end
    return nil
end

local near = H.siteById["muldraugh-warehouse-1"]
S.near = near
player.x, player.y = near.x2 + 4, near.y2 + 4

S.haul = { id = 1, kind = "haul", goods = "groceries", unit = "Carton", units = 8, done = 0, loaded = 2, from = "muldraugh-warehouse-1", to = "rosewood-food-1", miles = 2.5,
    pay = 260, xp = 320, sender = "dispatch", state = "taken", by = "Rex", byName = "Rex", due = 40, hours = 58, condition = 92, minTrust = 10 }
S.jobs = {
    { id = 2, kind = "haul", goods = "gasoline", unit = "FreightDrum", units = 20, from = "west-fuel-1", to = "rosewood-garage-1", miles = 6.2, pay = 585, xp = 1045,
        sender = "fuel", state = "open", hours = 72, minTrust = 10, done = 0, condition = 100, perks = { "haul-c0" } },
    S.haul,
    { id = 3, kind = "wanted", want = "bandages", units = 12, to = "muldraugh-medical-1", pay = 85, xp = 185, sender = "relief", state = "open", hours = 72, done = 0 },
    { id = 4, kind = "clear", units = 20, to = "march-church-1", pay = 140, xp = 200, sender = "watch", state = "open", hours = 48, done = 0 },
    { id = 5, kind = "haul", goods = "machines", unit = "FreightPallet", units = 2, from = "muldraugh-warehouse-1", to = "riverside-hardware-1", miles = 5.8, pay = 425, xp = 585,
        sender = "wreckers", state = "open", hours = 28, minTrust = 65, rush = true, done = 0, condition = 100, perks = { "haul-c1" } },
    { id = 6, kind = "haul", goods = "produce", unit = "FreightSack", units = 8, from = "ekron-farm-1", to = "brandenburg-food-1", miles = 2.1, pay = 50, xp = 290, sender = "farmers",
        state = "open", hours = 32, minTrust = 10, lent = true, done = 0, condition = 100 },
    { id = 7, kind = "tow", vehicle = "Base.Van", units = 1, from = "west-diner-1", to = "west-garage-1", miles = 0.6, pay = 65, xp = 285, sender = "wreckers", state = "taken",
        by = "Dee", byName = "Dee", hours = 50, done = 0, perks = { "haul-c1" } },
    { id = 8, kind = "tow", vehicle = "Base.Van", units = 1, from = "rosewood-police-1", to = "west-garage-1", miles = 5.9, pay = 165, xp = 565, sender = "wreckers", state = "open", hours = 50, done = 0, minTrust = 5 },
}
S.garage = { vehicles = {
    { id = 11, script = "Base.PickUpTruck", x = player.x + 6, y = player.y, hour = 9, fuel = 62, engine = 81, tires = 38, brakes = 73, battery = 18, wheels = { 72, 81, 38, 55 } },
    { id = 12, script = "Base.StepVan", x = near.x1 - 900, y = near.y1 + 700, hour = -20, far = true },
    { id = 13, script = "Base.SmallCar", x = 100, y = 100, hour = -80, far = true, missing = true } }, base = { x = near.x1, y = near.y1 + 400 } }

function S.fullDay()
    S.sendState({ ranks = { ["haul-a1"] = 3, ["haul-a2"] = 3, ["haul-a3"] = 1, ["haul-b1"] = 1, ["haul-c1"] = 1, ["nomad-b1"] = 1, ["nomad-c1"] = 1 }, resetDays = 2 })
    G.fire("OnServerCommand", H.MODULE, "ranks", { user = "Rex", ranks = { ["nomad-c1"] = 1 }, picks = {} })
    S.answer("jobs", { jobs = S.jobs, trust = { dispatch = 72, wreckers = 55, relief = 20, farmers = 31, watch = 12, campus = 44, fuel = 90 }, cash = 1240, jobsDone = 14 })
    S.answer("places", { signs = { { id = 1, by = "Rex", text = "Coach parked here", x = near.x1 - 300, y = near.y1 + 200 }, { id = 2, by = "Dee", text = "", x = near.x1 + 500, y = near.y1 } },
        tips = { { site = "march-food-1", day = 0 } }, forecast = { { sky = "storm", low = 9, high = 16 }, { sky = "clear", low = 4, high = 12 } } })
    S.answer("garage", S.garage)
    S.goOnline(true)
    S.addPlayer("Dee", 220, -90)
    S.addPlayer("Marlowe the Long-Named", 900, 1400, true)
    for _, at in ipairs({ { 4, 6 }, { -7, 2 }, { 11, -3 }, { 9, 9 }, { -12, -13 }, { 2, -14 } }) do S.addZombie(at[1], at[2]) end
    S.wounds = { ForeArm_L = { cut = true, bleeding = true }, Hand_R = { scratch = true }, LowerLeg_L = { deep = true, bandaged = true, dirty = true }, UpperLeg_R = { fracture = 30 }, Head = { cut = true, bandaged = true } }
    S.carried = { ["Base.Bandage"] = 4, ["Base.RippedSheets"] = 7, ["Base.Pills"] = 1 }
    S.wear("Leather Jacket", 0.8, false, "Torso_Upper")
    S.wear("Baseball Cap", 0.6, false, "Head")
    S.wear("Denim Shirt", 0.45, false, "Torso_Upper")
    S.wear("Blue Jeans", 0.7, false, "Groin")
    S.wear("Leather Gloves", 0.9, false, "Hand")
    S.wear("Work Boots", 0.55, false, "Foot")
    S.wear("Padded Knee Pads (Left)", 0.2, false, "LowerLeg_L")
    S.wear("Hidden Layer", 1, true)
    for i, text in ipairs({ "Fresh produce done. You earned $180.", "Dee took the recovery at the diner in West Point.", "New level: 20. One more point for the tree.", "A sign was put up near Muldraugh." }) do H.State.log[i], H.State.logTimes[i] = text, ({ "2:01 PM", "1:46 PM", "12:20 PM", "9:05 AM" })[i] end
end

function S.wearEverything()
    S.worn = {}
    for _, thing in ipairs({ { "White Motorcycle Helmet", 1, "Head" }, { "[Mythic] Eclipse Earring", 1, nil, "base:ears" }, { "Balaclava", 0.9, "Head" }, { "[Mythic] Eternal Grove Earring", 1, nil, "base:eartop" },
        { "Military Neck Guard Vanguard", 0.8, "Neck" }, { "Dog Tags", 1, nil, "base:necklace" }, { "Military Ballistic Vest Vanguard (Black)", 0.35, "Torso_Upper" }, { "Long Sleeve Shirt", 0.7, "Torso_Upper" },
        { "Military Holster Defender", 1, nil, "base:shoulderholster" }, { "Military Pauldrons Vanguard Left", 1, nil, "base:shoulderpadleft" }, { "Military Pauldrons Vanguard Right", 1, nil, "base:shoulderpadright" },
        { "Utility Belt", 1, nil, "base:beltextra" }, { "Military Elbow Pads Vanguard", 1, "ForeArm" }, { "[Mythic] Chronos Watch", 1, nil, "base:leftwrist" }, { "Jeans", 0.6, "Groin" }, { "Boxer Shorts", 1, "Groin" },
        { "Military Grips Gloves (Black)", 0.5, "Hand" }, { "[Mythic] Midas Signet", 1, nil, "base:left_middlefinger" }, { "[Mythic] Bloodthirst Signet", 1, nil, "base:left_ringfinger" },
        { "[Mythic] Executioner's Band", 1, nil, "base:right_ringfinger" }, { "Military Thigh Guards Vanguard", 1, "UpperLeg_L" }, { "Military Thigh Guard Right", 1, "UpperLeg_R" }, { "Military Shin Guards Vanguard", 0.15, "LowerLeg_L" },
        { "Shin Guard Right", 1, "LowerLeg_R" }, { "Long Socks", 1, "Foot" }, { "Military Boots", 0.8, "Foot" }, { "[Mythic] Anklet of the Wanderer", 1, "Foot_R" } }) do S.wear(thing[1], thing[2], false, thing[3], thing[4]) end
end

return S
