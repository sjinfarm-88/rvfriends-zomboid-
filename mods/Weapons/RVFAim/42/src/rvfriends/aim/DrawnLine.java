package rvfriends.aim;

import org.joml.Vector3d;
import org.joml.Vector3f;

final class DrawnLine {
    final Vector3d overFront, barrel;
    final double raised;
    final long nanos;

    DrawnLine(Vector3f overFrontInView, Vector3f barrelInView, double raised, long nanos) {
        overFront = inWorld(overFrontInView);
        barrel = inWorld(barrelInView);
        this.raised = raised;
        this.nanos = nanos;
    }

    private static Vector3d inWorld(Vector3f drawn) {
        return new Vector3d(-drawn.x, -drawn.z, drawn.y).normalize();
    }

    double[] offFront(Vector3d way) {
        double level = Math.hypot(overFront.x, overFront.y);
        double right = (way.y * overFront.x - way.x * overFront.y) / level;
        double above = way.z * level - (way.x * overFront.x + way.y * overFront.y) / level * overFront.z;
        return new double[] {Math.toDegrees(Math.asin(right)), Math.toDegrees(Math.asin(above))};
    }
}
