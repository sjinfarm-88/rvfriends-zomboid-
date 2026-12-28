package rvfriends.drivingview;

import java.util.Arrays;

/** Forced by Viewpoint: only its render thread knows where the camera is, and by then the main thread has given the
 *  frame's draws their flags. */
final class LeftOut {
    static final float ENTERS_WITHIN = 0.2f, LEAVES_BEYOND = 0.5f;
    private static final int[] NONE = {};

    private static volatile int[] decided = NONE;
    private static final int[] found = new int[Towed.LONGEST_TRAIN];

    static void decide(Box[] towed, float eyeX, float eyeY, float eyeZ) {
        int[] before = decided;
        int count = 0;
        if (Settings.HIDE_AROUND_CAMERA.get()) {
            for (Box box : towed) {
                float margin = has(before, box.vehicle) ? LEAVES_BEYOND : ENTERS_WITHIN;
                if (count < found.length && box.distanceOutside(eyeX, eyeY, eyeZ) <= margin) found[count++] = box.vehicle;
            }
        }
        if (Arrays.equals(before, 0, before.length, found, 0, count)) return;
        int[] now = count == 0 ? NONE : Arrays.copyOf(found, count);
        decided = now;
        Trace.leftOut(before, now);
    }

    static boolean isLeftOut(Box box) {
        return has(decided, box.vehicle);
    }

    static boolean has(int[] vehicles, int vehicle) {
        for (int each : vehicles) if (each == vehicle) return true;
        return false;
    }

    private LeftOut() {}
}
