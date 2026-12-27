package rvfriends.roofeaves;

record Spot(float x, float y, float height, int square) {

    Spot moved(Side side, float out, float up) {
        return new Spot(x + side.direction.dx() * out, y + side.direction.dy() * out, height + up, square);
    }
}
