package rvfriends.roadphysics;

import org.joml.Vector3f;

final class Crash {
    private static final float GROUP = 0.15f;
    private static final float SAME_CRASH = 2f;
    private static final float LEAST = 1f;
    private static final float QUARTER = (float) (Math.PI / 2);
    private static final float OVER_THE_EDGE = 0.6f * QUARTER;

    enum Hit { VEHICLE, WALL, TREE, GROUND }

    final Blow blow = new Blow();
    int number;
    boolean followUp;
    float pulse;
    int rolls;
    Hit hit;
    Object other;

    private float sinceFirst;
    private float sinceLast = Float.MAX_VALUE;
    private boolean open;
    private int side;

    void blow(Blow felt, Hit what, Object with) {
        if (!open) {
            open = true;
            followUp = sinceLast < SAME_CRASH;
            if (!followUp) {
                number++;
                if (onItsWheels()) rolls = 0;
            }
            blow.clear();
            sinceFirst = 0f;
        }
        if (felt.size() > blow.strongest) {
            hit = what;
            other = with;
        }
        blow.add(felt);
        pulse = sinceFirst;
        sinceLast = 0f;
    }

    boolean step(Vector3f left, Vector3f up, float dt) {
        countRolls(left, up);
        sinceLast = Math.min(1000f, sinceLast + dt);
        if (!open) return false;
        sinceFirst += dt;
        if (sinceFirst < GROUP) return false;
        open = false;
        pulse = Math.max(0.08f, pulse);
        return blow.size() >= LEAST;
    }

    boolean quiet() {
        return !open && sinceLast > SAME_CRASH;
    }

    private void countRolls(Vector3f left, Vector3f up) {
        float angle = (float) Math.atan2(left.y, up.y);
        int now = Math.floorMod(Math.round(angle / QUARTER), 4);
        if (now == side) return;
        float past = Math.abs(angle - side * QUARTER);
        past = Math.min(past, Math.abs(past - 4 * QUARTER));
        if (past < OVER_THE_EDGE) return;
        side = now;
        rolls++;
    }

    boolean onItsWheels() {
        return side == 0;
    }
}
