package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

/** Forced by the game: its library rubs a body without wheels with almost four times its weight, so it is carried just clear of the road.
 * It also throws a box this light metres into the air when a car hits it, so its corners are held down. */
final class Skid {
    private static final float CLEAR = 0.06f;
    private static final float LETS_GO = 0.12f;
    private static final float STIFF = 1600f;
    private static final float DAMPED = 60f;
    private static final float MOST = 4f;
    private static final float CREEPS = 0.05f;
    private static final float HIGHEST = 0.5f;

    final Vector3f force = new Vector3f();
    final Vector3f torque = new Vector3f();
    private final Turning turning = new Turning();
    private final Vector3f arm = new Vector3f();
    private final Vector3f speed = new Vector3f();
    private final Vector3f push = new Vector3f();
    private final Vector3f lever = new Vector3f();
    private final Vector3f turned = new Vector3f();
    private final Vector3f turns = new Vector3f();
    private final Quaternionf back = new Quaternionf();
    private final float halfWide;
    private final float halfLong;
    private final float halfHigh;
    private final Vector3f middle;
    private final Vector3f spinPerPush;

    Skid(Vector3f size, Vector3f middle) {
        halfWide = size.x / 2f;
        halfLong = size.z / 2f;
        halfHigh = size.y / 2f;
        this.middle = new Vector3f(middle);
        spinPerPush = new Vector3f(spinPerPush(size.y, size.z), spinPerPush(size.x, size.z), spinPerPush(size.x, size.y));
    }

    private static float spinPerPush(float oneSide, float other) {
        return 12f / (oneSide * oneSide + other * other);
    }

    void step(Quaternionf q, float originHeight, float vx, float vUp, float vz, float mass, float rubs, float dt) {
        Vector3f spin = turning.step(q, dt);
        force.zero();
        torque.zero();
        float share = mass / 4f;
        float originToMiddle = q.transform(push.set(middle)).y;
        float under = q.transform(push.set(0f, 1f, 0f)).y > 0f ? -halfHigh : halfHigh;
        for (int corner = 0; corner < 4; corner++) {
            place(q, corner, under);
            float gap = originHeight + originToMiddle + arm.y;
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
        holdDown(q, originHeight + originToMiddle, under, vUp, spin, mass, dt);
    }

    private void holdDown(Quaternionf q, float middleHeight, float under, float vUp, Vector3f spin, float mass, float dt) {
        q.conjugate(back);
        turns.set(spin);
        float rises = vUp;
        for (int corner = 0; corner < 4; corner++) {
            place(q, corner, under);
            float room = Math.max(0f, HIGHEST - middleHeight - arm.y);
            lever.set(-arm.z, 0f, arm.x);
            float tooFast = rises + turns.dot(lever) - (float) Math.sqrt(2f * CarSpec.GRAVITY * room);
            if (tooFast <= 0f) continue;
            q.transform(back.transform(turned.set(lever)).mul(spinPerPush));
            float perKg = tooFast / (1f + turned.dot(lever));
            rises -= perKg;
            turns.fma(-perKg, turned);
            force.y -= perKg * mass / dt;
            torque.fma(-perKg * mass / dt, lever);
        }
    }

    private void place(Quaternionf q, int corner, float under) {
        q.transform(arm.set((corner & 1) == 0 ? halfWide : -halfWide, under, corner < 2 ? halfLong : -halfLong));
    }

    void forget() {
        turning.forget();
    }
}
