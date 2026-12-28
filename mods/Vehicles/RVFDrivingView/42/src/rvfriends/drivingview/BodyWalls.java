package rvfriends.drivingview;

import java.util.Arrays;

import org.joml.Vector3f;

final class BodyWalls {
    private static final int SIGHTS = 40;
    private static final float SHARE_THAT_MEETS_A_WALL = 0.3f, DEPTH_OF_A_WALL = 0.04f, SHARE_THAT_STICKS_OUT = 0.1f;
    private static final float LEAST_BETWEEN_TWO_WALLS = 0.5f;

    final Vector3f low, high;

    BodyWalls(float[] triangles, Vector3f meshLow, Vector3f meshHigh) {
        low = new Vector3f(meshLow);
        high = new Vector3f(meshHigh);
        float deep = DEPTH_OF_A_WALL * Math.min(high.x - low.x, Math.min(high.y - low.y, high.z - low.z));
        for (int axis = 0; axis < 3; axis++) {
            float[] first = new float[SIGHTS * SIGHTS], last = new float[SIGHTS * SIGHTS];
            Arrays.fill(first, Float.POSITIVE_INFINITY);
            Arrays.fill(last, Float.NEGATIVE_INFINITY);
            for (int t = 0; t < triangles.length; t += 9) sight(axis, triangles, t, meshLow, meshHigh, first, last);
            for (int i = 0; i < last.length; i++) last[i] = -last[i];
            float near = outermostWall(first, deep, meshLow.get(axis)), far = -outermostWall(last, deep, -meshHigh.get(axis));
            if (far - near > LEAST_BETWEEN_TWO_WALLS * (high.get(axis) - low.get(axis))) {
                low.setComponent(axis, near);
                high.setComponent(axis, far);
            }
        }
    }

    private static void sight(int axis, float[] triangles, int t, Vector3f low, Vector3f high, float[] first, float[] last) {
        int across = (axis + 1) % 3, up = (axis + 2) % 3;
        double wide = SIGHTS / (double) (high.get(across) - low.get(across)), tall = SIGHTS / (double) (high.get(up) - low.get(up));
        double ax = (triangles[t + across] - low.get(across)) * wide - 0.5, ay = (triangles[t + up] - low.get(up)) * tall - 0.5;
        double bx = (triangles[t + 3 + across] - low.get(across)) * wide - 0.5, by = (triangles[t + 3 + up] - low.get(up)) * tall - 0.5;
        double cx = (triangles[t + 6 + across] - low.get(across)) * wide - 0.5, cy = (triangles[t + 6 + up] - low.get(up)) * tall - 0.5;
        double area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
        if (!(Math.abs(area) > 1e-9)) return;
        int fromX = whole(Math.ceil(Math.min(ax, Math.min(bx, cx)))), toX = whole(Math.floor(Math.max(ax, Math.max(bx, cx))));
        int fromY = whole(Math.ceil(Math.min(ay, Math.min(by, cy)))), toY = whole(Math.floor(Math.max(ay, Math.max(by, cy))));
        for (int y = fromY; y <= toY; y++) {
            for (int x = fromX; x <= toX; x++) {
                double ofA = ((bx - x) * (cy - y) - (cx - x) * (by - y)) / area;
                double ofB = ((cx - x) * (ay - y) - (ax - x) * (cy - y)) / area;
                double ofC = 1.0 - ofA - ofB;
                if (Math.min(ofA, Math.min(ofB, ofC)) < -1e-6) continue;
                float met = (float) (ofA * triangles[t + axis] + ofB * triangles[t + 3 + axis] + ofC * triangles[t + 6 + axis]);
                int at = y * SIGHTS + x;
                first[at] = Math.min(first[at], met);
                last[at] = Math.max(last[at], met);
            }
        }
    }

    private static int whole(double sight) {
        return (int) Math.max(0, Math.min(SIGHTS - 1, sight));
    }

    private static float outermostWall(float[] met, float deep, float otherwise) {
        Arrays.sort(met);
        int hits = 0;
        while (hits < met.length && met[hits] < Float.POSITIVE_INFINITY) hits++;
        int enough = Math.max(1, Math.round(hits * SHARE_THAT_MEETS_A_WALL));
        for (int i = 0, end = 0; i + enough <= hits; i++) {
            while (end < hits && met[end] <= met[i] + deep) end++;
            if (end - i >= enough) return met[i + Math.round((end - i) * SHARE_THAT_STICKS_OUT)];
        }
        return otherwise;
    }
}
