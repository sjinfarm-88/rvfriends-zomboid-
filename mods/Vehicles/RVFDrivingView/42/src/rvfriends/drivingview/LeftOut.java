package rvfriends.drivingview;

import java.util.Arrays;

import viewpoint.render.ModelDraws;

/** A towed vehicle the third-person camera is inside is drawn as Viewpoint draws your hat in first person: shadow
 *  only. The render thread, which knows where the camera is, decides; the main thread applies it from its next frame. */
final class LeftOut {
    static final int NOT_TOWED = Integer.MIN_VALUE;
    static final float ENTERS_WITHIN = 0.2f, LEAVES_BEYOND = 0.5f;
    private static final int[] NONE = {};

    private static volatile int[] decided = NONE;
    private static final int[] found = new int[Towed.LONGEST_TRAIN];
    private static boolean leaving;

    static void decide(Box[] towed, float eyeX, float eyeY, float eyeZ) {
        int[] before = decided;
        int count = 0;
        if (Settings.HIDE_AROUND_CAMERA.get()) {
            for (Box box : towed) {
                float margin = has(before, box.vehicle) ? LEAVES_BEYOND : ENTERS_WITHIN;
                if (count < found.length && box.distance(eyeX, eyeY, eyeZ) <= margin) found[count++] = box.vehicle;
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

    static void drawing(int towedVehicle) {
        leaving = towedVehicle != NOT_TOWED && Settings.HIDE_AROUND_CAMERA.get() && has(decided, towedVehicle);
    }

    static int flags(int flags) {
        return leaving ? flags & ~ModelDraws.COLOUR : flags;
    }

    private static boolean has(int[] vehicles, int vehicle) {
        for (int each : vehicles) if (each == vehicle) return true;
        return false;
    }

    private LeftOut() {}
}
