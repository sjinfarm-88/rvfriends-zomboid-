package rvfbodymodel;

import java.util.Arrays;
import java.util.HashSet;

/** Pushes a garment out of the visible skin, in the bind pose and as it hangs in the standing pose. */
final class Clearance {
    static final float GAP = 0.0014f;
    /** Hair has large flat faces, and our heads differ from each other by a millimetre at the crown. */
    static final float HAIR_GAP = 0.0024f;
    static final float INSIDE = 0.0008f;
    static final float REACH = 0.04f;
    static final float QUERY = 0.06f;
    static final float FAR_QUERY = 0.3f;
    static final float STEP = 0.006f;
    static final float MOST = 0.02f;
    static final float DEEP = 0.012f;
    static final float CLEAR = 0.0015f;
    static final float SUNK_FROM = 0.0005f;
    static final float SUNK_TO = 0.0027f;
    static final int PASSES = 8;
    static final int K = 4;
    static final float[][] EDGE_SPOTS = {{0.5f, 0.5f}, {0.75f, 0.25f}, {0.25f, 0.75f}};
    static final float[][] FACE_SPOTS = {{1f / 3, 1f / 3, 1f / 3}, {2f / 3, 1f / 6, 1f / 6}, {1f / 6, 2f / 3, 1f / 6}, {1f / 6, 1f / 6, 2f / 3}};

    private final Garments.Body body;
    private final int visible;
    private final float[] p;
    private final float[] g;
    private final int[] first;
    private final double[] stand;
    private final double[] back;
    private final float[] hung;
    private final float[] onGame;
    private final float[] best;
    private final float[] push;
    private final int[] idx = new int[K];
    private final float[] dist = new float[K];
    private final Side side = new Side();
    private final Side now = new Side();
    private final float[] shows;
    private final float[] showsStanding;
    private final float[] facing;
    private final float[] facingStanding;
    private final float[] high;
    private final float[] highStanding;
    private final boolean onShoulders;
    private final boolean hair;
    private Spread spread;
    private Neighbours neighbours;

    private Clearance(Garments.Body body, int hidden, float[] p, float[] g, int[] first, double[] stand, boolean onShoulders) {
        this.body = body;
        this.onShoulders = onShoulders && (hidden & Hair.HAIR) == 0;
        this.visible = ~hidden & 0xffff;
        this.hair = (hidden & Hair.HAIR) != 0;
        this.p = p;
        this.g = g;
        this.first = first;
        this.stand = stand;
        int n = first.length;
        best = new float[n];
        push = new float[n * 3];
        hung = new float[n * 3];
        onGame = new float[n * 3];
        shows = new float[n];
        showsStanding = new float[n];
        facing = new float[n * 3];
        facingStanding = new float[n * 3];
        high = new float[n];
        highStanding = new float[n];
        for (int v = 0; v < n; v++) Affine.apply(stand, v * 12, p[v * 3], p[v * 3 + 1], p[v * 3 + 2], onGame, v * 3);
        back = new double[n * 12];
        double[] inv = new double[12];
        for (int v = 0; v < n; v++) {
            Affine.invert(stand, v * 12, inv);
            System.arraycopy(inv, 0, back, v * 12, 12);
        }
    }

    /** g: bind positions, moved in place. p: where the garment sits on the game's body. share: how much of a point's weight our
     *  body carries. stand: each point's blend into the standing pose. onShoulders: a neck or shoulder piece. */
    static boolean run(Garments.Body body, int hidden, float[] raw, float[] p, float[] g, boolean[] ok, float[] share, double[] stand,
                       int[] elements, boolean[] alone, boolean onShoulders, Neighbours neighbours, long deadline) {
        int n = ok.length;
        int[] faces = openFaces(body, p, g, facesOf(elements, ok, n), deadline);
        if (faces == null) return false;
        if (faces.length == 0) return true;
        float[] start = g.clone();
        Clearance clearance = new Clearance(body, hidden, p, g, copiesOf(raw, ok), stand, onShoulders);
        clearance.neighbours = neighbours;
        clearance.spread = new Spread(p, ok, clearance.first, alone);
        if (!clearance.push(start, faces, deadline)) return false;
        for (int v = 0; v < n; v++) {
            if (share[v] >= 1f) continue;
            for (int k = v * 3; k < v * 3 + 3; k++) g[k] = start[k] + share[v] * (g[k] - start[k]);
        }
        return true;
    }

