local Guns = {}

Guns.NATIVE_MODULES = {
    MarzGuns = true, GunsOfTien = true, GunsOfTienPost93 = true,
    Gunsmithing = true, HeavyOrdnance = true, BobrMinigun = true,
}

Guns.FIRE_RATE_TWINS = {
    ["Base.AssaultRifle"] = "MarzGuns.M16A1",
    ["ServiceRifle.ServiceRifle"] = "MarzGuns.M16A1",
    ["Base.PALServiceRifle"] = "MarzGuns.M16A1",
    ["Base.JS5_SMG"] = "MarzGuns.MP5",
    ["Base.ALifeM60"] = "MarzGuns.M60",
    ["Base.PRPGE_MythicInferno"] = "MarzGuns.M16A1",
    ["Base.PRPGE_MythicPhantom"] = "MarzGuns.M92FS",
    ["Base.PRPGE_MythicDragonbreath"] = "MarzGuns.REMINGTON_870",
    ["Base.PRPGE_MythicEclipseRifle"] = "MarzGuns.REMINGTON_700",
    ["RPGSkillTree.Revolver_Legendary"] = "MarzGuns.DETECTIVE_38",
    ["Gunsmithing.Marlin1898"] = "MarzGuns.REMINGTON_870",
    ["Gunsmithing.SchofieldCartridge"] = "MarzGuns.COLT_SINGLE",
    ["Gunsmithing.ColtWalker_Cartridge"] = "MarzGuns.COLT_SINGLE",
}

Guns.RELOAD_TWINS = {
    ["MarzGuns.MAC10"] = "MarzGuns.TEC9",
    ["Base.GFF_9mmPistol"] = "MarzGuns.HIPOWER",
    ["Base.GFF_10mmPistol"] = "MarzGuns.M1911",
    ["Base.GFF_6520"] = "MarzGuns.M1911",
    ["Base.GFF_127Pistol"] = "MarzGuns.DEAGLE",
}

Guns.NPC_POOLS = {
    ["Base.PALServiceRifle"] = { sameAs = "Base.AssaultRifle" },
    ["Base.JS5_SMG"] = { guns = { "MarzGuns.MP5", "MarzGuns.MP5A2", "MarzGuns.MP5K" } },
}

Guns.KITS = {
    {
        spawners = { "World_Army_Rifle_Spawner", "Zombie_Police_Rifle_Spawner" },
        guns = { "ServiceRifle.ServiceRifle" },
        with = { { "MarzGuns.556x45Magazine30_STANAG", 2, 4 }, { "MarzGuns.556x45_Box", 1, 3 } },
    },
    {
        spawners = { "World_Army_Heavy_Spawner" },
        guns = { "BobrMinigun.Minigun" },
        with = { { "MarzGuns.556x45_Box", 2, 5 } },
    },
    {
        spawners = { "World_Oldies_Spawner" },
        guns = { "Gunsmithing.Musket1770", "Gunsmithing.DoubleBarrelFlintlockShotgun" },
        with = { { "Gunsmithing.PaperCartridge_Ball", 6, 12 } },
    },
    {
        spawners = { "World_Oldies_Spawner" },
        guns = { "Gunsmithing.KentuckyRifle", "Gunsmithing.Musket1855", "Gunsmithing.SharpsRiflePercussion" },
        with = { { "Gunsmithing.PaperCartridge_Bullet", 6, 12 }, { "Gunsmithing.CapsPackage", 1, 1 } },
    },
    {
        spawners = { "World_Oldies_Spawner" },
        guns = { "Gunsmithing.Marlin1898" },
        with = { { "MarzGuns.12Gauge_Box_Buckshot", 1, 3 } },
    },
    {
        spawners = { "Zombie_Cowboy_Rifles_Spawner" },
        guns = { "Gunsmithing.1875Gun", "Gunsmithing.SharpsRifle" },
        with = { { "Gunsmithing.HandmadeCartridge", 6, 12 } },
    },
    {
        spawners = { "Zombie_Cowboy_Revolver_Spawner" },
        guns = { "Gunsmithing.ColtWalker_Cartridge", "Gunsmithing.SchofieldCartridge" },
        with = { { "Gunsmithing.PistolCartridge", 6, 12 } },
    },
    {
        spawners = { "Zombie_Cowboy_Revolver_Spawner" },
        guns = { "Gunsmithing.ColtWalker_Percussion", "Gunsmithing.LeMat", "Gunsmithing.RemingtonArmy_Percussion" },
        with = { { "Gunsmithing.RoundBall_44", 6, 12 }, { "Gunsmithing.PaperCartridge", 6, 12 }, { "Gunsmithing.CapsPackage", 1, 1 } },
    },
}

