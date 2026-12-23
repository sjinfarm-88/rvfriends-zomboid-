package rvfriends.aim;

/** A critically damped spring at rest on zero, moved by its exact solution, so its path doesn't depend on the step. */
final class Spring {
    private static final double LN2 = Math.log(2);

    private final double rate;
    double x, v;

    Spring(double halfLifeSeconds) {
        rate = 2 * LN2 / halfLifeSeconds;
    }

    void advance(double seconds) {
        double slope = v + x * rate;
        double decay = Math.exp(-rate * seconds);
        x = decay * (x + slope * seconds);
        v = decay * (v - slope * rate * seconds);
        if (!Double.isFinite(x) || !Double.isFinite(v) || Math.abs(x) + Math.abs(v) < 1e-9) rest();
    }

    /** A blow that alone would carry the spring out to this peak before it returns. */
    void strike(double peak) {
        v += peak * Math.E * rate;
    }

    double takeFromReturn(double most) {
        double given = Math.min(Math.abs(x), Math.max(0, most));
        if (given == 0) return 0;
        double left = 1 - given / Math.abs(x);
        x *= left;
        if (v * x <= 0) v *= left;
        return given;
    }

    void rest() {
        x = v = 0;
    }
}
