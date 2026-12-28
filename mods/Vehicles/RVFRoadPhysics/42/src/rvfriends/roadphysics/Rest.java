package rvfriends.roadphysics;

final class Rest {
    private static final float STILL = 0.1f;
    private static final float LONG_ENOUGH = 0.3f;

    private float stillFor;

    void step(float vx, float vUp, float vy, float dt) {
        stillFor = vx * vx + vUp * vUp + vy * vy < STILL * STILL ? stillFor + dt : 0f;
    }

    boolean lies() {
        return stillFor >= LONG_ENOUGH;
    }
}
