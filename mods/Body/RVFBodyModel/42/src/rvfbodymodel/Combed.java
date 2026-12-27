package rvfbodymodel;

final class Combed {
    private static final double MM = 1 / 1840.0, TURNS_WITH_THE_HEAD = 130 * MM;
    private static final double ASIDE = 12 * MM, ASIDE_BELOW = 0.25, BACK = 10 * MM, BACK_BELOW = 0.75, FRONT = 15 * MM, FRONT_BELOW = 0.05, UP = 6 * MM, UP_BELOW = 0.35, DOWN = 40 * MM, DOWN_BELOW = 0.5;

    private final double[] rest, below;
    private final int columns;

    Combed(Swing.Rig rig) {
        rest = rig.rest;
        columns = rig.columns;
        below = new double[rest.length / 3];
        for (int i = 0; i < below.length; i++) below[i] = Math.max(0, rest[i % columns * 3 + 1] - rest[i * 3 + 1]);
    }

    int top(int i) {
        return i % columns;
    }

    boolean hold(double[] place, double[] top, int i, double[] move) {
        double hangs = below[i], along = Math.exp(-hangs / TURNS_WITH_THE_HEAD);
        int from = top(i) * 3;
        double x = place[0] - rest[i * 3] - along * (top[0] - rest[from]), y = place[1] - rest[i * 3 + 1], z = place[2] - rest[i * 3 + 2] - along * (top[2] - rest[from + 2]);
        double aside = x / (ASIDE + ASIDE_BELOW * hangs), up = y / (y > 0 ? UP + UP_BELOW * hangs : DOWN + DOWN_BELOW * hangs), out = z / (z > 0 ? BACK + BACK_BELOW * hangs : FRONT + FRONT_BELOW * hangs);
        double far = Math.sqrt(aside * aside + up * up + out * out);
        if (far <= 1) return false;
        double back = 1 / far - 1;
        move[0] = x * back;
        move[1] = y * back;
        move[2] = z * back;
        return true;
    }
}
