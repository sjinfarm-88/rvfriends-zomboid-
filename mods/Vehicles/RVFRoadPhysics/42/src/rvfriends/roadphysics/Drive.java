package rvfriends.roadphysics;

import org.joml.Quaternionf;
import org.joml.Vector3f;

/** What the road does to one car in one step of the physics. No game classes in here, so it can be tested outside the game. */
final class Drive {
    private static final float SETTLE = 0.12f;
    private static final float HALF_AIR = 0.6f;
    private static final double LOAD_LOSS = -0.12;
    /** The library never lets one spring push harder than this, N, so cars above 2400 kg drag their belly without help. */
    private static final float LIBRARY_SPRING_MOST = 6000f;
    /** Most cars lean about this much for each g of cornering, rad; softer springs than that get a sway bar. */
    private static final float LEAN_PER_G = 0.10f;
    private static final float SWAY_DAMPING = 0.05f;

    final CarSpec car;
    final Tire[] tires = { new Tire(), new Tire(), new Tire(), new Tire() };
    final Ground[] ground = { Ground.ASPHALT, Ground.ASPHALT, Ground.ASPHALT, Ground.ASPHALT };
    final float[] tread = { 1f, 1f, 1f, 1f };
    /** 0 is a new tire, 1 a bald one. */
    final float[] wear = new float[4];
    final float[] rain = new float[4];
    final float[] snow = new float[4];
    final float[] ice = new float[4];
    final float[] drag = new float[4];

    /** N at the road from the engine, for all driven wheels together. */
    float push;
    float pushMost = Float.MAX_VALUE;
    float brakeFront;
    float brakeRear;
    float handbrake;
    float steer;
    float steady;

    final Vector3f force = new Vector3f();
    final Vector3f torque = new Vector3f();
    final Vector3f front = new Vector3f();
    final Vector3f left = new Vector3f();
    final Vector3f up = new Vector3f();
    final float[] load = new float[4];
    final float[] peak = new float[4];
    float vFront;
    float vLeft;
    float spin;

    private final Turning turning = new Turning();
    /** Pull forward and to the left, m/s2, as the springs have felt it so far. */
    private float gain;
    private float bend;
    private final float[] lastSpring = new float[4];
    private float lastLean;
    private boolean known;

    Drive(CarSpec car) {
        this.car = car;
    }

    void step(Quaternionf q, float vx, float vy, float vz, float[] spring, float dt) {
        q.transform(front.set(0, 0, 1));
        q.transform(left.set(1, 0, 0));
        q.transform(up.set(0, 1, 0));
        vFront = vx * front.x + vy * front.y + vz * front.z;
        vLeft = vx * left.x + vy * left.y + vz * left.z;
        spin = turning.step(q, dt).dot(up);

        float cos = (float) Math.cos(steer);
        float sin = (float) Math.sin(steer);
        float weightAt = car.weightAt();
        float sumFront = 0f;
        float sumLeft = 0f;
        float yaw = 0f;
        for (int i = 0; i < 4; i++) {
            boolean steers = i < 2;
            load[i] = spring[i] < car.springRest - 0.002f && up.y > 0.5f ? load(i) : 0f;
            peak[i] = peak(i);
            float lever = car.z[i] - weightAt;
            float roadFront = vFront - spin * car.x[i];
            float roadLeft = vLeft + spin * lever;
            float along = steers ? roadFront * cos + roadLeft * sin : roadFront;
            float side = steers ? roadLeft * cos - roadFront * sin : roadLeft;

            Tire tire = tires[i];
            tire.step(along, side, load[i], car.mass / 4f, peak[i], ground[i].slide(snow[i], ice[i]), bend(i), pushOn(i), brakeOn(i), dt);

            float f = steers ? tire.forceAlong * cos - tire.forceSide * sin : tire.forceAlong;
            float l = steers ? tire.forceAlong * sin + tire.forceSide * cos : tire.forceSide;
            sumFront += f;
            sumLeft += l;
            yaw += l * lever - f * car.x[i];
        }
        float ease = dt / SETTLE;
        gain += (sumFront / car.mass - gain) * ease;
        bend += (sumLeft / car.mass - bend) * ease;
        sumFront -= HALF_AIR * car.dragArea * vFront * (float) Math.hypot(vFront, vLeft);

        force.zero().fma(sumFront, front).fma(sumLeft, left);
        torque.zero().fma(yaw * car.libraryYaw / car.realYaw, up).fma(-sumFront * car.height, left).fma(sumLeft * car.height, front);
        carry(spring, dt);
        sway(spring, dt);
        known = true;
    }

