package rvf.walls;

import java.util.List;

/** The names the game gives to its built walls. */
final class Lists {
    /** Recipe, west sprite, north sprite, corner sprites. */
    private static final String BUILT = """
            BrickDoorFrameLvl1 walls_exterior_house_01_30 walls_exterior_house_01_31 walls_exterior_house_01_7
            BrickDoorFrameLvl2 walls_exterior_house_01_14 walls_exterior_house_01_15 walls_exterior_house_01_7
            BrickWallLvl1 walls_exterior_house_01_20 walls_exterior_house_01_21 walls_exterior_house_01_23
            BrickWallLvl2 walls_exterior_house_01_4 walls_exterior_house_01_5 walls_exterior_house_01_7
            BrickWindowFrameLvl1 walls_exterior_house_01_28 walls_exterior_house_01_29 walls_exterior_house_01_23
            BrickWindowFrameLvl2 walls_exterior_house_01_12 walls_exterior_house_01_13 walls_exterior_house_01_7
            LogDoorFrameLvl1 walls_logs_50 walls_logs_51 walls_exterior_wooden_01_27
            LogWindowFrameLvl1 walls_logs_48 walls_logs_49 walls_exterior_wooden_01_27
            LogWall carpentry_02_80 carpentry_02_81
            MetalDoorFrameLvl1 constructedobjects_01_74 constructedobjects_01_75 walls_exterior_wooden_01_27
            MetalDoorFrameLvl2 constructedobjects_01_58 constructedobjects_01_59 walls_exterior_wooden_01_27
            MetalWallLvl1 constructedobjects_01_64 constructedobjects_01_65 constructedobjects_01_51
            MetalWallLvl2 constructedobjects_01_48 constructedobjects_01_49 constructedobjects_01_51
            MetalWindowFrameLvl1 constructedobjects_01_72 constructedobjects_01_73 walls_exterior_wooden_01_27
            MetalWindowFrameLvl2 constructedobjects_01_56 constructedobjects_01_57 walls_exterior_wooden_01_27
            StoneDoorFrame walls_logs_106 walls_logs_107 walls_logs_99
            StoneWall walls_logs_96 walls_logs_97 walls_logs_99
            StoneWindowFrame walls_logs_104 walls_logs_105 walls_logs_99
            WoodDoorFrameLvl1 walls_exterior_wooden_01_54 walls_exterior_wooden_01_55 walls_exterior_wooden_01_27
            WoodDoorFrameLvl2 walls_exterior_wooden_01_50 walls_exterior_wooden_01_51 walls_exterior_wooden_01_27
            WoodDoorFrameLvl3 walls_exterior_wooden_01_34 walls_exterior_wooden_01_35 walls_exterior_wooden_01_27
            WoodenWallLvl1 walls_exterior_wooden_01_44 walls_exterior_wooden_01_45 walls_exterior_wooden_01_27
            WoodenWallLvl2 walls_exterior_wooden_01_40 walls_exterior_wooden_01_41 walls_exterior_wooden_01_27
            WoodenWallLvl3 walls_exterior_wooden_01_24 walls_exterior_wooden_01_25 walls_exterior_wooden_01_27
            WoodenWindowFrameLvl1 walls_exterior_wooden_01_52 walls_exterior_wooden_01_53 walls_exterior_wooden_01_27
            WoodenWindowFrameLvl2 walls_exterior_wooden_01_48 walls_exterior_wooden_01_49 walls_exterior_wooden_01_27
            WoodenWindowFrameLvl3 walls_exterior_wooden_01_32 walls_exterior_wooden_01_33 walls_exterior_wooden_01_27
            """;

