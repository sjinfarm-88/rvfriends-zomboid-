package rvfbodymodel;

import java.util.HashMap;

/** A push takes the points around it along, less the further away they are, so it makes a gentle slope and no dent. */
final class Spread {
    private static final float RADIUS = 0.0245f, SLOPE = 9f;
    private static final int WIDEST = 3;

    private final float[] p;
    private final boolean[] alone;
    private final HashMap<Long, int[]> cells = new HashMap<>();
    private final float[] most;
    private final double[] sum;

    Spread(float[] p, boolean[] ok, int[] first, boolean[] alone) {
        this.p = p;
        this.alone = alone;
        most = new float[first.length];
        sum = new double[first.length * 3];
        HashMap<Long, Integer> count = new HashMap<>();
        for (int v = 0; v < first.length; v++) if (ok[v] && first[v] == v && !alone[v]) count.merge(cell(v, 0, 0, 0), 1, Integer::sum);
        for (int v = 0; v < first.length; v++) {
            if (!ok[v] || first[v] != v || alone[v]) continue;
            long c = cell(v, 0, 0, 0);
            int left = count.merge(c, -1, Integer::sum);
            cells.computeIfAbsent(c, x -> new int[left + 1])[left] = v;
        }
    }

    /** amount and way: the push each point needs, changed in place. */
    void run(float[] amount, float[] way, float limit) {
        for (int v = 0; v < most.length; v++) {
            most[v] = 0;
            for (int k = v * 3; k < v * 3 + 3; k++) sum[k] = 0;
        }
        for (int u = 0; u < most.length; u++) {
            if (amount[u] < 1e-6f || alone[u]) continue;
            float need = Math.min(amount[u], limit), radius = Math.max(RADIUS, Math.min(WIDEST * RADIUS, SLOPE * amount[u]));
            int r = (int) Math.ceil(radius / RADIUS);
            for (int i = -r; i <= r; i++) for (int j = -r; j <= r; j++) for (int k = -r; k <= r; k++) {
                int[] near = cells.get(cell(u, i, j, k));
                if (near != null) for (int v : near) share(u, v, need, radius, way);
            }
        }
        for (int v = 0; v < most.length; v++) {
            if (most[v] <= 1e-6f || alone[v]) continue;
            double l = Math.sqrt(sum[v * 3] * sum[v * 3] + sum[v * 3 + 1] * sum[v * 3 + 1] + sum[v * 3 + 2] * sum[v * 3 + 2]);
            if (l < 1e-9) continue;
            amount[v] = most[v];
            for (int k = v * 3; k < v * 3 + 3; k++) way[k] = (float) (sum[k] / l);
        }
    }

    private void share(int u, int v, float need, float radius, float[] way) {
        float x = p[v * 3] - p[u * 3], y = p[v * 3 + 1] - p[u * 3 + 1], z = p[v * 3 + 2] - p[u * 3 + 2], d = (x * x + y * y + z * z) / (radius * radius);
        if (d >= 1) return;
        float part = need * (1 - d) * (1 - d);
        most[v] = Math.max(most[v], part);
        for (int k = 0; k < 3; k++) sum[v * 3 + k] += part * way[u * 3 + k];
    }

    private long cell(int v, int i, int j, int k) {
        return (long) (at(p[v * 3]) + i) << 26 | (long) (at(p[v * 3 + 1]) + j) << 13 | at(p[v * 3 + 2]) + k;
    }

    private static int at(float x) {
        return (int) Math.floor(x / RADIUS) + 4096;
    }
}
