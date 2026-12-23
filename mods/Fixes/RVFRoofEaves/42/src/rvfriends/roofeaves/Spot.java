package rvfriends.roofeaves;

/** Where a model stands, in Viewpoint's own numbers: squares within the chunk, height in squares, and the square that lights it. */
record Spot(float x, float y, float height, int square) {

    Spot moved(Side side, float out, float up) {
        return new Spot(x + side.direction.dx() * out, y + side.direction.dy() * out, height + up, square);
    }
}
