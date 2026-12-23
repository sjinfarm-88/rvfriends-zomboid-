package rvf.walls;

/** How far zombies or tools have worn a wall or door down, by what is left of its health. */
enum Harm {
    WHOLE(""), BATTERED("_battered"), FAILING("_failing");

    final String suffix;

    Harm(String suffix) {
        this.suffix = suffix;
    }

    static Harm of(int health, int most) {
        if (most <= 0 || health * 3L >= most * 2L) {
            return WHOLE;
        }

        return health * 3L >= most ? BATTERED : FAILING;
    }
}
