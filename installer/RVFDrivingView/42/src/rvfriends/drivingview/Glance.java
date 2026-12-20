package rvfriends.drivingview;

/** One key, two ways: a tap switches the look on until the next tap, holding it down looks for as long as it is held. */
final class Glance {
    static final long TAP_NANOS = 250_000_000L;

    private boolean on, wasDown, switchedOnByThisPress;
    private long pressedNanos;

    boolean update(boolean down, long nanos) {
        if (down && !wasDown) {
            pressedNanos = nanos;
            switchedOnByThisPress = !on;
            on = true;
        }
        boolean tapThatSwitchedOn = switchedOnByThisPress && nanos - pressedNanos < TAP_NANOS;
        if (!down && wasDown && !tapThatSwitchedOn) on = false;
        wasDown = down;
        return on;
    }

    void reset() {
        on = wasDown = switchedOnByThisPress = false;
    }
}
