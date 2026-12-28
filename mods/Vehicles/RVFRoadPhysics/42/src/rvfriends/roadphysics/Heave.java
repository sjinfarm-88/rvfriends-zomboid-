package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

final class Heave {
    private static final float TURNING = 1.2f;
    private static final float STRENGTH = 1.6f;
    private static final float HOLDS_BACK = 0.35f;
    private static final float GRAVITY = 10f;
    private static final float STANDING = 0.97f;
    private static final float ON_ITS_ROOF = -0.7f;
    private static final float LONGEST = 10f;

    final Vector3f torque = new Vector3f();

    private final Turning turning = new Turning();
    private final Vector3f forward = new Vector3f();
    private final Vector3f left = new Vector3f();
    private final Vector3f up = new Vector3f();
    private final float strongest;
    private final float awayX;
    private final float awayY;
    private float direction;
    private float time;

    Heave(float mass, float wide, float awayX, float awayY) {
        strongest = STRENGTH * mass * GRAVITY * wide / 2f;
        this.awayX = awayX;
        this.awayY = awayY;
    }

    boolean step(Quaternionf q, float dt) {
        time += dt;
        Vector3f spin = turning.step(q, dt);
        q.transform(forward.set(0, 0, 1));
        q.transform(left.set(1, 0, 0));
        q.transform(up.set(0, 1, 0));
        torque.zero();
        if (up.y > STANDING || time > LONGEST) return false;
        if (direction == 0f || up.y > 0f) direction = way();
        float slower = 1f - spin.dot(forward) * direction / TURNING;
        torque.set(forward).mul(direction * strongest * Math.max(-HOLDS_BACK, Math.min(1f, slower)));
        return true;
    }

    private float way() {
        if (up.y < ON_ITS_ROOF) return forward.x * awayY - forward.z * awayX < 0f ? -1f : 1f;
        return left.y > 0f ? -1f : 1f;
    }

    boolean worked() {
        return up.y > STANDING;
    }
}
