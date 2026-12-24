package rvfbodymodel;

import java.util.Arrays;
import java.util.HashMap;

/** Plates, straps and relief keep their form: every point moves and bends as its neighbourhood does, instead of going its own way. */
final class Neighbours {
    private static final float WIDTH = 0.0109f, REACH = 2.5f * WIDTH, SPOT = WIDTH / 2;
    private static final int MOST_COUNTED = 6, LEAST_SPOTS = 4;

    private final int[] first;
    private final int nb;
    /** 1 for a point that follows its neighbourhood, down to 0 on the fingers, which stand too close together. */
    private final float[] bound;
    private final int[] spot;
    private int[] members;
    private final float[] middle;
    /** near[start[v]] to near[start[v + 1]] are the spots around point v. */
    private final int[] start;
    private int[] near = new int[1 << 14];
    private float[] share = new float[1 << 14];

    private Neighbours(Garments.Body body, float[] p, boolean[] ok, float[] profile, int[] first) {
        this.first = first;
        nb = body.bones.length;
        int n = first.length;
        bound = new float[n];
        for (int v = 0; v < n; v++) if (ok[v]) bound[v] = (float) Math.max(0, 1 - 2 * FingerParts.onFingers(body, profile, v));
        spot = spots(p, ok, profile);
        middle = means(p, 3);
        start = new int[n + 1];
    }

    /** p: where the garment sits on the game's body. Null when out of time. */
    static Neighbours of(Garments.Body body, float[] p, boolean[] ok, float[] profile, int[] first, long deadline) {
        Neighbours out = new Neighbours(body, p, ok, profile, first);
        return out.find(p, profile, deadline) ? out : null;
    }

    /** One spot for all points of a small cell that hang on the same bone. */
    private int[] spots(float[] p, boolean[] ok, float[] profile) {
        HashMap<Long, Integer> known = new HashMap<>();
        int[] out = new int[first.length];
        members = new int[first.length];
        Arrays.fill(out, -1);
        for (int v = 0; v < out.length; v++) {
            if (!ok[v] || first[v] != v) continue;
            int top = 0;
            for (int b = 1; b < nb; b++) if (profile[v * nb + b] > profile[v * nb + top]) top = b;
            int s = known.size();
            Integer have = known.putIfAbsent(cell(p, v, SPOT, 0, 0, 0) * nb + top, s);
            out[v] = have == null ? s : have;
            members[out[v]]++;
        }
        members = Arrays.copyOf(members, known.size());
        return out;
    }

    private float[] means(float[] values, int width) {
        float[] out = new float[members.length * width];
        for (int v = 0; v < spot.length; v++) if (spot[v] >= 0) for (int k = 0; k < width; k++) out[spot[v] * width + k] += values[v * width + k];
        for (int s = 0; s < members.length; s++) for (int k = 0; k < width; k++) out[s * width + k] /= members[s];
        return out;
    }

    private boolean find(float[] p, float[] profile, long deadline) {
        float[] mine = unit(profile), theirs = unit(means(mine, nb));
        HashMap<Long, int[]> cells = new HashMap<>();
        for (int s = 0; s < members.length; s++) {
            int add = s;
            cells.merge(cell(middle, s, WIDTH, 0, 0, 0), new int[]{s}, (a, b) -> {
                int[] c = Arrays.copyOf(a, a.length + 1);
                c[a.length] = add;
                return c;
            });
        }
        int at = 0, r = (int) Math.ceil(REACH / WIDTH);
        for (int v = 0; v < spot.length; v++) {
            start[v] = at;
            if ((v & 255) == 0 && WorkClock.now() > deadline) return false;
            if (spot[v] < 0 || bound[v] <= 0f) continue;
            for (int i = -r; i <= r; i++) for (int j = -r; j <= r; j++) for (int k = -r; k <= r; k++) {
                int[] some = cells.get(cell(p, v, WIDTH, i, j, k));
                if (some != null) for (int s : some) at = add(at, v, s, p, mine, theirs);
            }
            if (at - start[v] < LEAST_SPOTS) at = start[v];
        }
        start[spot.length] = at;
        return true;
    }

