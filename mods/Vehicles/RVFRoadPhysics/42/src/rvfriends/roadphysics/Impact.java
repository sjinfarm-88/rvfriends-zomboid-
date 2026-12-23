package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

/** A blow changes a car's speed and turning together, and the ratio of the two says how far from the middle it landed. */
final class Impact {
    private static final float LEAST = 0.4f;
    private static final float LEAST_FROM_BELOW = 3f;

    final float halfWide;
    final float halfLong;
    private final float spinPerKg;

    final Blow felt = new Blow();

    private final Turning turning = new Turning();
    private final Vector3f lastTurning = new Vector3f();
    private final Vector3f lastSpeed = new Vector3f();
    private final Vector3f push = new Vector3f();
    private final Vector3f axis = new Vector3f();
    private int known;

    Impact(float wide, float lengthwise) {
        halfWide = wide / 2f;
        halfLong = lengthwise / 2f;
        spinPerKg = (wide * wide + lengthwise * lengthwise) / 12f;
    }

    /** ownX, ownY, ownZ: the speed the car's own tires gave it in the last step, m/s, which is no blow. */
    boolean step(Quaternionf q, float vx, float vy, float vz, float ownX, float ownY, float ownZ, float dt) {
        Vector3f spin = turning.step(q, dt);
        boolean hit = false;
        if (known > 1) {
            push.set(vx - lastSpeed.x - ownX, vy - lastSpeed.y - ownY, vz - lastSpeed.z - ownZ);
            felt.dvLeft = push.dot(q.transform(axis.set(1, 0, 0)));
            felt.dvFront = push.dot(q.transform(axis.set(0, 0, 1)));
            felt.dvUp = push.dot(q.transform(axis.set(0, 1, 0)));
            hit = Math.hypot(felt.dvLeft, felt.dvFront) > LEAST || felt.dvUp < -LEAST || felt.dvUp > LEAST_FROM_BELOW;
            if (hit) {
                felt.before = lastSpeed.length();
                place((spin.y - lastTurning.y) * spinPerKg);
            }
        }
        lastTurning.set(spin);
        lastSpeed.set(vx, vy, vz);
        known = Math.min(2, known + 1);
        return hit;
    }

    private void place(float twist) {
        float size = (float) Math.hypot(felt.dvLeft, felt.dvFront);
        if (size < LEAST) {
            felt.atLeft = felt.atFront = 0f;
            return;
        }
        float left = felt.dvLeft / size;
        float front = felt.dvFront / size;
        float arm = -twist / size;
        float throughLeft = clamp(arm * front, halfWide);
        float throughFront = clamp(-arm * left, halfLong);
        float back = Float.NEGATIVE_INFINITY;
        if (Math.abs(left) > 1e-3f) back = Math.max(back, (-Math.signum(left) * halfWide - throughLeft) / left);
        if (Math.abs(front) > 1e-3f) back = Math.max(back, (-Math.signum(front) * halfLong - throughFront) / front);
        felt.atLeft = clamp(throughLeft + back * left, halfWide);
        felt.atFront = clamp(throughFront + back * front, halfLong);
    }

    void forget() {
        known = 0;
        turning.forget();
    }

    private static float clamp(float value, float most) {
        return Math.max(-most, Math.min(most, value));
    }
}
