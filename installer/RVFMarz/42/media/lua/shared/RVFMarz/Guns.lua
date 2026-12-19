local Guns = {}

Guns.NATIVE_MODULES = {
    MarzGuns = true, GunsOfTien = true, GunsOfTienPost93 = true,
    Gunsmithing = true, HeavyOrdnance = true, BobrMinigun = true,
}

Guns.FIRE_RATE_TWINS = {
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

function Guns.isCandidate(script)
    return script:isRanged() and not Guns.NATIVE_MODULES[script:getModuleName()]
end

return Guns
