package rvfriends.recoil;

/** A shot's aim climb and its partial return, in degrees: exact exponential decays, so no frame time can make it grow. */
final class Climb {
    static final double RISE_SECONDS = 0.03;
    static final double RETURN_SECONDS = 0.3;
    static final double MOST_RISING = 8.0;
    static final double MOST_OWED = 12.0;
    static final double LONGEST_FRAME_SECONDS = 5.0;
    private static final double AT_REST = 0.002;

    private double kickedYaw, kickedPitch;
    private double risingYaw, risingPitch;
    private double owedYaw, owedPitch;
    private final Paid paidYaw = new Paid(), paidPitch = new Paid();
    private double shareReturned;
    private volatile boolean moving;

    double turnYaw, turnPitch;

    synchronized void kick(double yaw, double pitch, double shareReturned) {
        if (!Double.isFinite(yaw) || !Double.isFinite(pitch) || !(shareReturned >= 0 && shareReturned <= 1)) return;
        kickedYaw += yaw;
        kickedPitch += pitch;
        this.shareReturned = shareReturned;
        moving = true;
    }

    boolean moving() {
        return moving;
    }

    /** One frame; moved is how far the player turned the view since the last. False when there is nothing to turn. */
    synchronized boolean step(double seconds, double movedYaw, double movedPitch) {
        risingYaw = within(MOST_RISING, risingYaw + kickedYaw);
        risingPitch = within(MOST_RISING, risingPitch + kickedPitch);
        kickedYaw = kickedPitch = 0;
        if (!(seconds >= 0 && seconds <= LONGEST_FRAME_SECONDS)) return rest();

        owedYaw = paidYaw.apply(owedYaw, movedYaw);
        owedPitch = paidPitch.apply(owedPitch, movedPitch);

        double risen = shareGoneAfter(seconds, RISE_SECONDS);
        double upYaw = risingYaw * risen, upPitch = risingPitch * risen;
        risingYaw -= upYaw;
        risingPitch -= upPitch;
        owedYaw = within(MOST_OWED, owedYaw + upYaw * shareReturned);
        owedPitch = within(MOST_OWED, owedPitch + upPitch * shareReturned);

        double returned = shareGoneAfter(seconds, RETURN_SECONDS);
        double backYaw = owedYaw * returned, backPitch = owedPitch * returned;
        owedYaw -= backYaw;
        owedPitch -= backPitch;

        turnYaw = upYaw - backYaw;
        turnPitch = upPitch - backPitch;
        if (!Double.isFinite(turnYaw + turnPitch + risingYaw + risingPitch + owedYaw + owedPitch)) return rest();
        if (small(risingYaw) && small(risingPitch) && small(owedYaw) && small(owedPitch)) {
            risingYaw = risingPitch = owedYaw = owedPitch = 0;
            paidYaw.clear();
            paidPitch.clear();
            moving = false;
        }
        return true;
    }

    private boolean rest() {
        kickedYaw = kickedPitch = risingYaw = risingPitch = owedYaw = owedPitch = turnYaw = turnPitch = 0;
        paidYaw.clear();
        paidPitch.clear();
        moving = false;
        return false;
    }

    static double shareGoneAfter(double seconds, double decaySeconds) {
        return -Math.expm1(-seconds / decaySeconds);
    }

    /** The player's own turn against the kick pays off its return; turning back the other way owes it again. */
    static final class Paid {
        private double paidUp, paidDown;

        void clear() {
            paidUp = paidDown = 0;
        }

        double apply(double owed, double moved) {
            if (moved == 0 || !Double.isFinite(moved)) return owed;
            if (owed != 0 && Math.signum(moved) != Math.signum(owed)) {
                double pay = Math.copySign(Math.min(Math.abs(owed), Math.abs(moved)), owed);
                if (pay > 0) paidUp += pay; else paidDown -= pay;
                return owed - pay;
            }
            double paidThisWay = moved > 0 ? paidUp : paidDown;
            if (paidThisWay > 0) {
                double back = Math.min(paidThisWay, Math.abs(moved));
                if (moved > 0) paidUp -= back; else paidDown -= back;
                return owed + Math.copySign(back, moved);
            }
            return owed;
        }
    }

    private static double within(double limit, double value) {
        return Math.max(-limit, Math.min(limit, value));
    }

    private static boolean small(double value) {
        return Math.abs(value) < AT_REST;
    }
}
