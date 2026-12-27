package rvfriends.aim;

final class Kick {
    static final double MOST_CLIMB = Math.toRadians(8);
    private static final double FLIP_PER_CLIMB_IN_HAND = 7.0 / 1.7, FLIP_PER_CLIMB_AT_SHOULDER = 2.2 / 0.8;

    final long nanos;
    final double climb, sideways, flip, push;

    Kick(long nanos, double climb, double sideways, double flip, double push) {
        this.nanos = nanos;
        this.climb = climb;
        this.sideways = sideways;
        this.flip = flip;
        this.push = push;
    }

    static Kick of(long nanos, double climbDegrees, boolean stock, Feel feel, double sideFromMinusOneToOne) {
        double climb = Math.min(MOST_CLIMB, Math.toRadians(Math.max(0, climbDegrees)));
        double flip = climb * (stock ? FLIP_PER_CLIMB_AT_SHOULDER : FLIP_PER_CLIMB_IN_HAND);
        return new Kick(nanos, climb, climb * feel.mostSideways * sideFromMinusOneToOne, Math.min(flip, Math.toRadians(15)),
            stock ? 0.02 : 0.035);
    }
}
