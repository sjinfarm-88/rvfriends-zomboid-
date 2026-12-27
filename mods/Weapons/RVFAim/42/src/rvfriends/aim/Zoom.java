package rvfriends.aim;

final class Zoom {
    static float narrowed(float fieldOfView, double times) {
        return (float) (2 * Math.atan(Math.tan(fieldOfView / 2) / times));
    }

    private Zoom() {}
}
