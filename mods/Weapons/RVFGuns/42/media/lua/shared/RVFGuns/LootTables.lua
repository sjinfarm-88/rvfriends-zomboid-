local LootTables = {}

LootTables.guns = {
    M9 = { item = "Base.Pistol", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "Base.9mmClip" },
    M16A2 = { item = "Base.AssaultRifle", kind = "rifle", ammo = "Base.556", magazine = "Base.556Clip" },
    M1911A1 = { item = "Base.Pistol2", kind = "handgun", ammo = "Base.Bullets45", magazine = "Base.45Clip" },
    DE44 = { item = "Base.Pistol3", kind = "handgun", ammo = "Base.Bullets44", magazine = "Base.44Clip" },
    MAG357 = { item = "Base.Revolver", kind = "handgun", ammo = "Base.Bullets357" },
    MAG44 = { item = "Base.Revolver_Long", kind = "handgun", ammo = "Base.Bullets44" },
    SNUB38 = { item = "Base.Revolver_Short", kind = "handgun", ammo = "Base.Bullets38" },
    M14 = { item = "Base.AssaultRifle2", kind = "rifle", ammo = "Base.308", magazine = "Base.M14Clip" },
    MINI14 = { item = "Base.JS14_Rifle", kind = "rifle", ammo = "Base.556", magazine = "Base.JS14_Clip" },
    M788 = { item = "Base.HuntingRifle", kind = "rifle", ammo = "Base.308", magazine = "RVFGuns.Mag_M788_3" },
    M700V = { item = "Base.VarmintRifle", kind = "rifle", ammo = "Base.556" },
    M24 = { item = "Base.MSR7T_Rifle", kind = "rifle", ammo = "Base.308" },
    M92L = { item = "Base.L92_Carbine", kind = "rifle", ammo = "Base.Bullets357" },
    M94 = { item = "Base.L94_Rifle", kind = "rifle", ammo = "Base.3030" },
    CAMP45 = { item = "Base.TrapperCarbine", kind = "rifle", ammo = "Base.Bullets45", magazine = "Base.45Clip" },
    M870 = { item = "Base.Shotgun", kind = "shotgun", ammo = "Base.ShotgunShells" },
    M870P = { item = "Base.JS3T_Shotgun", kind = "shotgun", ammo = "Base.ShotgunShells" },
    SXS12 = { item = "Base.DoubleBarrelShotgun", kind = "shotgun", ammo = "Base.ShotgunShells" },
    M10 = { item = "RVFGuns.M10", kind = "handgun", ammo = "Base.Bullets38" },
    G17 = { item = "RVFGuns.G17", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_G17_17" },
    G22 = { item = "RVFGuns.G22", kind = "handgun", calibre = "40", magazine = "RVFGuns.Mag_G22_15" },
    G21 = { item = "RVFGuns.G21", kind = "handgun", ammo = "Base.Bullets45", magazine = "RVFGuns.Mag_G21_13" },
    PPK = { item = "RVFGuns.PPK", kind = "handgun", calibre = "380", magazine = "RVFGuns.Mag_PPK_6" },
    MK2 = { item = "RVFGuns.MK2", kind = "handgun", calibre = "22", magazine = "RVFGuns.Mag_MK2_10" },
    P226 = { item = "RVFGuns.P226", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_P226_15" },
    P89 = { item = "RVFGuns.P89", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_P89_15" },
    M500 = { item = "RVFGuns.M500", kind = "shotgun", ammo = "Base.ShotgunShells" },
    SAA = { item = "RVFGuns.SAA", kind = "handgun", calibre = "45LC" },
    SINGLE6 = { item = "RVFGuns.SINGLE6", kind = "handgun", calibre = "22" },
    AR15 = { item = "RVFGuns.AR15", kind = "rifle", ammo = "Base.556", magazine = "RVFGuns.Mag_STANAG_20" },
    W1887 = { item = "RVFGuns.W1887", kind = "shotgun", ammo = "Base.ShotgunShells" },
    SP101 = { item = "RVFGuns.SP101", kind = "handgun", ammo = "Base.Bullets357" },
    M60R = { item = "RVFGuns.M60R", kind = "rifle", calibre = "22" },
    M336 = { item = "RVFGuns.M336", kind = "rifle", ammo = "Base.3030" },
    M1895 = { item = "RVFGuns.M1895", kind = "rifle", calibre = "4570" },
    R1022 = { item = "RVFGuns.R1022", kind = "rifle", calibre = "22", magazine = "RVFGuns.Mag_R1022_10" },
    SKS = { item = "RVFGuns.SKS", kind = "rifle", calibre = "762x39" },
    M1CARB = { item = "RVFGuns.M1CARB", kind = "rifle", calibre = "30C", magazine = "RVFGuns.Mag_M1CARB_15" },
    PUMP20 = { item = "RVFGuns.PUMP20", kind = "shotgun", calibre = "20ga" },
    M16A1 = { item = "RVFGuns.M16A1", kind = "rifle", ammo = "Base.556", magazine = "RVFGuns.Mag_STANAG_20" },
    W1873 = { item = "RVFGuns.W1873", kind = "rifle", ammo = "Base.Bullets357" },
    OU12 = { item = "RVFGuns.OU12", kind = "shotgun", ammo = "Base.ShotgunShells" },
    M5906 = { item = "RVFGuns.M5906", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_M59_15" },
    M1076 = { item = "RVFGuns.M1076", kind = "handgun", calibre = "10mm", magazine = "RVFGuns.Mag_SW10_9" },
    XM177 = { item = "RVFGuns.XM177", kind = "rifle", ammo = "Base.556", magazine = "RVFGuns.Mag_STANAG_20" },
    CAR15 = { item = "RVFGuns.CAR15", kind = "rifle", ammo = "Base.556", magazine = "Base.556Clip" },
    M4 = { item = "RVFGuns.M4", kind = "rifle", ammo = "Base.556", magazine = "Base.556Clip" },
    M16A3 = { item = "RVFGuns.M16A3", kind = "rifle", ammo = "Base.556", magazine = "Base.556Clip" },
    M11 = { item = "RVFGuns.M11", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_P228_13" },
    M1GAR = { item = "RVFGuns.M1GAR", kind = "rifle", calibre = "3006", magazine = "RVFGuns.Mag_ENBLOC_8" },
    M1903 = { item = "RVFGuns.M1903", kind = "rifle", calibre = "3006" },
    BAR = { item = "RVFGuns.BAR", kind = "rifle", calibre = "3006", magazine = "RVFGuns.Mag_BAR_20" },
    M1A1T = { item = "RVFGuns.M1A1T", kind = "rifle", ammo = "Base.Bullets45", magazine = "RVFGuns.Mag_THOMP_30" },
    M249 = { item = "RVFGuns.M249", kind = "rifle", ammo = "Base.556", magazine = "RVFGuns.Mag_BELT556_200" },
    M60 = { item = "RVFGuns.M60", kind = "rifle", ammo = "Base.308", magazine = "RVFGuns.Mag_BELT762_100" },
    M3A1 = { item = "RVFGuns.M3A1", kind = "rifle", ammo = "Base.Bullets45", magazine = "RVFGuns.Mag_M3_30" },
    M10SMG = { item = "RVFGuns.M10SMG", kind = "rifle", ammo = "Base.Bullets45", magazine = "RVFGuns.Mag_M10_30" },
    MP5A3 = { item = "RVFGuns.MP5A3", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_MP5_30" },
    MP5SD = { item = "RVFGuns.MP5SD", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_MP5_30" },
    MP5K = { item = "RVFGuns.MP5K", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_MP5_30" },
    M1897 = { item = "RVFGuns.M1897", kind = "shotgun", ammo = "Base.ShotgunShells" },
    HP35 = { item = "RVFGuns.HP35", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_HP35_13" },
    PYTHON = { item = "RVFGuns.PYTHON", kind = "handgun", ammo = "Base.Bullets357" },
    P25 = { item = "RVFGuns.P25", kind = "handgun", calibre = "25", magazine = "RVFGuns.Mag_P25_6" },
    P380 = { item = "RVFGuns.P380", kind = "handgun", calibre = "380", magazine = "RVFGuns.Mag_P380_5" },
    MAK90 = { item = "RVFGuns.MAK90", kind = "rifle", calibre = "762x39", magazine = "RVFGuns.Mag_AK762_30" },
    SINGLE = { item = "RVFGuns.SINGLE", kind = "shotgun", ammo = "Base.ShotgunShells" },
    M70 = { item = "RVFGuns.M70", kind = "rifle", calibre = "270" },
    M635 = { item = "RVFGuns.M635", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_C9_32" },
    SR25 = { item = "RVFGuns.SR25", kind = "rifle", ammo = "Base.308", magazine = "RVFGuns.Mag_SR25_20" },
    UZI = { item = "RVFGuns.UZI", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_UZI_32" },
    MINIUZI = { item = "RVFGuns.MINIUZI", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_UZI_32" },
    MICROUZI = { item = "RVFGuns.MICROUZI", kind = "rifle", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_UZI_20" },
    AC556 = { item = "RVFGuns.AC556", kind = "rifle", ammo = "Base.556", magazine = "RVFGuns.Mag_MINI14_30" },
    AKM = { item = "RVFGuns.AKM", kind = "rifle", calibre = "762x39", magazine = "RVFGuns.Mag_AK762_30" },
    AK74 = { item = "RVFGuns.AK74", kind = "rifle", calibre = "545x39", magazine = "RVFGuns.Mag_AK545_30" },
    AKS74U = { item = "RVFGuns.AKS74U", kind = "rifle", calibre = "545x39", magazine = "RVFGuns.Mag_AK545_30" },
    DE50 = { item = "RVFGuns.DE50", kind = "handgun", calibre = "50AE", magazine = "RVFGuns.Mag_DE50_7" },
    RPK = { item = "RVFGuns.RPK", kind = "rifle", calibre = "762x39", magazine = "RVFGuns.Mag_AK762_40" },
    RPK74 = { item = "RVFGuns.RPK74", kind = "rifle", calibre = "545x39", magazine = "RVFGuns.Mag_AK545_45" },
    TEC9 = { item = "RVFGuns.TEC9", kind = "handgun", ammo = "Base.Bullets9mm", magazine = "RVFGuns.Mag_TEC9_32" },
    PM = { item = "RVFGuns.PM", kind = "handgun", calibre = "9x18", magazine = "RVFGuns.Mag_PM_8" },
    TT33 = { item = "RVFGuns.TT33", kind = "handgun", calibre = "762x25", magazine = "RVFGuns.Mag_TT33_8" },
}

LootTables.extras = {
    ArmyStorageGuns = {
        ["RVFGuns.M79"] = 0.04, ["RVFGuns.Box_40mm_HE"] = 0.04,
        ["RVFGuns.M2HB"] = 0.008, ["RVFGuns.Mag_BELT50_100"] = 0.008, ["RVFGuns.Box_50BMG"] = 0.008,
        ["RVFGuns.M67"] = 0.012, ["RVFGuns.M72"] = 0.008, ["RVFGuns.M14I"] = 0.004,
        ["RVFGuns.M18_Red"] = 0.002, ["RVFGuns.M18_Green"] = 0.002, ["RVFGuns.M18_Yellow"] = 0.002, ["RVFGuns.M18_Violet"] = 0.002,
    },
}

LootTables.crateNames = {
    ["Base.Bullets9mm"] = "9mm",
    ["Base.556"] = "556",
    ["Base.Bullets45"] = "45",
    ["Base.Bullets38"] = "38",
    ["Base.Bullets357"] = "357",
    ["Base.Bullets44"] = "44",
    ["Base.3030"] = "3030",
    ["Base.308"] = "762N",
    ["Base.ShotgunShells"] = "12ga",
}

LootTables.roundsOnly = {
    store = { rifle = { AK74 = 0.0026 } },
}

LootTables.shares = {
    home = {
        handgun = {
            SNUB38 = 0.1651, SINGLE6 = 0.138, M10 = 0.1156, MAG357 = 0.0825, P25 = 0.0825, MK2 = 0.079, P380 = 0.0519,
            M1911A1 = 0.0401, P89 = 0.0354, MAG44 = 0.0342, SP101 = 0.0283, PYTHON = 0.0259, M5906 = 0.0236,
            SAA = 0.0153, HP35 = 0.0142, M9 = 0.0142, G17 = 0.0142, PPK = 0.0118, TEC9 = 0.0059, P226 = 0.0047,
            G21 = 0.0035, G22 = 0.0035, TT33 = 0.0035, PM = 0.0035, DE44 = 0.0024, DE50 = 0.0006, VP70 = 0.0006,
        },
        rifle = {
            M70 = 0.132, R1022 = 0.132, M94 = 0.1238, M788 = 0.1155, M336 = 0.1155, M60R = 0.1155, M700V = 0.099,
            M92L = 0.033, MINI14 = 0.033, SKS = 0.033, M1895 = 0.0248, M1903 = 0.0124, W1873 = 0.0083, M1GAR = 0.0083,
            CAMP45 = 0.0083, MOSIN = 0.0058,
        },
        shotgun = {
            M870 = 0.28, M500 = 0.24, SINGLE = 0.16, SXS12 = 0.12, OU12 = 0.09, PUMP20 = 0.09, M1897 = 0.015,
            W1887 = 0.005,
        },
    },
    garage = {
        handgun = {
            SNUB38 = 0.1651, SINGLE6 = 0.138, M10 = 0.1156, MAG357 = 0.0825, P25 = 0.0825, MK2 = 0.079, P380 = 0.0519,
            M1911A1 = 0.0401, P89 = 0.0354, MAG44 = 0.0342, SP101 = 0.0283, PYTHON = 0.0259, M5906 = 0.0236,
            SAA = 0.0153, HP35 = 0.0142, M9 = 0.0142, G17 = 0.0142, PPK = 0.0118, TEC9 = 0.0059, P226 = 0.0047,
            G21 = 0.0035, G22 = 0.0035, TT33 = 0.0035, PM = 0.0035, DE44 = 0.0024, DE50 = 0.0006, VP70 = 0.0006,
        },
        rifle = {
            M70 = 0.1258, R1022 = 0.1258, M94 = 0.1179, M788 = 0.1101, M336 = 0.1101, M60R = 0.1101, M700V = 0.0943,
            M92L = 0.0314, MINI14 = 0.0314, SKS = 0.0314, M1895 = 0.0236, MAK90 = 0.0157, AR15 = 0.0157,
            M1CARB = 0.0157, M1903 = 0.0118, W1873 = 0.0079, M1GAR = 0.0079, CAMP45 = 0.0079, MOSIN = 0.0055,
        },
        shotgun = {
            M870 = 0.28, M500 = 0.24, SINGLE = 0.16, SXS12 = 0.12, OU12 = 0.09, PUMP20 = 0.09, M1897 = 0.015,
            W1887 = 0.005,
        },
    },
    store = {
        handgun = {
            P89 = 0.0992, M5906 = 0.0992, G17 = 0.0826, M1911A1 = 0.0744, MK2 = 0.0661, M9 = 0.0496, SNUB38 = 0.0496,
            MAG357 = 0.0496, P380 = 0.0413, SP101 = 0.0413, SINGLE6 = 0.0413, G22 = 0.0331, P226 = 0.0331,
            P25 = 0.0331, MAG44 = 0.0331, G21 = 0.0248, HP35 = 0.0248, M10 = 0.0248, PYTHON = 0.0248, PPK = 0.0165,
            SAA = 0.0124, M1076 = 0.0124, TEC9 = 0.0124, DE44 = 0.0083, TT33 = 0.005, PM = 0.0041, DE50 = 0.0033,
        },
        rifle = {
            M70 = 0.1054, M700V = 0.1054, R1022 = 0.1054, M94 = 0.0878, M336 = 0.079, M60R = 0.079, MINI14 = 0.0615,
            SKS = 0.0615, AR15 = 0.0527, MAK90 = 0.0527, M92L = 0.0439, M788 = 0.0263, M1895 = 0.0263,
            CAMP45 = 0.0263, M1CARB = 0.0176, W1873 = 0.0132, M1GAR = 0.0132, M1903 = 0.0088, M24 = 0.0053,
            M14 = 0.0053, MOSIN = 0.0053, FAL = 0.0044, G3 = 0.0035, UZI = 0.0026, AUG = 0.0018, FNC = 0.0018,
            GALIL = 0.0018, SR25 = 0.0018, SVD = 0.0009,
        },
        shotgun = {
            M870 = 0.2613, M500 = 0.2412, OU12 = 0.1206, SINGLE = 0.1005, PUMP20 = 0.1005, SXS12 = 0.0804,
            M870P = 0.0603, M1897 = 0.0151, W1887 = 0.0101, SPAS12 = 0.0101,
        },
    },
    collector = {
        handgun = {
            SNUB38 = 0.1382, SINGLE6 = 0.1155, M10 = 0.0967, MAG357 = 0.0691, P25 = 0.0691, MK2 = 0.0661,
            M1911A1 = 0.0592, P380 = 0.0434, PYTHON = 0.0395, SAA = 0.0395, P89 = 0.0296, DE44 = 0.0296,
            MAG44 = 0.0286, SP101 = 0.0237, M5906 = 0.0197, DE50 = 0.0197, TT33 = 0.0197, PM = 0.0197, HP35 = 0.0118,
            M9 = 0.0118, G17 = 0.0118, PPK = 0.0099, VP70 = 0.0099, TEC9 = 0.0049, P226 = 0.0039, G21 = 0.003,
            G22 = 0.003, M93R = 0.003,
        },
        rifle = {
            SKS = 0.097, MAK90 = 0.0873, AR15 = 0.0776, M1GAR = 0.0679, M1CARB = 0.0679, MOSIN = 0.0582,
            M1903 = 0.0485, MINI14 = 0.0485, M14 = 0.0388, M94 = 0.0388, AKM = 0.0388, FAL = 0.0291, G3 = 0.0291,
            M16A1 = 0.0194, UZI = 0.0194, M1A1T = 0.0194, GALIL = 0.0145, CAR15 = 0.0145, M10SMG = 0.0145,
            PPSH = 0.0116, AK74 = 0.0097, AUG = 0.0097, FNC = 0.0097, AC556 = 0.0097, XM177 = 0.0097, SVD = 0.0097,
            M24 = 0.0097, MP5A3 = 0.0097, M3A1 = 0.0097, MINIUZI = 0.0068, AKS74U = 0.0058, SA26 = 0.0058,
            BAR = 0.0058, FAMAS = 0.0048, SR25 = 0.0048, RPK = 0.0048, PSG1 = 0.0039, M635 = 0.0039, VZ61 = 0.0039,
            OBREZ = 0.0029, SVU = 0.0019, RPK74 = 0.0019, RPD = 0.0019, PM63 = 0.0019, TMP = 0.0019, P90 = 0.0019,
            PKM = 0.001, KEDR = 0.001, KIPARIS = 0.001, ASVAL = 0.001, A9A91 = 0.001, VSK94 = 0.001, OTS14 = 0.001,
        },
        shotgun = {
            M870 = 0.202, M500 = 0.1818, M1897 = 0.1212, SXS12 = 0.1212, SPAS12 = 0.101, M870P = 0.101,
            W1887 = 0.0808, OU12 = 0.0808, AA12 = 0.0101,
        },
    },
    hunter = {
        handgun = {
            SINGLE6 = 0.1961, MAG44 = 0.1569, MAG357 = 0.1373, MK2 = 0.1176, SNUB38 = 0.0784, M10 = 0.0784,
            M1911A1 = 0.0784, SAA = 0.0588, P89 = 0.0588, PYTHON = 0.0392,
        },
        rifle = {
            M70 = 0.132, R1022 = 0.132, M94 = 0.1238, M788 = 0.1155, M336 = 0.1155, M60R = 0.1155, M700V = 0.099,
            M92L = 0.033, MINI14 = 0.033, SKS = 0.033, M1895 = 0.0248, M1903 = 0.0124, W1873 = 0.0083, M1GAR = 0.0083,
            CAMP45 = 0.0083, MOSIN = 0.0058,
        },
        shotgun = {
            M870 = 0.28, M500 = 0.24, SINGLE = 0.16, SXS12 = 0.12, OU12 = 0.09, PUMP20 = 0.09, M1897 = 0.015,
            W1887 = 0.005,
        },
    },
    ranger = {
        handgun = {
            MAG357 = 0.44, M10 = 0.18, MAG44 = 0.1, M5906 = 0.1, P226 = 0.08, SINGLE6 = 0.06, SP101 = 0.04,
        },
        rifle = {
            M700V = 0.22, M788 = 0.2, M70 = 0.2, M94 = 0.12, MINI14 = 0.1, M336 = 0.08, R1022 = 0.08,
        },
        shotgun = {
            M870 = 0.7, M500 = 0.2, M870P = 0.1,
        },
    },
    police = {
        handgun = {
            M5906 = 0.22, G17 = 0.16, M10 = 0.14, MAG357 = 0.14, P89 = 0.1, G22 = 0.08, P226 = 0.08, M9 = 0.04,
            M1911A1 = 0.02, SNUB38 = 0.02,
        },
        rifle = {
            MINI14 = 0.4, AR15 = 0.25, M700V = 0.12, M16A1 = 0.1, M24 = 0.06, CAMP45 = 0.04, M94 = 0.03,
        },
        shotgun = {
            M870P = 0.55, M870 = 0.33, M500 = 0.12,
        },
    },
    state_police = {
        handgun = {
            M1076 = 0.62, MAG357 = 0.14, SNUB38 = 0.08, SP101 = 0.06, M5906 = 0.06, G17 = 0.04,
        },
        rifle = {
            MINI14 = 0.5, AR15 = 0.2, M700V = 0.15, M14 = 0.15,
        },
        shotgun = {
            M870P = 0.7, M870 = 0.3,
        },
    },
    swat = {
        handgun = {
            P226 = 0.3, M5906 = 0.2, M1911A1 = 0.18, G17 = 0.18, M9 = 0.14,
        },
        rifle = {
            MP5A3 = 0.44, CAR15 = 0.16, M24 = 0.1, M16A1 = 0.08, MP5SD = 0.07, M700V = 0.06, MINI14 = 0.05,
            MP5K = 0.04,
        },
        shotgun = {
            M870P = 0.8, M870 = 0.15, SPAS12 = 0.05,
        },
    },
    army = {
        handgun = {
            M9 = 0.84, M1911A1 = 0.09, M11 = 0.07,
        },
        rifle = {
            M16A2 = 0.615, M4 = 0.005, M16A1 = 0.18, CAR15 = 0.04, M249 = 0.04, M60 = 0.04, M203 = 0.024, M24 = 0.02, M14 = 0.02,
            M16A3 = 0.01, M3A1 = 0.006,
        },
        shotgun = {
            M870P = 0.55, M500 = 0.4, M1897 = 0.05,
        },
    },
    prison = {
        handgun = {
            M10 = 0.4, MAG357 = 0.34, M5906 = 0.14, P89 = 0.12,
        },
        rifle = {
            MINI14 = 0.4, M788 = 0.22, M70 = 0.14, M700V = 0.14, AR15 = 0.1,
        },
        shotgun = {
            M870P = 0.5, M870 = 0.34, M500 = 0.16,
        },
    },
    security = {
        handgun = {
            M10 = 0.42, MAG357 = 0.18, SNUB38 = 0.16, P89 = 0.1, M5906 = 0.08, G17 = 0.06,
        },
    },
    crime = {
        handgun = {
            P25 = 0.2196, P380 = 0.1597, SNUB38 = 0.1397, M10 = 0.0599, P89 = 0.0599, TEC9 = 0.0599, SINGLE6 = 0.0499,
            MK2 = 0.0499, G17 = 0.0499, MAG357 = 0.0399, M5906 = 0.0299, M1911A1 = 0.0299, M10SMG = 0.015,
            DE44 = 0.01, PPK = 0.01, HP35 = 0.01, MICROUZI = 0.004, VZ61 = 0.003,
        },
        rifle = {
            SKS = 0.2, MAK90 = 0.2, AR15 = 0.12, MINI14 = 0.12, M10SMG = 0.09, UZI = 0.08, CAMP45 = 0.05, AKM = 0.04,
            M1CARB = 0.04, MICROUZI = 0.02, MINIUZI = 0.02, M16A1 = 0.02,
        },
        shotgun = {
            M500 = 0.34, M870 = 0.24, SXS12 = 0.2, SINGLE = 0.2, M1897 = 0.02,
        },
    },
    survivor = {
        handgun = {
            SNUB38 = 0.1651, SINGLE6 = 0.138, M10 = 0.1156, MAG357 = 0.0825, P25 = 0.0825, MK2 = 0.079, P380 = 0.0519,
            M1911A1 = 0.0401, P89 = 0.0354, MAG44 = 0.0342, SP101 = 0.0283, PYTHON = 0.0259, M5906 = 0.0236,
            SAA = 0.0153, HP35 = 0.0142, M9 = 0.0142, G17 = 0.0142, PPK = 0.0118, TEC9 = 0.0059, P226 = 0.0047,
            G21 = 0.0035, G22 = 0.0035, TT33 = 0.0035, PM = 0.0035, DE44 = 0.0024, DE50 = 0.0006, VP70 = 0.0006,
        },
        rifle = {
            M70 = 0.0951, R1022 = 0.0951, M94 = 0.0892, M788 = 0.0832, M336 = 0.0832, M60R = 0.0832, M700V = 0.0713,
            MINI14 = 0.0595, SKS = 0.0595, MAK90 = 0.0476, AR15 = 0.0476, M92L = 0.0238, CAMP45 = 0.0238,
            M1CARB = 0.0238, M1895 = 0.0178, M16A2 = 0.0178, AKM = 0.0119, M14 = 0.0119, UZI = 0.0119, M1903 = 0.0089,
            MP5A3 = 0.0089, CAR15 = 0.0089, W1873 = 0.0059, M1GAR = 0.0059, MOSIN = 0.0042,
        },
        shotgun = {
            M870 = 0.28, M500 = 0.24, SINGLE = 0.16, SXS12 = 0.12, OU12 = 0.09, PUMP20 = 0.09, M1897 = 0.015,
            W1887 = 0.005,
        },
    },
}

LootTables.vehiclePlaces = {
    LuxuryGloveBox = "home",
    SportsGloveBox = "home",
    SurvivalistGloveBox = "survivor",
    PoliceTruckBed = "police",
    PoliceSeatFront = "police",
    RangerGloveBox = "ranger",
    RangerTruckBed = "ranger",
    RangerSeatFront = "ranger",
    RangerSeatRear = "ranger",
    HunterGloveBox = "hunter",
    HunterTruckBed = "hunter",
    HunterSeatFront = "hunter",
    ArmyGloveBox = "army",
    ArmyLightTruckBed = "army",
    ArmyLightSeatFront = "army",
    ArmyLightSeatRear = "army",
    ArmyHeavyTruckBed = "army",
    ArmyHeavySeatFront = "army",
    PrisonGuardGloveBox = "prison",
    PrisonGuardTruckBed = "prison",
    PrisonGuardSeatFront = "prison",
    BanditGloveBox = "crime",
    BanditTruckBed = "crime",
    BanditSeatFront = "crime",
    BanditSeatRear = "crime",
    PoliceSWATGloveBox = "swat",
    PoliceSWATTruckBed = "swat",
    PoliceSWATSeatFront = "swat",
    PoliceSWATSeatRear = "swat",
    PoliceStateSeatFront = "state_police",
    PoliceSheriffSeatFront = "police",
    PoliceDetectiveSeatFront = "police",
    AdventurerGloveBox = "survivor",
    AdventurerSeatFront = "survivor",
}

LootTables.zombiePlaces = {
    handgunHolster = "crime",
    handgunHolsterShoulder = "crime",
    handgunHolsterPolice = "police",
    handgunHolsterDetective = "police",
    handgunHolsterArmy = "army",
    handgunHolsterRanger = "ranger",
    handgunHolsterSheriff = "police",
    handgunHolsterSWAT = "swat",
    shotgunPolice = "police",
    gunOnBackSWAT = "swat",
    assaultRifleOnBack = "collector",
    assaultRifleArmyOnBack = "army",
    gunOnBackMisc = "survivor",
    gunOnBackHunter = "hunter",
    gunOnBackBagSurvivalist = "survivor",
    huntingRifleOnBack = "hunter",
    gunOnBackCrime = "crime",
    gunOnBackBountyHunter = "crime",
    meleeInBack_Bandit = "crime",
    meleeInBack_Early = "survivor",
    meleeInBack_Mid = "survivor",
    meleeInBack_Late = "survivor",
    meleeInBackBag = "survivor",
    meleeInBackBag_Mid = "survivor",
    meleeInBackBag_Late = "survivor",
}

return LootTables
