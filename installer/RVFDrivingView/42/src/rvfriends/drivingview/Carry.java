package rvfriends.drivingview;

import java.util.Arrays;

import viewpoint.core.Frame;
import viewpoint.render.RenderClock;

/** Viewpoint draws more often than the game steps and places every vehicle between its last steps. This places the
 *  look-back camera with the same sums (SceneDrawer.landed and carried), so it stays fixed to the vehicle as drawn. */
final class Carry {
    private static final float[] missed = new float[6];
    private static float shareOfStep = 1f;
    private static boolean lookingBack;

    static void betweenSteps(float share) {
        shareOfStep = Float.isFinite(share) ? share : 1f;
    }

    static void drawn(Frame frame, float[] eye, float[] direction) {
        Ride ride = LookBack.ride(frame.number);
        if (ride == null) return;
        lookingBack = true;
        move(ride, shareOfStep, RenderClock.landing(), RenderClock.landed(), RenderClock.kept(), eye, direction);
    }

    static boolean lookBackPlacedSinceLastAsked() {
        boolean placed = lookingBack;
        lookingBack = false;
        return placed;
    }

    static void move(Ride ride, float share, float landing, float landedShare, float kept, float[] eye, float[] direction) {
        if (ride.starts) Arrays.fill(missed, 0f);
        for (int i = 0; i < 6; i++) {
            float last = ride.last[i], earlier = ride.earlier[i];
            float carried = share >= 0f ? last * (1f - share) : last + (earlier - last) * -share;
            if (!Float.isNaN(landing)) missed[i] = last + (last - earlier) * (landing - 1f) + missed[i] * kept - carried;
            float moved = carried + missed[i] * landedShare;
            if (i < 3) eye[i] += moved;
            else direction[i - 3] += moved;
        }
        float length = (float) Math.sqrt(direction[0] * direction[0] + direction[1] * direction[1] + direction[2] * direction[2]);
        if (length > 1e-6f) {
            direction[0] /= length;
            direction[1] /= length;
            direction[2] /= length;
        }
    }

    private Carry() {}
}
