package rvfriends.roadphysics;

import org.joml.Vector3f;

/** Puts the blows of one car together: hits that follow each other within a moment are one report, and reports close together one crash. */
final class Crash {
    private static final float GROUP = 0.15f;
    private static final float SAME_CRASH = 2f;
    private static final float LEAST = 1f;
    private static final float QUARTER = (float) (Math.PI / 2);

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

    /** Quarter turns about the car's length: 0 on its wheels, 1 and 3 on a side, 2 on its roof. */
    private void countRolls(Vector3f left, Vector3f up) {
        float angle = (float) Math.atan2(left.y, up.y);
        int now = Math.floorMod(Math.round(angle / QUARTER), 4);
        if (now == side) return;
        // half a quarter more than needed keeps a car that rocks on an edge from counting again and again
        float past = Math.abs(angle - side * QUARTER);
        past = Math.min(past, Math.abs(past - 4 * QUARTER));
        if (past < 0.6f * QUARTER) return;
        side = now;
        rolls++;
    }

    boolean onItsWheels() {
        return side == 0;
    }
}