Guns.RAILS = {
    ["Base.GFF_10mmSMG"] = { models = { "Base.10mmSMG", "Base.10mmSMGNoMag" }, y = 0.0844, z = 0.0741 },
    ["Base.GFF_AK112"] = { models = { "Base.AK112", "Base.AK112NoMag" }, y = 0.0721, z = 0.0630 },
    ["Base.GFF_AutomaticRifle"] = { models = { "Base.AutomaticRifle", "Base.AutomaticRifleNoMag" }, y = 0.1000, z = 0.0592 },
    ["Base.GFF_BrushRifle"] = { models = { "Base.BrushRifle" }, y = 0.0950, z = 0.0428 },
    ["Base.GFF_CAR"] = { models = { "Base.CAR", "Base.CARNoMag" }, y = 0.1300, z = 0.0581 },
    ["Base.GFF_CaravanShotgun"] = { models = { "Base.CaravanShotgun" }, y = 0.1433, z = 0.0459 },
    ["Base.GFF_CombatShotgun"] = { models = { "Base.CombatShotgun", "Base.CombatShotgunNoMag" }, y = 0.1329, z = 0.0512 },
    ["Base.GFF_FNFAL"] = { models = { "Base.FAL", "Base.FALNoMag" }, y = 0.0780, z = 0.0569 },
    ["Base.GFF_Greasegun"] = { models = { "Base.Greasegun", "Base.GreasegunNoMag" }, y = 0.0451, z = 0.0549 },
    ["Base.GFF_LMG"] = { models = { "Base.LMG", "Base.LMGNoMag" }, y = 0.0880, z = 0.0693 },
    ["Base.GFF_LeverActionShotgun"] = { models = { "Base.LeverActionShotgun" }, y = 0.1112, z = 0.0465 },
    ["Base.GFF_R91"] = { models = { "Base.R91", "Base.R91NoMag" }, y = 0.0528, z = 0.0572 },
    ["Base.GFF_RiotShotgun"] = { models = { "Base.RiotShotgun", "Base.RiotShotgunNoMag" }, y = 0.1754, z = 0.0542 },
    ["Base.GFF_ServiceRifle"] = { models = { "Base.ServiceRifle", "Base.ServiceRifleNoMag" }, y = 0.0750, z = 0.0758 },
    ["Base.GFF_SingleShotgun"] = { models = { "Base.SingleShotgun" }, y = 0.1703, z = 0.0474 },
    ["Base.GFF_Sten"] = { models = { "Base.Sten", "Base.StenNoMag" }, y = 0.0750, z = 0.0491 },
    ["Base.GFF_Thompson"] = { models = { "Base.Thompson", "Base.ThompsonNoMag" }, y = 0.0350, z = 0.0444 },
    ["Base.GFF_UZI"] = { models = { "Base.UZI", "Base.UZINoMag" }, y = 0.0750, z = 0.0503 },
    ["Base.GFF_W700"] = { models = { "Base.W700" }, y = 0.1449, z = 0.0553 },
    ["Base.PRPGE_MythicInferno"] = { models = { "Base.PRPGE_MythicInferno" }, y = 0.0550, z = 0.0595 },
    ["Base.PRPGE_MythicDragonbreath"] = { models = { "Base.PRPGE_MythicDragonbreath" }, y = 0.0860, z = 0.0363 },
    ["Base.PRPGE_MythicEclipseRifle"] = { models = { "Base.PRPGE_MythicEclipseRifle" }, y = 0.0880, z = 0.0385 },
    ["ServiceRifle.ServiceRifle"] = { models = { "ServiceRifle.ServiceRifleModel" }, y = 0.0550, z = 0.0595 },
}

