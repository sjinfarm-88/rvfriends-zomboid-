package rvfriends.aim;

enum Handling {
    LIGHT(0.18, 0.25, 0.07, 0.6),
    BALANCED(0.28, 0.42, 0.11, 0.8),
    HEAVY(0.45, 0.75, 0.17, 1.0);

    final double pistolSeconds, rifleSeconds, trailSeconds, trailShare;

    Handling(double pistolSeconds, double rifleSeconds, double trailSeconds, double trailShare) {
        this.pistolSeconds = pistolSeconds;
        this.rifleSeconds = rifleSeconds;
        this.trailSeconds = trailSeconds;
        this.trailShare = trailShare;
    }

    double raiseSeconds(boolean twoHanded, int aiming) {
        double skill = 1.25 - 0.05 * Math.max(0, Math.min(10, aiming));
        return (twoHanded ? rifleSeconds : pistolSeconds) * skill;
    }
}
