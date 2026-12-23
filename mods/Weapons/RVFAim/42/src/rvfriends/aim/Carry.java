package rvfriends.aim;

/** How the drawn gun is carried: how far it is raised, how it trails a turn, and how steps shake it. */
final class Carry {
    static final double MOST_ACROSS = Math.toRadians(6), MOST_UP = Math.toRadians(4);
    static final double STEPS_SETTLE_IN = 0.17, STEPS_PER_SECOND = 1.8;
    static final double SHAKE_ACROSS = 0.006, SHAKE_UP = 0.004;
    static final double WANDER_FOLLOWS_IN = 0.05;

    private double raised, trailAcross, trailUp, walking, stride;
    private double wanderRight, wanderUp;

    void advance(double seconds, boolean raise, double raiseSeconds, boolean moving, Handling handling,
            double turnedAcross, double turnedUp, double rawRight, double rawUp) {
        boolean fromHip = raised == 0;
        double step = seconds / Math.max(0.05, raiseSeconds);
        raised = Math.max(0, Math.min(1, raised + (raise ? step : -step)));
        double part = seconds / handling.trailSeconds;
        double left = Math.exp(-part);
        double taken = part < 1e-6 ? 1 : -Math.expm1(-part) / part;
        trailAcross = clamp(trailAcross * left - turnedAcross * handling.trailShare * taken, 1.2 * MOST_ACROSS);
        trailUp = clamp(trailUp * left - turnedUp * handling.trailShare * taken, 1.2 * MOST_UP);
        walking += ((moving ? 1 : 0) - walking) * -Math.expm1(-seconds / STEPS_SETTLE_IN);
        if (walking < 1e-4) walking = 0;
        stride = (stride + seconds * STEPS_PER_SECOND / 2) % 1;
        double follow = fromHip ? 1 : -Math.expm1(-seconds / WANDER_FOLLOWS_IN);
        wanderRight += (rawRight - wanderRight) * follow;
        wanderUp += (rawUp - wanderUp) * follow;
        if (!Double.isFinite(trailAcross + trailUp + walking + wanderRight + wanderUp + raised + stride)) rest();
    }

    double raised() {
        return raised;
    }

    double eased() {
        return eased(raised);
    }

    static double eased(double raised) {
        return raised * raised * (3 - 2 * raised);
    }

    double trailAcross() {
        return MOST_ACROSS * Math.tanh(trailAcross / MOST_ACROSS);
    }

    double trailUp() {
        return MOST_UP * Math.tanh(trailUp / MOST_UP);
    }

    double shakeAcross() {
        return walking * SHAKE_ACROSS * Math.sin(2 * Math.PI * stride);
    }

    double shakeUp() {
        return walking * SHAKE_UP * Math.sin(4 * Math.PI * stride);
    }

    double wanderRight() {
        return wanderRight;
    }

    double wanderUp() {
        return wanderUp;
    }

    void rest() {
        raised = trailAcross = trailUp = walking = stride = wanderRight = wanderUp = 0;
    }

    private static double clamp(double value, double most) {
        return Math.max(-most, Math.min(most, value));
    }
}