Guns.RAIL_OPTICS = {
    "MarzGuns.ReflexS2_Sight", "MarzGuns.Kobra_Sight", "MarzGuns.OKP3_Sight", "MarzGuns.JS14_Sight",
    "MarzGuns.EXPS3_Sight", "MarzGuns.EXPS1_Sight", "MarzGuns.Aimpoint_Sight",
    "MarzGuns.LR4X_Scope", "MarzGuns.TA28_Scope", "MarzGuns.ElcanX2_Scope",
    "MarzGuns.TR06X_Scope", "MarzGuns.PSO1_Scope", "MarzGuns.LR10X_Scope", "MarzGuns.LRX12X_Scope",
}

Guns.MUZZLES = {
    ["Base.GFF_AK112"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.4445, 0.0352 }, models = { "Base.AK112", "Base.AK112NoMag" } },
    ["Base.GFF_R91"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.4176, 0.0330 }, models = { "Base.R91", "Base.R91NoMag" } },
    ["Base.GFF_DKS501"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.6889, 0.0453 }, models = { "Base.DKS501" } },
    ["Base.GFF_XL70E3"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.4430, 0.0230 }, models = { "Base.XL70E3", "Base.XL70E3NoMag" } },
    ["Base.GFF_CAR"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.4061, 0.0182 }, models = { "Base.CAR", "Base.CARNoMag" } },
    ["Base.GFF_ServiceRifle"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.4873, 0.0323 }, models = { "Base.ServiceRifle", "Base.ServiceRifleNoMag" } },
    ["Base.GFF_556Pistol"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.1945, -0.0221 }, models = { "Base.556Pistol" } },
    ["Base.GFF_LMG"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "GunsOfTien.M249", canon = { 0.0000, 0.4894, 0.0542 }, models = { "Base.LMG", "Base.LMGNoMag" }, noCans = true },
    ["Base.GFF_SniperRifle"] = { mount = "GunsOfTienPost93.SCARH_Muzzle_Mount_Device", twin = "MarzGuns.FAL", canon = { 0.0000, 0.5430, 0.0295 }, models = { "Base.SniperRifle", "Base.SniperRifleNoMag" } },
    ["Base.GFF_FNFAL"] = { mount = "GunsOfTienPost93.SCARH_Muzzle_Mount_Device", twin = "MarzGuns.FAL", canon = { 0.0000, 0.5727, 0.0356 }, models = { "Base.FAL", "Base.FALNoMag" } },
    ["Base.GFF_W700"] = { mount = "GunsOfTienPost93.SCARH_Muzzle_Mount_Device", twin = "MarzGuns.FAL", canon = { 0.0000, 0.5541, 0.0461 }, models = { "Base.W700" } },
    ["Base.GFF_AutomaticRifle"] = { mount = "GunsOfTienPost93.SCARH_Muzzle_Mount_Device", twin = "MarzGuns.FAL", canon = { 0.0000, 0.6383, 0.0410 }, models = { "Base.AutomaticRifle", "Base.AutomaticRifleNoMag" } },
    ["Base.GFF_Greasegun"] = { mount = "GunsOfTien.SMG9_Muzzle_Mount_Device", twin = "GunsOfTien.UZI", canon = { 0.0000, 0.2212, 0.0382 }, models = { "Base.Greasegun", "Base.GreasegunNoMag" } },
    ["Base.GFF_UZI"] = { mount = "GunsOfTien.SMG9_Muzzle_Mount_Device", twin = "GunsOfTien.UZI", canon = { 0.0000, 0.3764, 0.0266 }, models = { "Base.UZI", "Base.UZINoMag" } },
    ["Base.GFF_Sten"] = { mount = "GunsOfTien.SMG9_Muzzle_Mount_Device", twin = "GunsOfTien.UZI", canon = { 0.0000, 0.3093, 0.0387 }, models = { "Base.Sten", "Base.StenNoMag" } },
    ["Base.GFF_MauserPistol"] = { mount = "MarzGuns.Pistol_Muzzle_Mount_Device", twin = "MarzGuns.M92FS", canon = { 0.0000, 0.1846, -0.0320 }, models = { "Base.MauserPistol" } },
    ["Base.GFF_9mmPistol"] = { mount = "MarzGuns.Pistol_Muzzle_Mount_Device", twin = "MarzGuns.M92FS", canon = { 0.0000, 0.1544, -0.0291 }, models = { "Base.9mmPistol" } },
    ["Base.GFF_Thompson"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.THOMPSON", canon = { 0.0000, 0.3204, 0.0350 }, models = { "Base.Thompson", "Base.ThompsonNoMag" } },
    ["Base.GFF_10mmSMG"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.MAC10", canon = { 0.0000, 0.2246, 0.0561 }, models = { "Base.10mmSMG", "Base.10mmSMGNoMag" } },
    ["Base.GFF_10mmPistol"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.M1911", canon = { 0.0000, 0.1543, -0.0186 }, models = { "Base.10mmPistol" } },
    ["Base.GFF_6520"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.M1911", canon = { 0.0000, 0.1863, -0.0335 }, models = { "Base.6520" } },
    ["Base.GFF_127Pistol"] = { mount = "MarzGuns.45_Muzzle_Mount_Device", twin = "MarzGuns.M1911", canon = { 0.0000, 0.1683, -0.0383 }, models = { "Base.127Pistol" } },
    ["Base.GFF_CombatShotgun"] = { mount = "GunsOfTien.12G_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_870", canon = { 0.0000, 0.4101, 0.0331 }, models = { "Base.CombatShotgun", "Base.CombatShotgunNoMag" } },
    ["Base.GFF_RiotShotgun"] = { mount = "GunsOfTien.12G_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_870", canon = { 0.0000, 0.4158, 0.0431 }, models = { "Base.RiotShotgun", "Base.RiotShotgunNoMag" } },
    ["Base.GFF_LeverActionShotgun"] = { mount = "GunsOfTien.12G_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_870", canon = { 0.0000, 0.3639, 0.0369 }, models = { "Base.LeverActionShotgun" } },
    ["Base.GFF_CaravanShotgun"] = { mount = "GunsOfTien.12G_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_870", canon = { 0.0000, 0.4239, 0.0290 }, models = { "Base.CaravanShotgun" } },
    ["Base.GFF_SingleShotgun"] = { mount = "GunsOfTien.12G_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_870", canon = { 0.0000, 0.5612, 0.0357 }, models = { "Base.SingleShotgun" } },
    ["Base.GFF_BrushRifle"] = { mount = "GunsOfTien.4570_Muzzle_Mount_Device", twin = "MarzGuns.M1895", canon = { 0.0000, 0.4819, 0.0353 }, models = { "Base.BrushRifle" } },
    ["Base.GFF_HuntingRevolver"] = { mount = "GunsOfTien.4570_Muzzle_Mount_Device", twin = "MarzGuns.M1895", canon = { 0.0000, 0.2711, -0.0361 }, models = { "Base.HuntingRevolver" }, noCans = true },
    ["Base.GFF_SAA"] = { mount = "GunsOfTien.44_Muzzle_Mount_Device", twin = "MarzGuns.SW629", canon = { 0.0000, 0.2251, -0.0338 }, models = { "Base.SAA" }, noCans = true },
    ["Base.GFF_PoliceRevolver"] = { mount = "GunsOfTien.357_Muzzle_Mount_Device", twin = "MarzGuns.PYTHON", canon = { 0.0000, 0.1539, -0.0299 }, models = { "Base.PoliceRevolver" }, noCans = true },
    ["ServiceRifle.ServiceRifle"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.3997, 0.0237 }, models = { "ServiceRifle.ServiceRifleModel" } },
    ["Base.PRPGE_MythicInferno"] = { mount = "MarzGuns.AR_Muzzle_Mount_Device", twin = "MarzGuns.M16A2", canon = { 0.0000, 0.3997, 0.0237 }, models = { "Base.PRPGE_MythicInferno" } },
    ["Base.PRPGE_MythicPhantom"] = { mount = "MarzGuns.Pistol_Muzzle_Mount_Device", twin = "MarzGuns.M92FS", canon = { 0.0000, 0.1442, -0.0279 }, models = { "Base.PRPGE_MythicPhantom" } },
    ["Base.PRPGE_MythicDragonbreath"] = { mount = "GunsOfTien.12G_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_870", canon = { 0.0000, 0.4462, 0.0262 }, models = { "Base.PRPGE_MythicDragonbreath" } },
    ["Base.PRPGE_MythicEclipseRifle"] = { mount = "GunsOfTienPost93.SCARH_Muzzle_Mount_Device", twin = "MarzGuns.REMINGTON_700", canon = { 0.0000, 0.4966, 0.0308 }, models = { "Base.PRPGE_MythicEclipseRifle" } },
}

local NINE_CANS = { "GunsOfTien.Mk9_Suppressor", "MarzGuns.M&P_Suppressor", "MarzGuns.Shh9_Suppressor" }
Guns.MOUNT_PARTS = {
    ["MarzGuns.AR_Muzzle_Mount_Device"] = { "MarzGuns.LR2_Compensator", "MarzGuns.LX_Flashhider", "MarzGuns.Trix42_Muzzlebreak", "MarzGuns.MKI_Suppressor", "MarzGuns.NDR_Suppressor" },
    ["MarzGuns.45_Muzzle_Mount_Device"] = { "MarzGuns.P45_Suppressor" },
    ["MarzGuns.Pistol_Muzzle_Mount_Device"] = NINE_CANS,
    ["GunsOfTien.SMG9_Muzzle_Mount_Device"] = NINE_CANS,
}
Guns.CANS = { ["MarzGuns.MKI_Suppressor"] = true, ["MarzGuns.NDR_Suppressor"] = true, ["MarzGuns.P45_Suppressor"] = true,
    ["GunsOfTien.Mk9_Suppressor"] = true, ["MarzGuns.M&P_Suppressor"] = true, ["MarzGuns.Shh9_Suppressor"] = true }
Guns.MUZZLE_MODS = { ["Base.GFF_"] = "goldsfalloutfirearms", ["ServiceRifle."] = "VanillaFriendlyServiceRifle", ["Base.PRPGE_"] = "ProjectRPGExpanded" }
Guns.MOUNT_MODELS = {
    ["MarzGuns.AR_Muzzle_Mount_Device"] = "MarzGuns.Muzzle_Mount_Device",
    ["MarzGuns.45_Muzzle_Mount_Device"] = "MarzGuns.Muzzle_Mount_Device",
    ["MarzGuns.Pistol_Muzzle_Mount_Device"] = "MarzGuns.Muzzle_Mount_Device",
    ["GunsOfTien.SMG9_Muzzle_Mount_Device"] = "GunsOfTien.SMG9_Muzzle_Mount_Device",
    ["GunsOfTienPost93.SCARH_Muzzle_Mount_Device"] = "GunsOfTienPost93.SCARH_Muzzle_Mount_Device",
}

Guns.SIDE_RAILS = {
    ["Base.GFF_AK112"] = { rail_down = { 0.0000, 0.2275, 0.0187 }, foregrip = { 0.0000, 0.2200, 0.0179 }, bipod = { 0.0000, 0.2585, 0.0137 }, rail_left = { 0.0162, 0.2275, 0.0372 }, light_left = { 0.0230, 0.2425, 0.0367 }, rail_right = { -0.0162, 0.2275, 0.0372 }, laser_right = { -0.0217, 0.2405, 0.0367 } },
    ["Base.GFF_R91"] = { rail_down = { 0.0000, 0.2350, 0.0071 }, foregrip = { 0.0000, 0.2200, 0.0063 }, bipod = { 0.0000, 0.2660, 0.0021 }, rail_left = { 0.0133, 0.2350, 0.0350 }, light_left = { 0.0201, 0.2500, 0.0345 }, rail_right = { -0.0133, 0.2350, 0.0350 }, laser_right = { -0.0188, 0.2480, 0.0345 } },
    ["Base.GFF_ServiceRifle"] = { rail_down = { 0.0000, 0.2350, 0.0077 }, foregrip = { 0.0000, 0.2200, 0.0069 }, bipod = { 0.0000, 0.2660, 0.0027 }, rail_left = { 0.0156, 0.2350, 0.0343 }, light_left = { 0.0224, 0.2500, 0.0338 }, rail_right = { -0.0156, 0.2350, 0.0343 }, laser_right = { -0.0211, 0.2480, 0.0338 } },
    ["Base.GFF_FNFAL"] = { rail_down = { 0.0000, 0.2800, 0.0232 }, foregrip = { 0.0000, 0.2590, 0.0224 }, bipod = { 0.0000, 0.3110, 0.0182 }, rail_left = { 0.0145, 0.2800, 0.0376 }, light_left = { 0.0213, 0.2950, 0.0371 }, rail_right = { -0.0145, 0.2800, 0.0376 }, laser_right = { -0.0200, 0.2930, 0.0371 } },
    ["Base.GFF_XL70E3"] = { rail_down = { 0.0000, 0.1850, 0.0059 }, foregrip = { 0.0000, 0.2060, 0.0051 }, bipod = { 0.0000, 0.2160, 0.0009 }, rail_left = { 0.0180, 0.1850, 0.0250 }, light_left = { 0.0248, 0.2000, 0.0245 }, rail_right = { -0.0180, 0.1850, 0.0250 }, laser_right = { -0.0235, 0.1980, 0.0245 } },
    ["Base.GFF_SniperRifle"] = { rail_down = { 0.0000, 0.3750, 0.0175 }, bipod = { 0.0000, 0.4060, 0.0125 } },
    ["ServiceRifle.ServiceRifle"] = { rail_down = { 0.0000, 0.1850, 0.0050 }, foregrip = { 0.0000, 0.2060, 0.0042 }, bipod = { 0.0000, 0.2160, 0.0000 }, rail_left = { 0.0189, 0.1850, 0.0257 }, light_left = { 0.0257, 0.2000, 0.0252 }, rail_right = { -0.0189, 0.1850, 0.0257 }, laser_right = { -0.0244, 0.1980, 0.0252 } },
    ["Base.PRPGE_MythicInferno"] = { rail_down = { 0.0000, 0.1850, 0.0050 }, foregrip = { 0.0000, 0.2060, 0.0042 }, bipod = { 0.0000, 0.2160, 0.0000 }, rail_left = { 0.0189, 0.1850, 0.0257 }, light_left = { 0.0257, 0.2000, 0.0252 }, rail_right = { -0.0189, 0.1850, 0.0257 }, laser_right = { -0.0244, 0.1980, 0.0252 } },
    ["Base.PRPGE_MythicEclipseRifle"] = { rail_down = { 0.0000, 0.2550, 0.0072 }, bipod = { 0.0000, 0.2860, 0.0022 } },
}
Guns.SIDE_PARTS = {
    rail_down = { "MarzGuns.Picatinny_Rail_Down" },
    foregrip = { "MarzGuns.Stub_Foregrip", "MarzGuns.MKC_Foregrip", "MarzGuns.MK2_Foregrip" },
    bipod = { "MarzGuns.Bipod_Deployed", "MarzGuns.Bipod_Folded" },
    rail_left = { "MarzGuns.Picatinny_Rail_Left" },
    light_left = { "MarzGuns.BrightPoint-5_Light", "MarzGuns.SR7_Light" },
    rail_right = { "MarzGuns.Picatinny_Rail_Right" },
    laser_right = { "MarzGuns.AimRight_Laser", "MarzGuns.LRX-7_Laser" },
}
local SIDE_RAIL_ORDER = { "rail_down", "rail_left", "rail_right" }

local PISTOL_SIGHTS = { "MarzGuns.PL4_Sight", "MarzGuns.PM2_Sight", "MarzGuns.PS1_Sight" }
local PISTOL_UNDERBARREL = { "MarzGuns.PJ-3_Laser", "MarzGuns.PX1_Laser", "MarzGuns.TR-1_Laser", "MarzGuns.LP_Light", "MarzGuns.TL_Light" }
Guns.PISTOL_PARTS = {
    ["MarzGuns.Beretta_Mount"] = { scope = PISTOL_SIGHTS, underbarrel = PISTOL_UNDERBARREL },
    ["MarzGuns.Colt_Mount"] = { scope = PISTOL_SIGHTS, underbarrel = PISTOL_UNDERBARREL },
    ["MarzGuns.Heavy_Pistol_Rail"] = { scope = PISTOL_SIGHTS, scope_large = { "MarzGuns.PRL1_Scope" }, underbarrel = PISTOL_UNDERBARREL },
}
Guns.PISTOL_MOUNTS = {
    ["Base.GFF_9mmPistol"] = { mount = "MarzGuns.Beretta_Mount", rail_up = { 0.0000, 0.1090, -0.0345 }, scope = { 0.0000, 0.1098, -0.0515 }, underbarrel = { 0.0000, 0.1197, -0.0096 } },
    ["Base.GFF_10mmPistol"] = { mount = "MarzGuns.Colt_Mount", rail_up = { 0.0000, 0.0928, -0.0501 }, scope = { 0.0000, 0.1090, -0.0649 }, underbarrel = { 0.0000, 0.1312, 0.0250 } },
    ["Base.GFF_6520"] = { mount = "MarzGuns.Colt_Mount", rail_up = { 0.0000, 0.1248, -0.0512 }, scope = { 0.0000, 0.1410, -0.0660 }, underbarrel = { 0.0000, 0.1632, 0.0106 } },
    ["Base.GFF_127Pistol"] = { mount = "MarzGuns.Heavy_Pistol_Rail", rail_up = { 0.0000, 0.1254, -0.0480 }, scope = { 0.0000, 0.1335, -0.0553 }, scope_large = { 0.0000, 0.1239, -0.0579 }, underbarrel = { 0.0000, 0.1223, 0.0007 } },
    ["Base.GFF_PoliceRevolver"] = { mount = "MarzGuns.Heavy_Pistol_Rail", rail_up = { 0.0000, 0.0921, -0.0372 }, scope = { 0.0000, 0.1033, -0.0438 }, scope_large = { 0.0000, 0.0891, -0.0435 } },
    ["Base.GFF_HuntingRevolver"] = { mount = "MarzGuns.Heavy_Pistol_Rail", rail_up = { 0.0000, 0.1923, -0.0459 }, scope = { 0.0000, 0.2038, -0.0531 }, scope_large = { 0.0000, 0.1899, -0.0519 } },
    ["Base.PRPGE_MythicPhantom"] = { mount = "MarzGuns.Beretta_Mount", rail_up = { 0.0000, 0.0960, -0.0313 }, scope = { 0.0000, 0.0877, -0.0485 }, underbarrel = { 0.0000, 0.1111, -0.0115 } },
}

function Guns.railSides(fullType)
    local sides = {}
    if Guns.RAILS[fullType] then sides[1] = "MarzGuns.Picatinny_Rail_Up" end
    for _, point in ipairs(SIDE_RAIL_ORDER) do
        if Guns.SIDE_RAILS[fullType] and Guns.SIDE_RAILS[fullType][point] then
            sides[#sides + 1] = Guns.SIDE_PARTS[point][1]
        end
    end
    return sides
end

function Guns.modActive(fullType)
    for prefix, mod in pairs(Guns.MUZZLE_MODS) do
        if fullType:sub(1, #prefix) == prefix then return getActivatedMods():contains(mod) end
    end
    return false
end

local samples = {}
function Guns.sample(fullType)
    if samples[fullType] == nil then samples[fullType] = instanceItem(fullType) or false end
    return samples[fullType] or nil
end

function Guns.applyAttachments(GoMAttachments, done, count)
    local ok, err = true, nil
    if type(GoMAttachments.apply) == "function" then ok, err = pcall(GoMAttachments.apply) end
    if ok then
        print("[RVFMarz] " .. done .. count)
    else
        print("[RVFMarz] Guns of Tien could not apply the attachment tables: " .. tostring(err))
    end
end

function Guns.isCandidate(script)
    return script:isRanged() and not Guns.NATIVE_MODULES[script:getModuleName()]
end

return Guns
