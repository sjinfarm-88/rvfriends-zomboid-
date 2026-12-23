package rvfbodymodel;

import java.util.Arrays;

/** Fits hats, watches, plates and other items carried by one bone. They keep their shape and only bend where they lie on the skin. */
final class HardItem {
    static final float SOFT_BELOW = 0.004348f;
    static final float STIFF_ABOVE = 0.016304f;
    static final float DEEP_FROM = 0.004348f;
    static final float DEEP_TO = 0.008696f;
    static final float TOGETHER = 0.013587f;
    static final float MOST = 0.032609f;
    private static final double UNKNOWN = -1;

    private final Garments.Body body;
    private final int visible;
    private final float[] p;
    private final float[] g;
    private final int[] first;
    private final int[] faces;
    private final long[] edges;
    private final double[] sum;
    private final double[] weight;
    private final double[] wanted;
    private final double[] step;
    private final int[] idx = new int[Clearance.K];
    private final float[] dist = new float[Clearance.K];
    private final Clearance.Side side = new Clearance.Side();
    private final Clearance.Side under = new Clearance.Side();

    private HardItem(Garments.Body body, int hidden, float[] p, float[] g, int[] first, int[] faces) {
        this.body = body;
        this.visible = ~hidden & 0xffff;
        this.p = p;
        this.g = g;
        this.first = first;
        this.faces = faces;
        this.edges = Clearance.edgesOf(faces);
        int n = first.length;
        sum = new double[n * 3];
        weight = new double[n];
        wanted = new double[n * 4];
        step = new double[n * 4];
    }

    /** p: where the item sits on the game's body. g: where our skin carries each point, changed in place to the final fit. */
    static boolean fit(Garments.Body body, int hidden, float[] raw, float[] p, float[] g, int[] elements, long deadline) {
        stiffen(body, p, g, null);
        boolean[] all = new boolean[p.length / 3];
        Arrays.fill(all, true);
        int[] faces = Clearance.openFaces(body, p, g, Clearance.facesOf(elements, all, all.length), deadline);
        if (faces == null) return false;
        return faces.length == 0 || new HardItem(body, hidden, p, g, Clearance.copiesOf(raw, all), faces).clear(deadline);
    }