    /** 1 for a spot that shows on the game's body, 0 for one that its maker sank into it. */
    private double shows(boolean standing, int a, int b, int c, float wa, float wb, float wc) {
        float[] q = standing ? onGame : p, skin = standing ? body.gameStanding() : body.gameSkin;
        float x = at(q, a, b, c, wa, wb, wc, 0), y = at(q, a, b, c, wa, wb, wc, 1), z = at(q, a, b, c, wa, wb, wc, 2);
        int found = (standing ? body.gameStandingGrid() : body.sampleGrid).nearest(x, y, z, K, FAR_QUERY, idx, dist);
        if (found == 0) return 1;
        now.of(skin, 6, idx, found, x, y, z);
        return Math.max(0, Math.min(1, (now.d + SUNK_TO) / (SUNK_TO - SUNK_FROM)));
    }

    /** How deep a spot may stay in our skin: any depth if it is sunk on the game's body, less the more of it shows there. */
    private double mayStay(boolean standing, int a, int b, int c, float wa, float wb, float wc) {
        float[] corners = standing ? showsStanding : shows;
        double out = wa * corners[a] + wb * corners[b] + wc * corners[c];
        if (out > 0) out = Math.min(out, shows(standing, a, b, c, wa, wb, wc));
        return out > 0 ? SUNK_TO * (1 - out) / out : Double.MAX_VALUE;
    }

