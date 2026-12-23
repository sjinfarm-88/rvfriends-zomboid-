package rvfriends.roadphysics;

import org.joml.Vector3f;

/** The pull of an electric winch, after the figures of a Warn M8000: strong when slow, weak when fast. */
final class Cable {
    static final float SHORTEST = 1.2f;
    static final float QUICKER = 5f;
    private static final float FEET_A_MINUTE = 0.00508f;
    private static final float[] SPEED = { 0f, 4.8f, 7.3f, 9.9f, 14.2f, 30.2f };
    private static final float[] SHARE = { 1f, 1f, 0.75f, 0.5f, 0.25f, 0f };
    private static final float[] AMPS = { 435f, 435f, 350f, 285f, 200f, 80f };
    private static final int HALVINGS = 14;

    final Vector3f pull = new Vector3f();
    float tension;
    float length;
    private final float strongest;

    Cable(float kg) {
        strongest = kg * CarSpec.GRAVITY;
    }

    /** The pull points from the load to the winch. @return false once it is reeled in */
    boolean step(End winch, End load, float dt) {
        winch.at.sub(load.at, pull);
        pull.y = 0f;
        length = pull.length();
        if (length <= SHORTEST) {
            tension = 0f;
            pull.zero();
            return false;
        }
        float reels = winch.apart(load);
        float moves = 1f / (1f / winch.mass + 1f / load.mass);
        float least = 0f;
        float most = strongest;
        for (int i = 0; i < HALVINGS; i++) {
            float middle = (least + most) / 2f;
            if (at(SHARE, reels + middle * dt / moves) * strongest > middle) least = middle;
            else most = middle;
        }
        tension = least;
        pull.mul(tension / length);
        return true;
    }

    float amps() {
        float share = tension / strongest;
        for (int i = 2; i < SHARE.length; i++) {
            if (share >= SHARE[i]) return AMPS[i] + (AMPS[i - 1] - AMPS[i]) * (share - SHARE[i]) / (SHARE[i - 1] - SHARE[i]);
        }
        return AMPS[AMPS.length - 1];
    }

    private static float at(float[] curve, float speed) {
        float real = speed / QUICKER / FEET_A_MINUTE;
        for (int i = 1; i < SPEED.length; i++) {
            if (real < SPEED[i]) return curve[i - 1] + (curve[i] - curve[i - 1]) * (real - SPEED[i - 1]) / (SPEED[i] - SPEED[i - 1]);
        }
        return 0f;
    }
}
