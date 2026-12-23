package rvfriends.roadphysics;

import org.joml.Quaternionf;
import zombie.core.physics.Bullet;

/** Where a vehicle is and how it moves, straight from the game's physics library. x and y are the map's, less its offset. */
final class Motion {
    private static final int BODY = 10;
    private static final int WHEEL = 4;
    private static final int SPRING = 3;
    private static final float[] TOLD = new float[BODY + 1 + 4 * WHEEL];

    final Quaternionf turn = new Quaternionf();
    final float[] spring = new float[4];
    float x;
    float y;
    float height;
    float vx;
    float vUp;
    float vy;

    /** @return false for a vehicle that has just left the map: the library throws an error for one it doesn't know */
    boolean read(int vehicleId) {
        try {
            if (Bullet.getOwnVehiclePhysics(vehicleId, TOLD) != 0) return false;
        } catch (RuntimeException unknown) {
            return false;
        }
        x = TOLD[0];
        y = TOLD[1];
        height = TOLD[2];
        turn.set(TOLD[3], TOLD[4], TOLD[5], TOLD[6]);
        vx = TOLD[7];
        vUp = TOLD[8];
        vy = TOLD[9];
        for (int i = 0; i < Math.min(4, (int) TOLD[BODY]); i++) spring[i] = TOLD[BODY + 1 + i * WHEEL + SPRING];
        return true;
    }
}
