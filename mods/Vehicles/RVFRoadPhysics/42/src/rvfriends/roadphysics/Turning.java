package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

/** Turning speed of a body, worked out from two steps, because the game's library doesn't tell it. */
final class Turning {
    final Vector3f speed = new Vector3f();
    private final Quaternionf last = new Quaternionf();
    private final Quaternionf change = new Quaternionf();
    private boolean known;

    /** rad/s about the world's axes. */
    Vector3f step(Quaternionf now, float dt) {
        if (known) {
            now.mul(change.set(last).conjugate(), change);
            float scale = (change.w < 0 ? -2f : 2f) / dt;
            speed.set(change.x * scale, change.y * scale, change.z * scale);
        } else {
            speed.zero();
        }
        last.set(now);
        known = true;
        return speed;
    }

    void forget() {
        known = false;
        speed.zero();
    }
}
