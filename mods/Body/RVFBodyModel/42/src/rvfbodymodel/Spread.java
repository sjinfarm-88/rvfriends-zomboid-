package rvfbodymodel;

import java.util.Arrays;
import java.util.HashMap;

/** A push takes the points around it along: less the further away they are, and less the further out they already stand, so that
 *  layers worn over each other draw closer and never change places. */
final class Spread {
    private static final float RADIUS = 0.0245f, SLOPE = 4f, SQUEEZE = 3f;
    private static final int WIDEST = 2;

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

    /** wish: how far each point itself has to go. out: how far it goes, once it follows the points around it too. */
    void run(float[] wish, float[] out) {
        Arrays.fill(most, 0f);
        Arrays.fill(sum, 0);
        for (int u = 0; u < most.length; u++) {
            float need = length(wish, u);
            if (need < 1e-6f || alone[u]) continue;
            float radius = Math.max(RADIUS, Math.min(WIDEST * RADIUS, SLOPE * need));
            int r = (int) Math.ceil(radius / RADIUS);
            for (int i = -r; i <= r; i++) for (int j = -r; j <= r; j++) for (int k = -r; k <= r; k++) {
                int[] near = cells.get(cell(u, i, j, k));
                if (near != null) for (int v : near) share(u, v, need, radius, wish);
            }
        }
        for (int v = 0; v < most.length; v++) {
            double l = Math.sqrt(sum[v * 3] * sum[v * 3] + sum[v * 3 + 1] * sum[v * 3 + 1] + sum[v * 3 + 2] * sum[v * 3 + 2]);
            for (int k = v * 3; k < v * 3 + 3; k++) out[k] = alone[v] ? wish[k] : l < 1e-9 ? 0f : (float) (sum[k] / l * most[v]);
        }
    }

    static float length(float[] of, int v) {
        return (float) Math.sqrt(of[v * 3] * of[v * 3] + of[v * 3 + 1] * of[v * 3 + 1] + of[v * 3 + 2] * of[v * 3 + 2]);
    }

    private void share(int u, int v, float need, float radius, float[] wish) {
        float x = p[v * 3] - p[u * 3], y = p[v * 3 + 1] - p[u * 3 + 1], z = p[v * 3 + 2] - p[u * 3 + 2], d = (x * x + y * y + z * z) / (radius * radius);
        if (d >= 1) return;
        float out = (x * wish[u * 3] + y * wish[u * 3 + 1] + z * wish[u * 3 + 2]) / need, room = 1 - Math.max(0f, out) / (SQUEEZE * need);
        if (room <= 0f) return;
        float part = need * (1 - d) * (1 - d) * room;
        most[v] = Math.max(most[v], part);
        for (int k = 0; k < 3; k++) sum[v * 3 + k] += part / need * wish[u * 3 + k];
    }

    private long cell(int v, int i, int j, int k) {
        return (long) (at(p[v * 3]) + i) << 26 | (long) (at(p[v * 3 + 1]) + j) << 13 | at(p[v * 3 + 2]) + k;
    }

    private static int at(float x) {
        return (int) Math.floor(x / RADIUS) + 4096;
    }
}
