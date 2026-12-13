package rvfriends.recoil;

import java.util.Random;

/** How far one shot throws the aim, from the gun's recoil delay as the game works it out for its shooter. */
final class Kick {
    static final double DEGREES_PER_RECOIL_DELAY = 0.09;
    static final double AUTO_FIRE_SHARE = 0.6;
    static final double MOST_DRIFT_SHARE = 0.35;
    static final int LEAST_RECOIL_DELAY = 4;
    static final int MOST_RECOIL_DELAY = 40;

    static double climbDegrees(int recoilDelay, boolean autoFire) {
        int delay = Math.max(LEAST_RECOIL_DELAY, Math.min(MOST_RECOIL_DELAY, recoilDelay));
        double climb = delay * DEGREES_PER_RECOIL_DELAY;
        return autoFire ? climb * AUTO_FIRE_SHARE : climb;
    }

    static double driftDegrees(double climb, Random random) {
        return climb * MOST_DRIFT_SHARE * (2 * random.nextDouble() - 1);
    }

    private Kick() {}
}