    /** The item turns, scales and shifts as one piece; the parts near the skin also follow its shape, except for loose points.
     *  Returns the move of the whole piece. */
    static double[] stiffen(Garments.Body body, float[] p, float[] g, boolean[] loose) {
        int n = p.length / 3;
        double[] near = new double[n];
        int[] idx = new int[Clearance.K];
        float[] dist = new float[Clearance.K];
        Clearance.Side side = new Clearance.Side();
        for (int v = 0; v < n; v++) {
            if (loose != null && loose[v]) continue;
            int found = body.sampleGrid.nearest(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], Clearance.K, Clearance.FAR_QUERY, idx, dist);
            if (found == 0) continue;
            side.of(body.gameSkin, 6, idx, found, p[v * 3], p[v * 3 + 1], p[v * 3 + 2]);
            near[v] = clamp((STIFF_ABOVE - Math.abs(side.d)) / (STIFF_ABOVE - SOFT_BELOW));
        }
        double[] whole = Similarity.between(p, g, near, 1e-3);
        for (int v = 0; v < n; v++) {
            for (int k = 0; k < 3; k++) {
                double q = whole[k * 4] * p[v * 3] + whole[k * 4 + 1] * p[v * 3 + 1] + whole[k * 4 + 2] * p[v * 3 + 2] + whole[k * 4 + 3];
                g[v * 3 + k] = (float) (q + (g[v * 3 + k] - q) * near[v]);
            }
        }
        return whole;
    }

    /** Pushes the item out of the visible skin. Every spot on a face asks its corners to move, and neighbours move together. */
    private boolean clear(long deadline) {
        int n = first.length;
        float[] start = g.clone();
        int spots = n + edges.length * Clearance.EDGE_SPOTS.length + faces.length / 3 * Clearance.FACE_SPOTS.length;
        double[] care = new double[spots];
        Arrays.fill(care, UNKNOWN);
        boolean[] quiet = new boolean[spots], moved = new boolean[n];
        Arrays.fill(moved, true);
        for (int pass = 0; pass < Clearance.PASSES; pass++) {
            if (WorkClock.now() > deadline) return false;
            Arrays.fill(sum, 0);
            Arrays.fill(weight, 0);
            int at = 0;
            boolean[] seen = new boolean[n];
            for (int v : faces) {
                if (seen[v]) continue;
                seen[v] = true;
                if (moved[v] || !quiet[at]) quiet[at] = !ask(v, v, v, 1f, 0f, 0f, care, at);
                at++;
            }
            for (long e : edges) {
                int a = (int) (e >>> 32), b = (int) e;
                for (float[] w : Clearance.EDGE_SPOTS) {
                    if (moved[a] || moved[b] || !quiet[at]) quiet[at] = !ask(a, b, b, w[0], w[1], 0f, care, at);
                    at++;
                }
            }
            for (int t = 0; t < faces.length; t += 3) {
                int a = faces[t], b = faces[t + 1], c = faces[t + 2];
                for (float[] w : Clearance.FACE_SPOTS) {
                    if (moved[a] || moved[b] || moved[c] || !quiet[at]) quiet[at] = !ask(a, b, c, w[0], w[1], w[2], care, at);
                    at++;
                }
            }
            for (int v = 0; v < n; v++) {
                int from = first[v];
                double len = 0;
                for (int k = 0; k < 3; k++) {
                    wanted[v * 4 + k] = weight[from] > 0 ? sum[from * 3 + k] / weight[from] : 0;
                    len += wanted[v * 4 + k] * wanted[v * 4 + k];
                }
                wanted[v * 4 + 3] = Math.sqrt(len);
            }
            if (!spread()) break;
            for (int v = 0; v < n; v++) {
                double much = Math.min(step[v * 4 + 3], Clearance.STEP), far = 0;
                float x = g[v * 3], y = g[v * 3 + 1], z = g[v * 3 + 2];
                for (int k = 0; k < 3; k++) {
                    g[v * 3 + k] += (float) (step[v * 4 + k] * much);
                    double d = g[v * 3 + k] - start[v * 3 + k];
                    far += d * d;
                }
                far = Math.sqrt(far);
                if (far > MOST) for (int k = v * 3; k < v * 3 + 3; k++) g[k] = (float) (start[k] + (g[k] - start[k]) * MOST / far);
                moved[v] = g[v * 3] != x || g[v * 3 + 1] != y || g[v * 3 + 2] != z;
            }
        }
        return true;
    }

    /** 0 for a spot that lies deep under the game's skin, where nobody sees it. */
    private double careAt(int a, int b, int c, float wa, float wb, float wc) {
        float x = Clearance.at(p, a, b, c, wa, wb, wc, 0), y = Clearance.at(p, a, b, c, wa, wb, wc, 1), z = Clearance.at(p, a, b, c, wa, wb, wc, 2);
        int found = body.sampleGrid.nearest(x, y, z, Clearance.K, Clearance.FAR_QUERY, idx, dist);
        if (found == 0) return 1;
        under.of(body.gameSkin, 6, idx, found, x, y, z);
        return 1 - clamp((-under.d - DEEP_FROM) / (DEEP_TO - DEEP_FROM));
    }

    /** False when this spot needs no room. How much it counts is looked up once, and only for spots that need room. */
    private boolean ask(int a, int b, int c, float wa, float wb, float wc, double[] care, int spot) {
        if (care[spot] == 0) return false;
        float x = Clearance.at(g, a, b, c, wa, wb, wc, 0), y = Clearance.at(g, a, b, c, wa, wb, wc, 1), z = Clearance.at(g, a, b, c, wa, wb, wc, 2);
        int found = body.cloudGrid.nearest(x, y, z, Clearance.K, Clearance.REACH, Clearance.QUERY, idx, dist);
        if (found == 0 || dist[0] >= Clearance.REACH) return false;
        side.of(body.cloud, 6, idx, found, x, y, z);
        double need = Math.max(0, Clearance.GAP - side.d) * side.shown(body.cloudBits, visible, idx, found);
        if (need <= 0) return false;
        if (care[spot] == UNKNOWN) care[spot] = careAt(a, b, c, wa, wb, wc);
        need *= care[spot];
        if (need <= 0) return false;
        double share = need / (wa * wa + wb * wb + wc * wc);
        ask(first[a], wa, need, share);
        if (wb > 0) ask(first[b], wb, need, share);
        if (wc > 0) ask(first[c], wc, need, share);
        return true;
    }

    private void ask(int v, float w, double need, double share) {
        weight[v] += need * w;
        for (int k = 0; k < 3; k++) sum[v * 3 + k] += need * w * share * w * side.n[k];
    }

    /** Lets each point move at least as far as its close neighbours do, so straps and rims stay straight. False when nothing has to move. */
    private boolean spread() {
        int n = first.length;
        double most = 0, reach2 = 9 * TOGETHER * TOGETHER;
        Arrays.fill(step, 0);
        for (int j = 0; j < n; j++) {
            double amount = wanted[j * 4 + 3];
            most = Math.max(most, amount);
            if (amount <= 0) continue;
            for (int i = 0; i < n; i++) {
                double dx = p[i * 3] - p[j * 3], dy = p[i * 3 + 1] - p[j * 3 + 1], dz = p[i * 3 + 2] - p[j * 3 + 2], d2 = dx * dx + dy * dy + dz * dz;
                if (d2 > reach2) continue;
                double near = Math.exp(-d2 / (TOGETHER * TOGETHER)) * amount;
                for (int k = 0; k < 3; k++) step[i * 4 + k] += near * wanted[j * 4 + k];
                step[i * 4 + 3] = Math.max(step[i * 4 + 3], near);
            }
        }
        if (most < 1e-6) return false;
        for (int i = 0; i < n; i++) {
            double len = Math.sqrt(step[i * 4] * step[i * 4] + step[i * 4 + 1] * step[i * 4 + 1] + step[i * 4 + 2] * step[i * 4 + 2]) + 1e-15;
            for (int k = 0; k < 3; k++) step[i * 4 + k] /= len;
        }
        return true;
    }

    private static double clamp(double t) {
        return t < 0 ? 0 : Math.min(t, 1);
    }
}