    private boolean push(float[] start, int[] faces, long deadline) {
        int n = first.length;
        long[] edges = edgesOf(faces);
        boolean[] used = new boolean[n];
        for (int v : faces) used[v] = true;
        boolean[] moved = new boolean[n];
        Arrays.fill(moved, true);
        float[] wish = new float[n * 3], go = new float[n * 3];
        for (int v = 0; v < n; v++) {
            if (!used[v]) continue;
            shows[v] = (float) shows(false, v, v, v, 1f, 0f, 0f);
            showsStanding[v] = (float) shows(true, v, v, v, 1f, 0f, 0f);
            over(body.sampleGrid, body.gameSkin, p, v, facing);
            over(body.gameStandingGrid(), body.gameStanding(), onGame, v, facingStanding);
        }
        for (int pass = 0; pass < PASSES; pass++) {
            Arrays.fill(best, 0f);
            for (int v = 0; v < n; v++) if (moved[v]) Affine.apply(stand, v * 12, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], hung, v * 3);
            for (int v = 0; v < n; v++) {
                if ((v & 255) == 0 && WorkClock.now() > deadline) return false;
                if (!used[v] || !moved[v]) continue;
                high[v] = over(body.cloudGrid, body.cloud, g, v, null);
                highStanding[v] = over(body.standingGrid(), body.standing(), hung, v, null);
                spot(v, v, v, 1f, 0f, 0f);
            }
            for (int e = 0; e < edges.length; e++) {
                if ((e & 255) == 0 && WorkClock.now() > deadline) return false;
                int a = (int) (edges[e] >>> 32), b = (int) edges[e];
                if (moved[a] || moved[b]) for (float[] w : EDGE_SPOTS) spot(a, b, b, w[0], w[1], 0f);
            }
            for (int t = 0; t < faces.length; t += 3) {
                if (t % 768 == 0 && WorkClock.now() > deadline) return false;
                int a = faces[t], b = faces[t + 1], c = faces[t + 2];
                if (moved[a] || moved[b] || moved[c]) for (float[] w : FACE_SPOTS) spot(a, b, c, w[0], w[1], w[2]);
            }
            for (int v = 0; v < n; v++) {
                if (best[v] < 1e-6f || first[v] != v) continue;
                float step = Math.min(best[v], STEP), came = 0f;
                for (int k = v * 3; k < v * 3 + 3; k++) came += (g[k] - start[k]) * push[k];
                boolean further = came + step > Spread.length(wish, v);
                for (int k = v * 3; k < v * 3 + 3; k++) wish[k] = further ? push[k] * (Math.max(0f, came) + step) : wish[k] + push[k] * step;
            }
            spread.run(wish, go);
            neighbours.average(go, 3);
            boolean any = false;
            for (int v = 0; v < n; v++) {
                int from = first[v] * 3;
                float far = Math.max(1f, Spread.length(go, first[v]) / MOST), change = 0f;
                for (int k = 0; k < 3; k++) {
                    float to = start[v * 3 + k] + go[from + k] / far;
                    change = Math.max(change, Math.abs(to - g[v * 3 + k]));
                    g[v * 3 + k] = to;
                }
                moved[v] = change > 1e-6f;
                any |= moved[v];
            }
            if (!any) break;
        }
        return true;
    }

    /** How high a point stands over the skin below it, and which way that skin faces. */
    private float over(PointGrid grid, float[] skin, float[] of, int v, float[] faces) {
        float x = of[v * 3], y = of[v * 3 + 1], z = of[v * 3 + 2];
        int found = grid.nearest(x, y, z, K, FAR_QUERY, idx, dist);
        if (found == 0) return FAR_QUERY;
        now.of(skin, 6, idx, found, x, y, z);
        if (faces != null) for (int k = 0; k < 3; k++) faces[v * 3 + k] = (float) now.n[k];
        return (float) now.d;
    }

    private void spot(int a, int b, int c, float wa, float wb, float wc) {
        int found = body.cloudGrid.nearest(at(g, a, b, c, wa, wb, wc, 0), at(g, a, b, c, wa, wb, wc, 1), at(g, a, b, c, wa, wb, wc, 2), K, REACH, QUERY, idx, dist);
        if (found == 0 || dist[0] >= REACH) return;
        side.of(body.cloud, 6, idx, found, at(g, a, b, c, wa, wb, wc, 0), at(g, a, b, c, wa, wb, wc, 1), at(g, a, b, c, wa, wb, wc, 2));
        double shown = side.shown(body.cloudBits, visible, idx, found);
        if (shown <= 0) return;
        double bind = side.d;
        double[] way = side.n.clone();
        side.of(body.standing(), 6, idx, found, at(hung, a, b, c, wa, wb, wc, 0), at(hung, a, b, c, wa, wb, wc, 1), at(hung, a, b, c, wa, wb, wc, 2));
        float gap = a != b && hair ? HAIR_GAP : GAP;
        if (bind < gap) need((gap - bind - mayStay(false, a, b, c, wa, wb, wc)) * shown, a, b, c, way, false);
        if (side.d >= gap) return;
        double much = Math.min(gap - side.d, nowNeeded(gap, at(hung, a, b, c, wa, wb, wc, 0), at(hung, a, b, c, wa, wb, wc, 1), at(hung, a, b, c, wa, wb, wc, 2)));
        if (much > 0) need((much - mayStay(true, a, b, c, wa, wb, wc)) * shown, a, b, c, side.n, true);
    }

    /** An arm that hangs down has left the plate it was next to in the bind pose; only the skin that is nearest now can press on it. */
    private double nowNeeded(float gap, float x, float y, float z) {
        int found = body.standingGrid().nearest(x, y, z, K, QUERY, idx, dist);
        if (found == 0) return 0;
        now.of(body.standing(), 6, idx, found, x, y, z);
        return (gap - now.d) * now.shown(body.cloudBits, visible, idx, found);
    }

    static float at(float[] q, int a, int b, int c, float wa, float wb, float wc, int k) {
        return q[a * 3 + k] * wa + q[b * 3 + k] * wb + q[c * 3 + k] * wc;
    }

    /** A spot too deep to come out at all does not drag the rest of the plate with it, nor on a shoulder piece does a long face through a
     *  round shoulder. The long faces of trousers and sleeves have to rise, or the skin shows through them. */
    private void need(double amount, int a, int b, int c, double[] way, boolean standing) {
        if (amount <= 0) return;
        amount *= Math.min(1, (MOST - amount) / (MOST - DEEP));
        float[] over = standing ? highStanding : high;
        if (onShoulders && a != b) amount *= Math.max(0, Math.min(1, 2 - Math.min(over[a], Math.min(over[b], over[c])) / CLEAR));
        claim(first[a], (float) amount, way, standing);
        if (b != a) claim(first[b], (float) amount, way, standing);
        if (c != b) claim(first[c], (float) amount, way, standing);
    }

    /** A rim inside the arm stays there, instead of coming out through the armpit when that is nearer than its own side. */
    private void claim(int v, float amount, double[] way, boolean standing) {
        float[] side = standing ? facingStanding : facing;
        double same = way[0] * side[v * 3] + way[1] * side[v * 3 + 1] + way[2] * side[v * 3 + 2];
        amount *= (float) Math.max(0, Math.min(1, 1 + 2 * same));
        if (amount <= best[v]) return;
        best[v] = amount;
        for (int k = 0; k < 3; k++) {
            push[v * 3 + k] = !standing ? (float) way[k]
                : (float) (back[v * 12 + k * 4] * way[0] + back[v * 12 + k * 4 + 1] * way[1] + back[v * 12 + k * 4 + 2] * way[2]);
        }
    }

    /** Signed distance of a spot from its nearest skin points, and the blended normal there. */
    static final class Side {
        final double[] n = new double[3];
        final double[] w = new double[K];
        double d;

        void of(float[] points, int stride, int[] idx, int found, float x, float y, float z) {
            double sum = 0;
            for (int j = 0; j < found; j++) {
                int o = idx[j] * stride;
                double ex = x - points[o], ey = y - points[o + 1], ez = z - points[o + 2];
                w[j] = 1.0 / (Math.sqrt(ex * ex + ey * ey + ez * ez) + 1e-5);
                sum += w[j];
            }
            Arrays.fill(n, 0);
            for (int j = 0; j < found; j++) {
                w[j] /= sum;
                for (int k = 0; k < 3; k++) n[k] += w[j] * points[idx[j] * stride + 3 + k];
            }
            double len = Math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]) + 1e-12;
            for (int k = 0; k < 3; k++) n[k] /= len;
            d = 0;
            for (int j = 0; j < found; j++) {
                int o = idx[j] * stride;
                d += w[j] * ((x - points[o]) * n[0] + (y - points[o + 1]) * n[1] + (z - points[o + 2]) * n[2]);
            }
        }

        /** How much of the skin around the spot is drawn, 0 to 1. */
        double shown(short[] bits, int visible, int[] idx, int found) {
            double out = 0;
            for (int j = 0; j < found; j++) if ((bits[idx[j]] & visible) != 0) out += w[j];
            return out;
        }
    }

    /** Leaves out the discs that close a waistband, hem or cuff. They cut through the body and never show, so they must not push the edge out. */
    static int[] openFaces(Garments.Body body, float[] p, float[] g, int[] faces, long deadline) {
        int nf = faces.length / 3, n = g.length / 3;
        int[] idx = new int[K];
        float[] dist = new float[K];
        Side side = new Side();
        boolean[] deep = new boolean[n], seen = new boolean[n];
        double[] facing = new double[nf];
        boolean[] inside = new boolean[nf];
        double vote = 0, whole = 0;
        for (int t = 0; t < nf; t++) {
            if ((t & 127) == 0 && WorkClock.now() > deadline) return null;
            int a = faces[t * 3] * 3, b = faces[t * 3 + 1] * 3, c = faces[t * 3 + 2] * 3;
            for (int v : new int[]{a / 3, b / 3, c / 3}) {
                if (seen[v]) continue;
                seen[v] = true;
                int found = body.sampleGrid.nearest(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], K, FAR_QUERY, idx, dist);
                if (found == 0) continue;
                side.of(body.gameSkin, 6, idx, found, p[v * 3], p[v * 3 + 1], p[v * 3 + 2]);
                deep[v] = side.d < -DEEP;
            }
            float x = (g[a] + g[b] + g[c]) / 3f, y = (g[a + 1] + g[b + 1] + g[c + 1]) / 3f, z = (g[a + 2] + g[b + 2] + g[c + 2]) / 3f;
            int found = body.cloudGrid.nearest(x, y, z, K, FAR_QUERY, idx, dist);
            if (found == 0) continue;
            side.of(body.cloud, 6, idx, found, x, y, z);
            double ux = g[b] - g[a], uy = g[b + 1] - g[a + 1], uz = g[b + 2] - g[a + 2], vx = g[c] - g[a], vy = g[c + 1] - g[a + 1], vz = g[c + 2] - g[a + 2];
            double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
            double cross = nx * side.n[0] + ny * side.n[1] + nz * side.n[2];
            facing[t] = cross / (Math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-15);
            inside[t] = side.d < INSIDE;
            if (dist[0] < QUERY) {
                vote += cross;
                whole += Math.abs(cross);
            }
        }
        boolean oneSided = Math.abs(vote) > 0.3 * whole;
        int[] out = new int[faces.length];
        int kept = 0;
        for (int t = 0; t < nf; t++) {
            double front = oneSided ? facing[t] * Math.signum(vote) : Math.abs(facing[t]);
            if (inside[t] && front < 0.5 || deep[faces[t * 3]] || deep[faces[t * 3 + 1]] || deep[faces[t * 3 + 2]]) continue;
            System.arraycopy(faces, t * 3, out, kept, 3);
            kept += 3;
        }
        return Arrays.copyOf(out, kept);
    }

    /** For each point, the first ok point at exactly the same raw position. */
    static int[] copiesOf(float[] raw, boolean[] ok) {
        int n = raw.length / 3;
        int[] first = new int[n];
        int size = Integer.highestOneBit(Math.max(2, n)) << 2;
        int[] table = new int[size];
        Arrays.fill(table, -1);
        for (int v = 0; v < n; v++) {
            first[v] = v;
            if (!ok[v]) continue;
            int x = Float.floatToIntBits(raw[v * 3]), y = Float.floatToIntBits(raw[v * 3 + 1]), z = Float.floatToIntBits(raw[v * 3 + 2]);
            int h = x * 0x9E3779B1 ^ y * 0x85EBCA77 ^ z * 0xC2B2AE3D;
            for (int slot = (h ^ h >>> 16) & (size - 1); ; slot = (slot + 1) & (size - 1)) {
                int u = table[slot];
                if (u < 0) {
                    table[slot] = v;
                    break;
                }
                if (Float.floatToIntBits(raw[u * 3]) == x && Float.floatToIntBits(raw[u * 3 + 1]) == y && Float.floatToIntBits(raw[u * 3 + 2]) == z) {
                    first[v] = u;
                    break;
                }
            }
        }
        return first;
    }

    static int[] facesOf(int[] elements, boolean[] ok, int n) {
        int[] out = new int[elements.length - elements.length % 3];
        int at = 0;
        for (int t = 0; t + 2 < elements.length; t += 3) {
            int a = elements[t], b = elements[t + 1], c = elements[t + 2];
            if (a < 0 || b < 0 || c < 0 || a >= n || b >= n || c >= n || !ok[a] || !ok[b] || !ok[c]) continue;
            out[at++] = a;
            out[at++] = b;
            out[at++] = c;
        }
        return Arrays.copyOf(out, at);
    }

    static long[] edgesOf(int[] faces) {
        HashSet<Long> set = new HashSet<>();
        for (int t = 0; t + 2 < faces.length; t += 3) {
            for (int k = 0; k < 3; k++) {
                int a = faces[t + k], b = faces[t + (k + 1) % 3];
                set.add(((long) Math.min(a, b) << 32) | (Math.max(a, b) & 0xffffffffL));
            }
        }
        long[] out = new long[set.size()];
        int i = 0;
        for (long e : set) out[i++] = e;
        Arrays.sort(out);
        return out;
    }
}
