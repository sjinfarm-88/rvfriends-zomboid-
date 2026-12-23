package rvfriends.roadphysics;

/** The figures of one car, in the game's metres. Wheels: front left, front right, rear left, rear right. */
final class CarSpec {
    static final float GRAVITY = 10f;

    float mass = 1300f;
    float frontShare = 0.55f;
    float height = 0.5f;
    final float[] x = new float[4];
    final float[] z = new float[4];
    float springRest = 0.364f;
    float springStiffness = 40f;
    float springIn = 3.83f;
    float springOut = 2.88f;
    /** Resistance to turning, kg m2: what the game's library uses, and what a real car of this size has. */
    float libraryYaw = 1500f;
    float realYaw = 1900f;
    float leanFront = 0.58f;
    float rearHold = 1.07f;
    boolean drivesFront;
    boolean drivesRear = true;
    float brakeFront = 0.62f;
    float brakeMost = 1.1f;
    float handbrakeMost = 0.55f;
    float brakeDelay = 0.18f;
    boolean antilock;
    float tireGrip = 1f;
    float dragArea = 0.95f;
    float steerMost = (float) Math.toRadians(33);

    void heavy() {
        brakeMost = 0.58f;
        handbrakeMost = 0.35f;
        brakeDelay = 0.55f;
        tireGrip = 0.86f;
        leanFront = 0.45f;
    }

    float base() {
        return (z[0] + z[1] - z[2] - z[3]) / 2f;
    }

    float track() {
        return (x[0] - x[1] + x[2] - x[3]) / 2f;
    }

    float weightAt() {
        return (z[2] + z[3]) / 2f + frontShare * base();
    }

    float standing(int wheel) {
        return mass * GRAVITY * (wheel < 2 ? frontShare : 1f - frontShare) / 2f;
    }

    float brakeShare(int wheel) {
        return (wheel < 2 ? brakeFront : 1f - brakeFront) / 2f;
    }

    boolean drives(int wheel) {
        return wheel < 2 ? drivesFront : drivesRear;
    }

    int drivenWheels() {
        return (drivesFront ? 2 : 0) + (drivesRear ? 2 : 0);
    }
}
