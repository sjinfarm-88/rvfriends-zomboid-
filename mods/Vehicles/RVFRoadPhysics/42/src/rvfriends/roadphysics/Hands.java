package rvfriends.roadphysics;

/** A key is only on or off, so this steers and brakes the way a steady driver would: quickly, but not past what the tires can take. */
final class Hands {
    private static final float WALKING = 2f;
    private static final float BRAKES_STRAIGHT = 0.89f;
    private static final float BRAKES_TURNING = 0.72f;
    private static final float ANTILOCK = 0.95f;
    private static final float CALM = 0.55f;

    float help = 0.7f;
    float steer;
    float gas;
    float brake;
    /** Seconds left in which the handbrake says that the slide is wanted. */
    private float play;
    private float keep = Float.MAX_VALUE;

    /** turn: -1 to 1, + to the left. gasKey and brakeKey: 0 to 1. */
    void step(Drive drive, float turn, float gasKey, float brakeKey, float dt) {
        play = drive.handbrake > 0f ? 0.6f : Math.max(0f, play - dt);
        float loose = drive.vFront < WALKING ? steerSlowly(drive, turn, dt) : steer(drive, turn, dt);
        gas = ease(gas, gasKey * liftOff(drive, turn), dt, 0.25f, 0.15f);
        brake = ease(brake, brakeKey, dt, drive.car.brakeDelay, 0.10f);
        drive.steer = steer;
        drive.steady = 0.10f * help;
        pedals(drive, turn, loose);
    }

    /** In a tight turn a driver keeps the speed instead of flooring it, so that a U-turn stays as small as the car can make it. */
    private float liftOff(Drive drive, float turn) {
        CarSpec car = drive.car;
        float side = 0f;
        float grip = 1f;
        for (int i = 0; i < 2; i++) {
            side += Math.abs(drive.tires[i].forceSide);
            grip += drive.peak[i] * drive.load[i];
        }
        float circle = car.base() / (float) Math.tan(car.steerMost);
        float calm = (float) Math.sqrt(CALM * (drive.peak[0] + drive.peak[1]) / 2f * CarSpec.GRAVITY * circle);
        if (turn == 0f || play > 0f) keep = Float.MAX_VALUE;
        else if (keep == Float.MAX_VALUE) keep = Math.max(calm, drive.vFront);
        float tight = clamp01((side / grip - 0.45f) / 0.3f) * Math.min(1f, help * 1.5f);
        return 1f - tight * clamp01(drive.vFront - keep + 0.5f);
    }

    private float steerSlowly(Drive drive, float turn, float dt) {
        float backing = Math.min(1f, Math.max(0f, -drive.vFront - WALKING) / 8f);
        turnWheels(turn * drive.car.steerMost * (1f - 0.7f * backing), (float) Math.toRadians(100), drive.car.steerMost, dt);
        return 0f;
    }

    private float steer(Drive drive, float turn, float dt) {
        CarSpec car = drive.car;
        float path = (float) Math.atan2(drive.vLeft + drive.spin * (car.z[0] - car.weightAt()), drive.vFront);
        float hang = (float) Math.atan2(drive.vLeft - drive.spin * (car.weightAt() - car.z[2]), drive.vFront);
        float bend = drive.bend(0);
        float best = bend * (0.80f + 0.45f * (1f - help));
        float loose = play > 0f ? 0f : Math.max(0f, Math.abs(hang) / drive.bend(2) - 0.8f);
        float want;
        if (turn == 0f) {
            float save = Math.abs(hang) / drive.bend(2) - 0.35f;
            want = play > 0f ? 0f : path * clamp01(save * (1f + 2f * help));
        } else {
            float mild = turn * best * Math.max(-0.4f, 1f - loose * 2.2f * help);
            float moving = Math.min(1f, (drive.vFront - WALKING) / 3f);
            want = turn * car.steerMost + (path + mild - turn * car.steerMost) * moving;
        }
        float most = Math.min(car.steerMost, Math.abs(path) + best);
        float quick = Math.max((float) Math.toRadians(14), most / 0.35f);
        if (turn == 0f || turn * steer < 0f) quick *= 1.7f;
        if (loose > 0f) quick = Math.max(quick, (float) Math.toRadians(60 + 120 * help));
        turnWheels(want, quick, car.steerMost, dt);
        return loose;
    }

    private void turnWheels(float want, float quick, float most, float dt) {
        float goal = Math.max(-most, Math.min(most, want));
        steer += Math.max(-quick * dt, Math.min(quick * dt, goal - steer));
    }

    private void pedals(Drive drive, float turn, float loose) {
        CarSpec car = drive.car;
        float holdFront = 1f;
        float holdRear = 1f;
        float room = Float.MAX_VALUE;
        for (int i = 0; i < 4; i++) {
            float grip = drive.peak[i] * drive.load[i];
            float full = car.brakeMost * car.mass * CarSpec.GRAVITY * car.brakeShare(i);
            float corner = Math.min(0.9f, Math.abs(drive.tires[i].forceSide) / Math.max(1f, grip));
            float safe = grip * (float) Math.sqrt(1f - corner * corner) / Math.max(1f, full);
            if (i < 2) holdFront = Math.min(holdFront, (car.antilock ? ANTILOCK : turn == 0f ? BRAKES_STRAIGHT : BRAKES_TURNING) * safe);
            else holdRear = Math.min(holdRear, (0.85f - 0.45f * corner) * safe);
            if (car.drives(i)) room = Math.min(room, grip * Math.max(0.06f, 0.95f * (1f - drive.tires[i].bent * (0.5f + 0.5f * help))));
        }
        float careful = car.antilock ? 1f : Math.min(1f, help * 1.5f);
        drive.brakeFront = brake * (1f + (Math.max(0.04f, holdFront) - 1f) * careful);
        drive.brakeRear = brake * (1f + (Math.max(0.03f, holdRear) - 1f) * careful);
        drive.pushMost = room * car.drivenWheels() * (1f + 0.6f * (1f - help)) * Math.max(0f, 1f - loose * 2f * help) + (1f - Math.min(1f, help * 1.5f)) * 1e6f;
    }

    private static float ease(float now, float goal, float dt, float up, float down) {
        return goal > now ? Math.min(goal, now + dt / up) : Math.max(goal, now - dt / down);
    }

    private static float clamp01(float value) {
        return Math.max(0f, Math.min(1f, value));
    }
}
