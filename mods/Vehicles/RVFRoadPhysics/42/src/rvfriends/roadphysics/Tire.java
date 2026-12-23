package rvfriends.roadphysics;

/** One tire on the road: how far its rubber is bent, and the force that gives. */
final class Tire {
    /** Metres a tire rolls until a new slip angle is fully felt. */
    private static final float RELAX = 0.40f;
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

    /** Speeds in m/s along the wheel and to its left, `load` and forces in N, `share` in kg, `bend` the slip angle of the best grip in rad. */
    void step(float vAlong, float vSide, float load, float share, float peak, float slide, float bend, float drive, float brake, float dt) {
        locked = false;
        spinning = false;
        if (load <= 0f || peak <= 0f) {
            forget();
            return;
        }
        float grip = peak * load;
        float best = RELAX * bend;
        side = clamp((side + vSide * dt) / (1f + Math.abs(vAlong) * dt / RELAX), 8f * best);
        bent = Math.min(1f, Math.abs(side) / best);

        float want = drive;
        if (brake > 0f && Math.abs(drive) < brake) {
            float speed = (float) Math.hypot(vAlong, vSide);
            if (brake >= grip && speed > LOCKS_FROM) {
                lock(vAlong / speed, vSide / speed, grip * slide, brake / grip);
                return;
            }
            float most = Math.min(brake, grip);
            along = clamp(along + vAlong * dt, most / (HOLD * share));
            want = clamp(drive - (HOLD * along + CALM * vAlong) * share, most);
        } else {
            along = 0f;
        }

        float standstill = Math.max(0f, 1f - Math.abs(vAlong) / 3f) * CALM * share * vSide;
        float sideways = clamp(curve(side / best, slide) * grip + standstill, grip);
        float asked = want / grip;
        if (Math.abs(asked) >= 1f) {
            spinning = true;
            used = Math.abs(asked);
            forceAlong = Math.signum(want) * grip * slide;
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

    static float curve(float slip, float slide) {
        float a = Math.abs(slip);
        float y = a <= 1f ? a * (1.5f - 0.5f * a * a) : slide + (1f - slide) / (1f + 0.35f * (a - 1f) * (a - 1f));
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
