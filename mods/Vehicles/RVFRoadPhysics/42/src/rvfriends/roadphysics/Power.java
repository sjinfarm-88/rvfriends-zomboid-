package rvfriends.roadphysics;

/** Engine and gearbox of a car whose real figures we have: what reaches the road, which gear is in and how fast the engine turns. */
final class Power {
    private static final float TO_RPM = 60f / (2f * (float) Math.PI);
    private static final float COASTS_BELOW = 0.05f;
    private static final float DRAG = 0.06f;
    private static final float DRAG_FAST = 0.12f;
    private static final float WALKING = 0.5f;
    /** Spinning the wheels and the engine up costs push as if the car were heavier: a share of the car, and kg m2 per Nm of the engine's best torque. */
    private static final float WHEELS_COST = 0.04f;
    private static final float ENGINE_INERTIA = 0.0008f;
    private static final float MANUAL_LEAVES = 0.90f;
    private static final float AUTOMATIC_LEAVES = 0.84f;
    private static final float FRONT_DRIVE_SAVES = 0.05f;

    float[] torqueRpm = { 800, 2400, 4200, 5000 };
    float[] torque = { 175, 225, 200, 165 };
    float idle = 750f;
    float redline = 5000f;
    float bestRpm = 4200f;
    float[] ratios = { 3.4f, 2.05f, 1.31f, 1f, 0.79f };
    float reverse = 3.4f;
    float last = 3.45f;
    float wheelRadius = 0.32f;
    boolean automatic;
    boolean frontDrive;
    float strength = 1f;
    float carMass = 1400f;
    float shiftTime = 0.30f;

    /** -1 is reverse, 0 neutral. */
    int gear;
    float rpm = 750f;
    private float shifting;

    /** @return N at the road for all driven wheels together, + forward */
    float step(float speed, float gas, boolean backward, float dt) {
        choose(speed, gas, backward);
        shifting = Math.max(0f, shifting - dt);
        float ratio = (gear < 0 ? -reverse : gear > 0 ? ratios[gear - 1] : 0f) * last;
        float turned = speed * ratio * TO_RPM / wheelRadius;
        float free = idle + gas * 0.45f * (bestRpm - idle);
        float goal = Math.min(redline, Math.max(turned, free));
        rpm += (goal - rpm) * Math.min(1f, dt / 0.08f);
        if (gear == 0 || shifting > 0f && !automatic) return 0f;

        float pull = curve(goal) * strength * gas;
        if (gas < COASTS_BELOW && turned > idle) pull -= best() * (DRAG + DRAG_FAST * goal / redline) * (automatic ? 0.6f : 1f);
        if (turned >= redline) pull = Math.min(pull, 0f);
        if (automatic) pull *= 1f + 0.8f * Math.max(0f, 1f - Math.max(0f, turned) / Math.max(idle, goal));
        if (shifting > 0f) pull *= 0.5f;
        float engine = ENGINE_INERTIA * best() * ratio * ratio / (wheelRadius * wheelRadius) * (automatic ? 0.4f : 1f);
        float heavier = 1f + WHEELS_COST + engine / carMass;
        return pull * ratio * leaves() / wheelRadius / heavier;
    }

    private void choose(float speed, float gas, boolean backward) {
        if (backward && speed < WALKING) {
            gear = -1;
            return;
        }
        if (gear <= 0) {
            gear = gas > 0f || speed > WALKING ? 1 : 0;
            return;
        }
        if (shifting > 0f) return;
        float eager = 0.42f + 0.58f * gas;
        float upAt = idle + (bestRpm * 1.02f - idle) * eager;
        if (gear < ratios.length && turning(speed, gear) > upAt) shift(gear + 1);
        else if (gear > 1 && turning(speed, gear - 1) < upAt * 0.80f) shift(gear - 1);
    }

    private void shift(int to) {
        gear = to;
        shifting = automatic ? 0.25f : shiftTime;
    }

    private float turning(float speed, int inGear) {
        return speed * ratios[inGear - 1] * last * TO_RPM / wheelRadius;
    }

    float curve(float at) {
        int n = torqueRpm.length;
        if (at <= torqueRpm[0]) return torque[0];
        for (int i = 1; i < n; i++) {
            if (at <= torqueRpm[i]) {
                float share = (at - torqueRpm[i - 1]) / (torqueRpm[i] - torqueRpm[i - 1]);
                return torque[i - 1] + (torque[i] - torque[i - 1]) * share;
            }
        }
        return torque[n - 1];
    }

    private float leaves() {
        return (automatic ? AUTOMATIC_LEAVES : MANUAL_LEAVES) + (frontDrive ? FRONT_DRIVE_SAVES : 0f);
    }

    private float best() {
        float most = 0f;
        for (float t : torque) most = Math.max(most, t);
        return most;
    }
}
