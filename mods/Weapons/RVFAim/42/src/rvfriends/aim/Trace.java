package rvfriends.aim;

import java.util.Locale;

import org.joml.Vector3d;

import viewpoint.input.CrosshairAim;
import viewpoint.input.Look;

final class Trace {
    private static final int EVERY = 600;
    private static long total, most;
    private static int calls;
    private static boolean wasUp;
    private static double upFor, movingFor, longestFrame, climbed, crossed;

    static void shot(String gun, Cartridge cartridge, double climb, double raised, double right, double up) {
        Aim.say(String.format(Locale.ROOT,
            "shot: %s, %s, climb %.2f deg, raised %.2f, look %.4f %.4f, sights %.5f right %.5f up",
            gun, cartridge, climb, raised, Look.yaw, Look.pitch, right, up));
    }

    static void shotWentTo(double east, double south, double up, DrawnLine drawn) {
        double[] eye = new double[3];
        CrosshairAim.camera(eye);
        Vector3d way = new Vector3d(east - eye[0], south - eye[1], up - eye[2]);
        double far = way.length();
        double[] off = drawn.offFront(way.normalize());
        Aim.say(String.format(Locale.ROOT,
            "shot went %.3f deg from the drawn sight (%.3f right, %.3f up), %.3f deg from the barrel's line, %.1f squares far, "
                + "raised %.2f, sights drawn %.1f ms before",
            degrees(way, drawn.overFront), off[0], off[1], degrees(way, drawn.barrel), far, drawn.raised,
            (System.nanoTime() - drawn.nanos) * 1e-6));
    }

    private static double degrees(Vector3d one, Vector3d other) {
        return Math.toDegrees(one.angle(other));
    }

    /** After each drawn frame: when the sights came up or went down, and how a string of shots came to rest. */
    static void frame(double seconds, double raised, Recoil recoil) {
        if (!Settings.LOG.get()) return;
        boolean up = raised >= 1;
        if (raised > 0) upFor += seconds;
        if (up != wasUp && (up || raised == 0)) {
            Aim.say(up ? String.format(Locale.ROOT, "sights up after %.2f s", upFor) : "sights down");
            wasUp = up;
        }
        if (raised == 0) upFor = 0;
        climbed += recoil.turnUp();
        crossed += recoil.turnAcross();
        if (!recoil.resting()) {
            movingFor += seconds;
            longestFrame = Math.max(longestFrame, seconds);
        } else if (movingFor > 0) {
            Aim.say(String.format(Locale.ROOT, "still again after %.2f s: view %.2f deg up and %.2f right of where it was, longest frame %.0f ms",
                movingFor, Math.toDegrees(climbed), Math.toDegrees(crossed), longestFrame * 1e3));
            movingFor = longestFrame = climbed = crossed = 0;
        }
    }

    static void spent(long nanos) {
        total += nanos;
        most = Math.max(most, nanos);
        if (++calls < EVERY) return;
        if (Settings.LOG.get()) {
            Aim.say(String.format(Locale.ROOT, "cost: %.1f us a call, longest %.1f us, two calls a frame, three with a red dot", total / 1e3 / calls, most / 1e3));
        }
        total = most = calls = 0;
    }

    private Trace() {}
}