    private int add(int at, int v, int s, float[] p, float[] mine, float[] theirs) {
        double x = middle[s * 3] - p[v * 3], y = middle[s * 3 + 1] - p[v * 3 + 1], z = middle[s * 3 + 2] - p[v * 3 + 2], d = x * x + y * y + z * z;
        if (d > REACH * REACH) return at;
        double alike = 0;
        for (int b = 0; b < nb; b++) alike += theirs[s * nb + b] * mine[v * nb + b];
        if (at == near.length) {
            near = Arrays.copyOf(near, at * 2);
            share = Arrays.copyOf(share, at * 2);
        }
        near[at] = s;
        share[at] = (float) (Math.exp(-d / (2 * WIDTH * WIDTH)) * alike * alike * Math.min(members[s], MOST_COUNTED));
        return at + 1;
    }

    /** g: where each point was carried to. It turns, scales and shifts as its neighbourhood does. */
    void keepShape(float[] p, float[] g) {
        float[] to = means(g, 3), out = g.clone(), a = new float[0], b = a;
        for (int v = 0; v < spot.length; v++) {
            int found = start[v + 1] - start[v];
            if (found == 0) continue;
            if (a.length < found * 3) {
                a = new float[found * 6];
                b = new float[found * 6];
            }
            double[] weight = new double[found];
            for (int i = 0; i < found; i++) {
                int s = near[start[v] + i];
                System.arraycopy(middle, s * 3, a, i * 3, 3);
                System.arraycopy(to, s * 3, b, i * 3, 3);
                weight[i] = share[start[v] + i];
            }
            double[] m = Similarity.between(a, b, weight, 1e-12);
            for (int k = 0; k < 3; k++) {
                double at = m[k * 4] * p[v * 3] + m[k * 4 + 1] * p[v * 3 + 1] + m[k * 4 + 2] * p[v * 3 + 2] + m[k * 4 + 3];
                out[v * 3 + k] += (float) (bound[v] * (at - g[v * 3 + k]));
            }
        }
        for (int v = 0; v < spot.length; v++) System.arraycopy(out, (spot[v] < 0 && spot[first[v]] >= 0 ? first[v] : v) * 3, g, v * 3, 3);
    }

    /** Gives each point the mean of its neighbourhood, for a list with width numbers for each point. */
    void average(float[] values, int width) {
        float[] of = means(values, width);
        double[] sum = new double[width];
        for (int v = 0; v < spot.length; v++) {
            if (start[v + 1] == start[v]) continue;
            Arrays.fill(sum, 0);
            double total = 0;
            for (int i = start[v]; i < start[v + 1]; i++) {
                total += share[i];
                for (int k = 0; k < width; k++) sum[k] += share[i] * of[near[i] * width + k];
            }
            if (total > 1e-12) for (int k = 0; k < width; k++) values[v * width + k] += (float) (bound[v] * (sum[k] / total - values[v * width + k]));
        }
        for (int v = 0; v < spot.length; v++) if (spot[v] < 0 && spot[first[v]] >= 0) System.arraycopy(values, first[v] * width, values, v * width, width);
    }

    private static long cell(float[] q, int i, float size, int x, int y, int z) {
        return at(q[i * 3], size) + x << 26 | at(q[i * 3 + 1], size) + y << 13 | at(q[i * 3 + 2], size) + z;
    }

    private static long at(float x, float size) {
        return (long) Math.floor(x / size) + 4096 & 8191;
    }

    private float[] unit(float[] rows) {
        float[] out = rows.clone();
        for (int r = 0; r < rows.length; r += nb) {
            double l = 0;
            for (int k = r; k < r + nb; k++) l += rows[k] * rows[k];
            l = Math.sqrt(l) + 1e-9;
            for (int k = r; k < r + nb; k++) out[k] /= (float) l;
        }
        return out;
    }
}
