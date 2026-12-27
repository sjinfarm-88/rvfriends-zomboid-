local Catalog = {}

Catalog.kinds = {
    pistol = { life = 20000, jamBase = 1 / 2000, cleanMinutes = 15 },
    revolver = { life = 30000, jamBase = 0, cleanMinutes = 15 },
    rifle = { life = 15000, jamBase = 1 / 1500, cleanMinutes = 30 },
    manualrifle = { life = 15000, jamBase = 0, cleanMinutes = 20 },
    smg = { life = 15000, jamBase = 1 / 1500, cleanMinutes = 25 },
    machinegun = { life = 25000, jamBase = 1 / 3000, cleanMinutes = 40 },
    shotgun = { life = 30000, jamBase = 0, cleanMinutes = 20 },
    launcher = { life = 10000, jamBase = 0, cleanMinutes = 20 },
    blackpowder = { life = 5000, jamBase = 0, cleanMinutes = 40 },
}

Catalog.guns = {
    ["Base.Pistol"] = { name = "M9", kind = "pistol", life = 25000, jamBase = 1 / 5000, manual = "RVFGuns_Manual_M9" },
    ["Base.Pistol2"] = { name = "M1911A1", kind = "pistol" },
    ["Base.Pistol3"] = { name = "Desert Eagle", kind = "pistol" },
    ["Base.Revolver"] = { name = "Model 19", kind = "revolver" },
    ["Base.Revolver_Long"] = { name = "Model 29", kind = "revolver" },
    ["Base.Revolver_Short"] = { name = "Model 36", kind = "revolver" },
    ["Base.AssaultRifle"] = { name = "M16A2", kind = "rifle", jamBase = 1 / 1000, burst = 3, manual = "RVFGuns_Manual_M16A2" },
    ["Base.AssaultRifle2"] = { name = "M14", kind = "rifle" },
    ["Base.Shotgun"] = { name = "Model 870", kind = "shotgun", action = "pump" },
    ["Base.ShotgunSawnoff"] = { name = "Model 870", kind = "shotgun", action = "pump" },
    ["Base.JS14_Rifle"] = { name = "Mini-14", kind = "rifle" },
    ["Base.VarmintRifle"] = { name = "Model 700 Varmint", kind = "manualrifle", action = "bolt" },
    ["Base.HuntingRifle"] = { name = "Model 788", kind = "manualrifle", action = "bolt", usedToHaveNoMagazine = true },
    ["Base.TrapperCarbine"] = { name = "Camp Carbine", kind = "rifle" },
    ["Base.MSR7T_Rifle"] = { name = "M24", kind = "manualrifle", action = "bolt" },
    ["Base.JS3T_Shotgun"] = { name = "Model 870 Police", kind = "shotgun", action = "pump" },
    ["Base.L94_Rifle"] = { name = "Model 94", kind = "manualrifle", action = "lever" },
    ["Base.L92_Carbine"] = { name = "Rossi 92", kind = "manualrifle", action = "lever" },
    ["Base.DoubleBarrelShotgun"] = { name = "Stevens 311A", kind = "shotgun", action = "break" },
    ["Base.DoubleBarrelShotgunSawnoff"] = { name = "Stevens 311A", kind = "shotgun", action = "break" },
    ["RVFGuns.M10"] = { name = "Model 10", kind = "revolver" },
    ["RVFGuns.G17"] = { name = "Glock 17", kind = "pistol", life = 30000, jamBase = 1 / 5000 },
    ["RVFGuns.G22"] = { name = "Glock 22", kind = "pistol", life = 30000, jamBase = 1 / 5000 },
    ["RVFGuns.G21"] = { name = "Glock 21", kind = "pistol", life = 30000, jamBase = 1 / 5000 },
    ["RVFGuns.PPK"] = { name = "Walther PPK", kind = "pistol" },
    ["RVFGuns.MK2"] = { name = "Ruger Mark II", kind = "pistol", life = 30000, jamBase = 1 / 300 },
    ["RVFGuns.P226"] = { name = "SIG P226", kind = "pistol", life = 25000, jamBase = 1 / 5000 },
    ["RVFGuns.P89"] = { name = "Ruger P89", kind = "pistol", life = 25000 },
    ["RVFGuns.M500"] = { name = "Mossberg 500", kind = "shotgun", action = "pump" },
    ["RVFGuns.SAA"] = { name = "Colt Single Action Army", kind = "revolver" },
    ["RVFGuns.SINGLE6"] = { name = "Ruger Single-Six", kind = "revolver" },
    ["RVFGuns.AR15"] = { name = "Colt AR-15", kind = "rifle" },
    ["RVFGuns.W1887"] = { name = "Winchester 1887", kind = "shotgun", action = "lever" },
    ["RVFGuns.SP101"] = { name = "Ruger SP101", kind = "revolver" },
    ["RVFGuns.M60R"] = { name = "Marlin Model 60", kind = "rifle", holdsOpen = true, jamBase = 1 / 300 },
    ["RVFGuns.M336"] = { name = "Marlin 336", kind = "manualrifle", action = "lever" },
    ["RVFGuns.M1895"] = { name = "Marlin 1895", kind = "manualrifle", action = "lever" },
    ["RVFGuns.R1022"] = { name = "Ruger 10/22", kind = "rifle", holdsOpen = false, jamBase = 1 / 300 },
    ["RVFGuns.SKS"] = { name = "Norinco SKS", kind = "rifle", holdsOpen = true, loadsOpen = true },
    ["RVFGuns.M1CARB"] = { name = "M1 Carbine", kind = "rifle", holdsOpen = false },
    ["RVFGuns.PUMP20"] = { name = "Remington 870 Youth", kind = "shotgun", action = "pump" },
    ["RVFGuns.M16A1"] = { name = "M16A1", kind = "rifle", jamBase = 1 / 1000 },
    ["RVFGuns.W1873"] = { name = "Uberti 1873", kind = "manualrifle", action = "lever" },
    ["RVFGuns.OU12"] = { name = "Browning Citori", kind = "shotgun", action = "break" },
    ["RVFGuns.M5906"] = { name = "S&W Model 5906", kind = "pistol", life = 25000 },
    ["RVFGuns.M1076"] = { name = "S&W Model 1076", kind = "pistol", life = 25000 },
    ["RVFGuns.XM177"] = { name = "XM177E2", kind = "rifle", jamBase = 1 / 1000 },
    ["RVFGuns.CAR15"] = { name = "Colt 653", kind = "rifle", jamBase = 1 / 1000 },
    ["RVFGuns.M4"] = { name = "XM4", kind = "rifle", jamBase = 1 / 1000, burst = 3 },
    ["RVFGuns.M16A3"] = { name = "M16A3", kind = "rifle", jamBase = 1 / 1000 },
    ["RVFGuns.M11"] = { name = "M11", kind = "pistol", life = 25000, jamBase = 1 / 5000 },
    ["RVFGuns.M1GAR"] = { name = "M1 Garand", kind = "rifle", holdsOpen = true, clipJumpsOut = true },
    ["RVFGuns.M1903"] = { name = "M1903", kind = "manualrifle", action = "bolt" },
    ["RVFGuns.BAR"] = { name = "M1918A2 BAR", kind = "machinegun", openBolt = true },
    ["RVFGuns.M1A1T"] = { name = "M1A1 Thompson", kind = "smg", openBolt = true },
    ["RVFGuns.M249"] = { name = "M249", kind = "machinegun", openBolt = true },
    ["RVFGuns.M60"] = { name = "M60", kind = "machinegun", openBolt = true },
    ["RVFGuns.M3A1"] = { name = "M3A1", kind = "smg", openBolt = true },
    ["RVFGuns.M10SMG"] = { name = "MAC-10", kind = "smg", openBolt = true },
    ["RVFGuns.MP5A3"] = { name = "H&K MP5A3", kind = "smg", holdsOpen = false },
    ["RVFGuns.MP5SD"] = { name = "H&K MP5SD", kind = "smg", holdsOpen = false },
    ["RVFGuns.MP5K"] = { name = "H&K MP5K", kind = "smg", holdsOpen = false },
    ["RVFGuns.M1897"] = { name = "Winchester 1897", kind = "shotgun", action = "pump" },
    ["RVFGuns.M79"] = { name = "M79", kind = "launcher", action = "break", throws = "RVFGuns.Shell_40mm_HE" },
    ["RVFGuns.HP35"] = { name = "Browning Hi-Power", kind = "pistol" },
    ["RVFGuns.PYTHON"] = { name = "Colt Python", kind = "revolver" },
    ["RVFGuns.P25"] = { name = "Raven MP-25", kind = "pistol", life = 1500, jamBase = 1 / 150, holdsOpen = false },
    ["RVFGuns.P380"] = { name = "Davis P-380", kind = "pistol", life = 1000, jamBase = 1 / 100, holdsOpen = false },
    ["RVFGuns.MAK90"] = { name = "Norinco MAK-90", kind = "rifle", jamBase = 1 / 5000, holdsOpen = false },
    ["RVFGuns.SINGLE"] = { name = "H&R Topper 158", kind = "shotgun", action = "break", showsHammer = true },
    ["RVFGuns.M70"] = { name = "Winchester Model 70", kind = "manualrifle", action = "bolt" },
    ["RVFGuns.M635"] = { name = "Colt Model 635", kind = "smg" },
    ["RVFGuns.M2HB"] = { name = "M2HB", kind = "machinegun" },
    ["RVFGuns.SR25"] = { name = "Knight's SR-25", kind = "rifle", foldsSights = true },
    ["RVFGuns.M72"] = { name = "M72 LAW", kind = "launcher", throws = "RVFGuns.Rocket_66mm", armsAfter = 10, singleUse = true },
    ["RVFGuns.UZI"] = { name = "IMI Uzi", kind = "smg", openBolt = true },
    ["RVFGuns.MINIUZI"] = { name = "IMI Mini Uzi", kind = "smg", openBolt = true },
    ["RVFGuns.MICROUZI"] = { name = "IMI Micro Uzi", kind = "smg", openBolt = true },
    ["RVFGuns.AC556"] = { name = "Ruger AC-556", kind = "rifle" },
    ["RVFGuns.AKM"] = { name = "AKM", kind = "rifle", jamBase = 1 / 5000, holdsOpen = false },
    ["RVFGuns.AK74"] = { name = "AK-74", kind = "rifle", jamBase = 1 / 5000, holdsOpen = false },
    ["RVFGuns.AKS74U"] = { name = "AKS-74U", kind = "rifle", jamBase = 1 / 5000, holdsOpen = false },
    ["RVFGuns.DE50"] = { name = "Desert Eagle .50", kind = "pistol" },
}

local function withKindDefaults(gun)
    local kind = Catalog.kinds[gun.kind]
    for _, key in ipairs({ "life", "jamBase", "cleanMinutes" }) do
        if gun[key] == nil then gun[key] = kind[key] end
    end
    return gun
end

for _, gun in pairs(Catalog.guns) do withKindDefaults(gun) end

function Catalog.of(fullType)
    return Catalog.guns[fullType]
end

return Catalog