    private void carry(float[] spring, float dt) {
        for (int i = 0; i < 4; i++) {
            float pressed = car.springRest - spring[i];
            float speed = known ? (lastSpring[i] - spring[i]) / dt : 0f;
            lastSpring[i] = spring[i];
            if (load[i] <= 0f) continue;
            float full = car.mass * (car.springStiffness * pressed + (speed > 0f ? car.springIn : car.springOut) * speed);
            float missing = full - LIBRARY_SPRING_MOST;
            if (missing <= 0f) continue;
            force.fma(missing, up);
            torque.fma(missing * car.x[i], front).fma(-missing * car.z[i], left);
        }
    }

    private void sway(float[] spring, float dt) {
        float lean = 0f;
        float springs = 0f;
        boolean standing = true;
        for (int i = 0; i < 4; i++) {
            lean += (car.x[i] > 0f ? spring[i] : -spring[i]) / 2f / car.track();
            springs += car.springStiffness * car.mass * car.x[i] * car.x[i];
            standing &= load[i] > 0f;
        }
        float missing = car.mass * CarSpec.GRAVITY * car.height / LEAN_PER_G - springs;
        if (known && standing && missing > 0f) torque.fma(-missing * (lean + SWAY_DAMPING * (lean - lastLean) / dt), front);
        lastLean = lean;
    }

    /** Worked out from the car's own pull, because the library's capped springs can't tell for a heavy car. */
    private float load(int wheel) {
        boolean isFront = wheel < 2;
        float dive = car.mass * gain * car.height / car.base() / 2f;
        float lean = car.mass * bend * car.height / car.track() * (isFront ? car.leanFront : 1f - car.leanFront);
        return Math.max(0f, car.standing(wheel) + (isFront ? -dive : dive) + (car.x[wheel] > 0 ? -lean : lean));
    }

    private float peak(int wheel) {
        float even = car.mass * CarSpec.GRAVITY / 4f;
        float hold = wheel < 2 ? 1f : car.rearHold + steady;
        float speed = (float) Math.hypot(vFront, vLeft);
        return ground[wheel].peak(rain[wheel], snow[wheel], ice[wheel], speed, wear[wheel]) * tread[wheel] * car.tireGrip * hold
            * (float) Math.pow(Math.max(0.2f, load[wheel] / even), LOAD_LOSS);
    }

    private float pushOn(int wheel) {
        return car.drives(wheel) ? Math.max(-pushMost, Math.min(pushMost, push)) / car.drivenWheels() : 0f;
    }

    private float brakeOn(int wheel) {
        float weight = car.mass * CarSpec.GRAVITY;
        float pedal = (wheel < 2 ? brakeFront : brakeRear) * car.brakeMost * weight * car.brakeShare(wheel);
        float lever = wheel < 2 ? 0f : handbrake * car.handbrakeMost * weight / 2f;
        return pedal + lever + (ground[wheel].roll(snow[wheel]) + drag[wheel]) * load[wheel];
    }

    float bend(int wheel) {
        return ground[wheel].bend(snow[wheel], ice[wheel]);
    }

    void brake(float pedal) {
        brakeFront = brakeRear = pedal;
    }

    void forget() {
        turning.forget();
        known = false;
        gain = bend = 0f;
        for (Tire tire : tires) tire.forget();
    }
}
