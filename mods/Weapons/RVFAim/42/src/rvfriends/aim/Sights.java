package rvfriends.aim;

import viewpoint.input.CrosshairAim;
import viewpoint.input.Look;

/** For other mods, on the game's thread: the line a shot follows while a gun's sights are at the player's eye.
 *  Lengths are squares: x east, y south, z up, where a storey is 2.4494896. Everything given is finite. */
public final class Sights {
    private static final double[] eye = new double[3];

    public static boolean up() {
        return Aim.sightsAtEye() && CrosshairAim.camera(eye) && Double.isFinite(eye[0] + eye[1] + eye[2])
            && Double.isFinite(Aim.drawnRight() + Aim.drawnUp());
    }

    public static boolean line(double[] eyePlace, double[] unitDirection) {
        if (!up()) return false;
        double cosYaw = Math.cos(Look.yaw), sinYaw = Math.sin(Look.yaw), cosPitch = Math.cos(Look.pitch), sinPitch = Math.sin(Look.pitch);
        double right = Aim.drawnRight(), above = Aim.drawnUp();
        double x = cosYaw * cosPitch - sinYaw * right - cosYaw * sinPitch * above;
        double y = sinYaw * cosPitch + cosYaw * right - sinYaw * sinPitch * above;
        double z = sinPitch + cosPitch * above;
        double length = Math.sqrt(x * x + y * y + z * z);
        if (!(length > 0.5) || Double.isInfinite(length)) return false;
        System.arraycopy(eye, 0, eyePlace, 0, 3);
        unitDirection[0] = x / length;
        unitDirection[1] = y / length;
        unitDirection[2] = z / length;
        return true;
    }

    public static double zeroDistance() {
        return Trigger.twoHanded ? 300 : 25;
    }

    public static double extraSpreadRadians() {
        return 0;
    }

    private Sights() {}
}
