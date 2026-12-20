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
    ["ServiceRifle.ServiceRifle"] = { models = { "ServiceRifle.ServiceRifleModel" }, y = 0.0550, z = 0.0595 },
}

Guns.RAIL_OPTICS = {
    "MarzGuns.ReflexS2_Sight", "MarzGuns.Kobra_Sight", "MarzGuns.OKP3_Sight", "MarzGuns.JS14_Sight",
    "MarzGuns.EXPS3_Sight", "MarzGuns.EXPS1_Sight", "MarzGuns.Aimpoint_Sight",
    "MarzGuns.LR4X_Scope", "MarzGuns.TA28_Scope", "MarzGuns.ElcanX2_Scope",
    "MarzGuns.TR06X_Scope", "MarzGuns.PSO1_Scope", "MarzGuns.LR10X_Scope", "MarzGuns.LRX12X_Scope",
}

function Guns.isCandidate(script)
    return script:isRanged() and not Guns.NATIVE_MODULES[script:getModuleName()]
end

return Guns
