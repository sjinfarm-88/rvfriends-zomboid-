package rvfriends.roadphysics;

final class Tire {
    private static final float RELAXATION_LENGTH = 0.40f;
    private static final float HOLD = 400f;
    private static final float CALM = 30f;
    private static final float LOCKS_FROM = 0.7f;
    private static final float SPINNING_GUIDES = 0.35f;

    float forceAlong;
    float forceSide;
    float used;
    float bent;
    boolean locked;
    boolean spinning;

    private float side;
    private float along;

    void step(float vAlong, float vSide, float load, float carriedKg, float peak, float slidingShare, float bestSlip, float drive, float brake, float dt) {
        locked = false;
        spinning = false;
        if (load <= 0f || peak <= 0f) {
            forget();
            return;
        }
        float grip = peak * load;
        float best = RELAXATION_LENGTH * bestSlip;
        side = clamp((side + vSide * dt) / (1f + Math.abs(vAlong) * dt / RELAXATION_LENGTH), 8f * best);
        bent = Math.min(1f, Math.abs(side) / best);

        float want = drive;
        if (brake > 0f && Math.abs(drive) < brake) {
            float speed = (float) Math.hypot(vAlong, vSide);
            if (brake >= grip && speed > LOCKS_FROM) {
                lock(vAlong / speed, vSide / speed, grip * slidingShare, brake / grip);
                return;
            }
            float most = Math.min(brake, grip);
            along = clamp(along + vAlong * dt, most / (HOLD * carriedKg));
            want = clamp(drive - (HOLD * along + CALM * vAlong) * carriedKg, most);
        } else {
            along = 0f;
        }

        float standstill = Math.max(0f, 1f - Math.abs(vAlong) / 3f) * CALM * carriedKg * vSide;
        float sideways = clamp(curve(side / best, slidingShare) * grip + standstill, grip);
        float asked = want / grip;
        if (Math.abs(asked) >= 1f) {
            spinning = true;
            used = Math.abs(asked);
            forceAlong = Math.signum(want) * grip * slidingShare;
            forceSide = -sideways * SPINNING_GUIDES;
            return;
        }
        forceAlong = want;
        forceSide = -sideways * (float) Math.sqrt(1f - asked * asked);
        used = (float) Math.hypot(asked, side / best);
    }

    private void lock(float directionAlong, float directionSide, float drag, float asked) {
        locked = true;
        used = asked;
        forceAlong = -drag * directionAlong;
        forceSide = -drag * directionSide;
    }

    static float curve(float slip, float slidingShare) {
        float a = Math.abs(slip);
        float y = a <= 1f ? a * (1.5f - 0.5f * a * a) : slidingShare + (1f - slidingShare) / (1f + 0.35f * (a - 1f) * (a - 1f));
        return slip < 0f ? -y : y;
    }

    void forget() {
        side = along = forceAlong = forceSide = used = bent = 0f;
        locked = spinning = false;
    }

    private static float clamp(float value, float most) {
        return Math.max(-most, Math.min(most, value));
    }
}
