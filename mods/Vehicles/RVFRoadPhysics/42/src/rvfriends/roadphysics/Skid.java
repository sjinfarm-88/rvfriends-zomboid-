package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

/** A wreck without wheels, sliding on its corners. The library rubs with almost four times the weight, so the wreck is carried just clear of the road. */
final class Skid {
    private static final float CLEAR = 0.06f;
    private static final float LETS_GO = 0.12f;
    private static final float STIFF = 1600f;
    private static final float DAMPED = 60f;
    private static final float MOST = 4f;
    private static final float CREEPS = 0.05f;

    final Vector3f force = new Vector3f();
    final Vector3f torque = new Vector3f();
    private final Turning turning = new Turning();
    private final Vector3f arm = new Vector3f();
    private final Vector3f speed = new Vector3f();
    private final Vector3f push = new Vector3f();
    private final float halfWide;
    private final float halfLong;
    private final float halfHigh;
    private final Vector3f middle;

    Skid(Vector3f size, Vector3f middle) {
        halfWide = size.x / 2f;
        halfLong = size.z / 2f;
        halfHigh = size.y / 2f;
        this.middle = new Vector3f(middle);
    }

    /** above: how high the wreck's origin is over the ground */
    void step(Quaternionf q, float above, float vx, float vUp, float vz, float mass, float rubs, float dt) {
        Vector3f spin = turning.step(q, dt);
        force.zero();
        torque.zero();
        float share = mass / 4f;
        float originToMiddle = q.transform(push.set(middle)).y;
        float under = q.transform(push.set(0f, 1f, 0f)).y > 0f ? -halfHigh : halfHigh;
        for (int corner = 0; corner < 4; corner++) {
            q.transform(arm.set((corner & 1) == 0 ? halfWide : -halfWide, under, corner < 2 ? halfLong : -halfLong));
            float gap = above + originToMiddle + arm.y;
            if (gap > LETS_GO) continue;
            spin.cross(arm, speed).add(vx, vUp, vz);
            float carries = share * (CarSpec.GRAVITY + STIFF * (CLEAR - gap) - DAMPED * speed.y);
            carries = Math.max(0f, Math.min(MOST * share * CarSpec.GRAVITY, carries));
            float slides = (float) Math.hypot(speed.x, speed.z);
            float holds = slides < 1e-4f ? 0f : Math.min(rubs * carries * Math.min(1f, slides / CREEPS), 0.5f * share * slides / dt) / slides;
            push.set(-speed.x * holds, carries, -speed.z * holds);
            force.add(push);
            torque.add(arm.cross(push));
        }
    }

    void forget() {
        turning.forget();
    }
}
