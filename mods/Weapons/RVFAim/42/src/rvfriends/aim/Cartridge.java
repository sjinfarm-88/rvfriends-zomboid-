package rvfriends.aim;

/** What a cartridge pushes back with. Loads are those listed under "Free recoil" on Wikipedia. */
enum Cartridge {
    NINE_MM(8.0, 374, 0.39, "9mm", "9x19"),
    FORTY(12.96, 259, 0.31, "40sw", "40s&w"),
    TEN_MM(11.7, 338, 0.5, "10mm"),
    FORTY_FIVE(14.9, 259, 0.47, "45acp", "bullets_45", "bullets45", ".45"),
    THREE_FIFTY_SEVEN(9.7, 457, 1.0, "357"),
    FORTY_FOUR(15.6, 457, 1.6, "44mag", "bullets_44", "bullets44", ".44"),
    FIVE_FIFTY_SIX(3.6, 985, 1.68, "556", "5.56", "223"),
    FIVE_FORTY_FIVE(3.4, 880, 1.5, "545", "5.45"),
    SEVEN_SIX_TWO_SHORT(7.9, 710, 1.55, "762x39", "7.62x39"),
    THREE_OH_EIGHT(10.1, 845, 3.1, "308", "762x51", "7.62x51"),
    THIRTY_THIRTY(11, 617, 2.0, "3030", "30-30"),
    TWELVE_GAUGE(32, 366, 1.3, "shotgun", "12g", "12ga", "12x70"),
    FIFTY(41.9, 902, 15.2, "50bmg", "12.7x99");

    static final double GAS_SPEED = 1585;
    private static final double RIFLE_CLIMB = 0.8, PISTOL_CLIMB = 1.7;
    private static final double GROWTH = 0.7;
    private static final double RIFLE_JOULES = joules(FIVE_FIFTY_SIX.impulse(), 3.4);
    private static final double PISTOL_JOULES = joules(NINE_MM.impulse(), 0.95);

    private final double bulletGrams, bulletSpeed, powderGrams;
    private final String[] names;

    Cartridge(double bulletGrams, double bulletSpeed, double powderGrams, String... names) {
        this.bulletGrams = bulletGrams;
        this.bulletSpeed = bulletSpeed;
        this.powderGrams = powderGrams;
        this.names = names;
    }

    double impulse() {
        return (bulletGrams * bulletSpeed + powderGrams * GAS_SPEED) * 1e-3;
    }

    static double joules(double impulse, double gunKilograms) {
        return impulse * impulse / (2 * Math.max(0.5, gunKilograms));
    }

    /** Null when the name fits none of these. */
    static Cartridge named(String ammo) {
        if (ammo == null) return null;
        String name = ammo.toLowerCase(java.util.Locale.ROOT);
        for (Cartridge cartridge : values()) {
            for (String known : cartridge.names) if (name.contains(known)) return cartridge;
        }
        return null;
    }

    static Cartridge guess(int pellets, boolean twoHanded, float damage) {
        if (pellets > 1) return TWELVE_GAUGE;
        if (twoHanded) return damage > 2 ? THREE_OH_EIGHT : FIVE_FIFTY_SIX;
        return damage > 2 ? FORTY_FOUR : NINE_MM;
    }

    /** How far one shot lifts the view, in degrees, for a shooter of middling skill and strength. */
    double climb(double gunKilograms, boolean stock) {
        double joules = joules(impulse(), gunKilograms);
        return stock ? RIFLE_CLIMB * Math.pow(joules / RIFLE_JOULES, GROWTH)
            : PISTOL_CLIMB * Math.pow(joules / PISTOL_JOULES, GROWTH);
    }
}