    /** Number of the finish, then the sprites that wear it. */
    private static final String FINISHES = """
            1 walls_interior_house_03_36 walls_interior_house_03_37 walls_interior_house_03_38 walls_interior_house_03_39 walls_interior_house_03_44 walls_interior_house_03_45
            1 walls_interior_house_03_46 walls_interior_house_03_47 walls_interior_house_06_84 walls_interior_house_06_85 walls_interior_house_06_86 walls_interior_house_06_87
            2 walls_interior_house_02_32 walls_interior_house_02_33 walls_interior_house_02_34 walls_interior_house_02_35 walls_interior_house_02_40 walls_interior_house_02_41
            2 walls_interior_house_02_42 walls_interior_house_02_43 walls_interior_house_06_48 walls_interior_house_06_49 walls_interior_house_06_50 walls_interior_house_06_51
            3 walls_interior_house_02_20 walls_interior_house_02_21 walls_interior_house_02_22 walls_interior_house_02_23 walls_interior_house_02_28 walls_interior_house_02_29
            3 walls_interior_house_02_30 walls_interior_house_02_31 walls_interior_house_06_44 walls_interior_house_06_45 walls_interior_house_06_46 walls_interior_house_06_47
            4 walls_interior_house_04_84 walls_interior_house_04_85 walls_interior_house_04_86 walls_interior_house_04_87 walls_interior_house_04_92 walls_interior_house_04_93
            4 walls_interior_house_04_94 walls_interior_house_04_95 walls_interior_house_06_140 walls_interior_house_06_141 walls_interior_house_06_142 walls_interior_house_06_143
            5 walls_interior_house_04_32 walls_interior_house_04_33 walls_interior_house_04_34 walls_interior_house_04_35 walls_interior_house_04_40 walls_interior_house_04_41
            5 walls_interior_house_04_42 walls_interior_house_04_43 walls_interior_house_06_112 walls_interior_house_06_113 walls_interior_house_06_114 walls_interior_house_06_115
            6 walls_interior_house_04_64 walls_interior_house_04_65 walls_interior_house_04_66 walls_interior_house_04_67 walls_interior_house_04_72 walls_interior_house_04_73
            6 walls_interior_house_04_74 walls_interior_house_04_75 walls_interior_house_06_128 walls_interior_house_06_129 walls_interior_house_06_130 walls_interior_house_06_131
            7 walls_interior_house_02_52 walls_interior_house_02_53 walls_interior_house_02_54 walls_interior_house_02_55 walls_interior_house_02_60 walls_interior_house_02_61
            7 walls_interior_house_02_62 walls_interior_house_02_63 walls_interior_house_06_60 walls_interior_house_06_61 walls_interior_house_06_62 walls_interior_house_06_63
            8 walls_interior_house_02_36 walls_interior_house_02_37 walls_interior_house_02_38 walls_interior_house_02_39 walls_interior_house_02_44 walls_interior_house_02_45
            8 walls_interior_house_02_46 walls_interior_house_02_47 walls_interior_house_06_52 walls_interior_house_06_53 walls_interior_house_06_54 walls_interior_house_06_55
            9 walls_interior_house_02_16 walls_interior_house_02_17 walls_interior_house_02_18 walls_interior_house_02_19 walls_interior_house_02_24 walls_interior_house_02_25
            9 walls_interior_house_02_26 walls_interior_house_02_27 walls_interior_house_06_40 walls_interior_house_06_41 walls_interior_house_06_42 walls_interior_house_06_43
            10 walls_interior_house_04_12 walls_interior_house_04_13 walls_interior_house_04_14 walls_interior_house_04_15 walls_interior_house_04_4 walls_interior_house_04_5
            10 walls_interior_house_04_6 walls_interior_house_04_7 walls_interior_house_06_100 walls_interior_house_06_101 walls_interior_house_06_102 walls_interior_house_06_103
            11 walls_interior_house_04_48 walls_interior_house_04_49 walls_interior_house_04_50 walls_interior_house_04_51 walls_interior_house_04_56 walls_interior_house_04_57
            11 walls_interior_house_04_58 walls_interior_house_04_59 walls_interior_house_06_120 walls_interior_house_06_121 walls_interior_house_06_122 walls_interior_house_06_123
            12 walls_interior_house_01_32 walls_interior_house_01_33 walls_interior_house_01_34 walls_interior_house_01_35 walls_interior_house_01_40 walls_interior_house_01_41
            12 walls_interior_house_01_42 walls_interior_house_01_43 walls_interior_house_06_16 walls_interior_house_06_17 walls_interior_house_06_18 walls_interior_house_06_19
            13 walls_interior_house_04_36 walls_interior_house_04_37 walls_interior_house_04_38 walls_interior_house_04_39 walls_interior_house_04_44 walls_interior_house_04_45
            13 walls_interior_house_04_46 walls_interior_house_04_47 walls_interior_house_06_116 walls_interior_house_06_117 walls_interior_house_06_118 walls_interior_house_06_119
            14 walls_interior_house_02_48 walls_interior_house_02_49 walls_interior_house_02_50 walls_interior_house_02_51 walls_interior_house_02_56 walls_interior_house_02_57
            14 walls_interior_house_02_58 walls_interior_house_02_59 walls_interior_house_06_56 walls_interior_house_06_57 walls_interior_house_06_58 walls_interior_house_06_59
            14 walls_interior_house_06_77 walls_interior_house_06_78 walls_interior_house_06_79 walls_interior_house_06_80
            15 walls_interior_house_01_52 walls_interior_house_01_53 walls_interior_house_01_54 walls_interior_house_01_55 walls_interior_house_01_60 walls_interior_house_01_61
            15 walls_interior_house_01_62 walls_interior_house_01_63 walls_interior_house_06_28 walls_interior_house_06_29 walls_interior_house_06_30 walls_interior_house_06_31
            16 walls_interior_house_01_36 walls_interior_house_01_37 walls_interior_house_01_38 walls_interior_house_01_39 walls_interior_house_01_44 walls_interior_house_01_45
            16 walls_interior_house_01_46 walls_interior_house_01_47 walls_interior_house_06_20 walls_interior_house_06_21 walls_interior_house_06_22 walls_interior_house_06_23
            17 walls_interior_house_03_52 walls_interior_house_03_53 walls_interior_house_03_54 walls_interior_house_03_55 walls_interior_house_03_60 walls_interior_house_03_61
            17 walls_interior_house_03_62 walls_interior_house_03_63 walls_interior_house_06_92 walls_interior_house_06_93 walls_interior_house_06_94 walls_interior_house_06_95
            18 walls_interior_house_01_0 walls_interior_house_01_1 walls_interior_house_01_10 walls_interior_house_01_11 walls_interior_house_01_2 walls_interior_house_01_3
            18 walls_interior_house_01_8 walls_interior_house_01_9 walls_interior_house_06_0 walls_interior_house_06_1 walls_interior_house_06_2 walls_interior_house_06_3
            19 walls_interior_house_03_16 walls_interior_house_03_17 walls_interior_house_03_18 walls_interior_house_03_19 walls_interior_house_03_24 walls_interior_house_03_25
            19 walls_interior_house_03_26 walls_interior_house_03_27 walls_interior_house_06_72 walls_interior_house_06_73 walls_interior_house_06_74 walls_interior_house_06_75
            20 location_hospitality_sunstarmotel_01_12 location_hospitality_sunstarmotel_01_13 location_hospitality_sunstarmotel_01_14 location_hospitality_sunstarmotel_01_15 location_hospitality_sunstarmotel_01_4 location_hospitality_sunstarmotel_01_5
            20 location_hospitality_sunstarmotel_01_6 location_hospitality_sunstarmotel_01_7
            21 location_hospitality_sunstarmotel_01_0 location_hospitality_sunstarmotel_01_1 location_hospitality_sunstarmotel_01_10 location_hospitality_sunstarmotel_01_11 location_hospitality_sunstarmotel_01_2 location_hospitality_sunstarmotel_01_3
            21 location_hospitality_sunstarmotel_01_8 location_hospitality_sunstarmotel_01_9
            22 walls_interior_house_04_52 walls_interior_house_04_53 walls_interior_house_04_54 walls_interior_house_04_55 walls_interior_house_04_60 walls_interior_house_04_61
            22 walls_interior_house_04_62 walls_interior_house_04_63 walls_interior_house_06_124 walls_interior_house_06_125 walls_interior_house_06_126 walls_interior_house_06_127
            """;

    private Lists() {
    }

    static List<List<String>> built() {
        return words(BUILT);
    }

    static List<List<String>> finishes() {
        return words(FINISHES);
    }

    private static List<List<String>> words(String text) {
        return text.lines().map(line -> List.of(line.split(" "))).toList();
    }
}
