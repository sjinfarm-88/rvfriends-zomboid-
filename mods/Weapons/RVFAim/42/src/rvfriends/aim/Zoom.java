package rvfriends.aim;

final class Zoom {
    /** @return the field of view in which everything in the middle is this many times as large */
    static float narrowed(float fieldOfView, double times) {
        return (float) (2 * Math.atan(Math.tan(fieldOfView / 2) / times));
    }

    private Zoom() {}
}
