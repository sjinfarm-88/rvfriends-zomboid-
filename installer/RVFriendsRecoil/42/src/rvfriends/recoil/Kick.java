package rvfriends.recoil;

import java.util.Random;

/** How far one shot throws the aim, from the recoil delay the gun's script gives it and from its shooter. */
final class Kick {
    static final double DEGREES_PER_RECOIL_DELAY = 0.12;
    static final double RAPID_FIRE_SHARE = 0.6;
    static final double MOST_DRIFT_SHARE = 0.35;
    static final double LEAST_RECOIL_DELAY = 10;
    static final double MOST_RECOIL_DELAY = 40;

    static double climbDegrees(double recoilDelay, double shooterShare, boolean rapidFire) {
        double delay = Math.max(LEAST_RECOIL_DELAY, Math.min(MOST_RECOIL_DELAY, recoilDelay));
        double climb = delay * shooterShare * DEGREES_PER_RECOIL_DELAY;
        return rapidFire ? climb * RAPID_FIRE_SHARE : climb;
    }

    /** The game's own rule, in HandWeapon.getRecoilDelay, for what Aiming, Strength and a full other hand do. */
    static double shooterShare(int aiming, int strength, boolean otherHandFull) {
        double share = (1 - aiming / 40.0) * (1 - (2 * strength - 10) / 40.0);
        return otherHandFull ? share * 1.3 : share;
    }

    static boolean rapidFire(String fireMode) {
        return fireMode != null && (fireMode.endsWith("Auto") || fireMode.endsWith("Burst"));
    }

    static double driftDegrees(double climb, Random random) {
        return climb * MOST_DRIFT_SHARE * (2 * random.nextDouble() - 1);
    }

    private Kick() {}
}
