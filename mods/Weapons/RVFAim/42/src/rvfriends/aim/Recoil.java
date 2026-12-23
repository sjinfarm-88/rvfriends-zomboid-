package rvfriends.aim;

import java.util.concurrent.atomic.AtomicReferenceArray;

/** Turns kicks into motion of the view and of the drawn gun. Kicks come from the game's thread; the rest belongs to the
 *  thread that draws. */
final class Recoil {
    static final double VIEW_HALF_LIFE = 0.16, FLIP_HALF_LIFE = 0.11, PUSH_HALF_LIFE = 0.10;
    static final double BURST_ENDS_AFTER = 0.45, KEPT_RISES_IN = 0.035;
    static final double LONGEST_STEP = 2.0;
    private static final int ROOM = 32;

    private final AtomicReferenceArray<Kick> waiting = new AtomicReferenceArray<>(ROOM);
    private volatile int written;
    private int read;

    private final Spring up = new Spring(VIEW_HALF_LIFE), across = new Spring(VIEW_HALF_LIFE);
    private final Spring flip = new Spring(FLIP_HALF_LIFE), push = new Spring(PUSH_HALF_LIFE);
    private double keptUp, keptAcross;
    private double turnedUp, turnedAcross;
    private double sinceShot = Double.POSITIVE_INFINITY;
    private int shotsInBurst;
    private long at;
    private boolean timed;

    void add(Kick kick) {
        waiting.set(written % ROOM, kick);
        written++;
    }

    /** Moves everything on to this moment. After it, {@link #turnUp} and {@link #turnAcross} say how far to turn the view. */
    void advance(long nanos, boolean stopped, Feel feel) {
        turnedUp = turnedAcross = 0;
        double gap = timed ? (nanos - at) * 1e-9 : 0;
        boolean noTimePassed = stopped || !(gap >= 0) || gap > LONGEST_STEP;
        long from = noTimePassed ? nanos : at;
        if (written - read > ROOM) read = written - ROOM;
        while (read != written) {
            Kick kick = waiting.getAndSet(read % ROOM, null);
            read++;
            if (kick == null) continue;
            long when = Math.max(from, Math.min(nanos, kick.nanos));
            pass((when - from) * 1e-9);
            from = when;
            strike(kick, feel);
        }
        pass((nanos - from) * 1e-9);
        at = nanos;
        timed = true;
    }

    private void strike(Kick kick, Feel feel) {
        shotsInBurst = sinceShot > BURST_ENDS_AFTER ? 1 : shotsInBurst + 1;
        sinceShot = 0;
        double size = shotsInBurst > Feel.LONG_BURST_AFTER ? feel.longBurst : 1;
        up.strike(kick.climb * size * feel.shareReturned);
        across.strike(kick.sideways * size * feel.shareReturned);
        keptUp += kick.climb * size * (1 - feel.shareReturned);
        keptAcross += kick.sideways * size * (1 - feel.shareReturned);
        flip.strike(kick.flip * size);
        push.strike(kick.push * size);
    }

    private void pass(double seconds) {
        if (seconds <= 0) return;
        double upBefore = up.x, acrossBefore = across.x;
        up.advance(seconds);
        across.advance(seconds);
        flip.advance(seconds);
        push.advance(seconds);
        double risen = -Math.expm1(-seconds / KEPT_RISES_IN);
        turnedUp += up.x - upBefore + keptUp * risen;
        turnedAcross += across.x - acrossBefore + keptAcross * risen;
        keptUp = tiny(keptUp * (1 - risen));
        keptAcross = tiny(keptAcross * (1 - risen));
        sinceShot += seconds;
    }

    /** What the player turns against the kick is taken off the return, so the return never pulls past their aim. */
    void playerTurned(double turnedUpByHand, double turnedAcrossByHand) {
        if (turnedUpByHand * up.x < 0) up.takeFromReturn(Math.abs(turnedUpByHand));
        if (turnedAcrossByHand * across.x < 0) across.takeFromReturn(Math.abs(turnedAcrossByHand));
    }

    float turnUp() {
        return (float) turnedUp;
    }

    float turnAcross() {
        return (float) turnedAcross;
    }

    double flip() {
        return flip.x;
    }

    double push() {
        return Math.max(0, push.x);
    }

    boolean resting() {
        return read == written && up.x == 0 && up.v == 0 && across.x == 0 && across.v == 0 && flip.x == 0 && flip.v == 0
            && push.x == 0 && push.v == 0 && keptUp == 0 && keptAcross == 0;
    }

    void rest() {
        read = written;
        up.rest();
        across.rest();
        flip.rest();
        push.rest();
        keptUp = keptAcross = 0;
        sinceShot = Double.POSITIVE_INFINITY;
    }

    private static double tiny(double value) {
        return Math.abs(value) < 1e-9 || !Double.isFinite(value) ? 0 : value;
    }
}
