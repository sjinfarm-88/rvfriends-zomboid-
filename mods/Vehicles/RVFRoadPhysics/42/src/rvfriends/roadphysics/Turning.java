package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

/** Forced by the game: its library doesn't tell how fast a body turns. */
final class Turning {
    final Vector3f speed = new Vector3f();
    private final Quaternionf last = new Quaternionf();
    private final Quaternionf change = new Quaternionf();
    private boolean known;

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
