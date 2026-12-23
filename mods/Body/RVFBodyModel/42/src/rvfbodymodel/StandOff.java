package rvfbodymodel;

/** Gives a garment back the air it has over the game's skin. Our shoulder blades and hips are rounder, and what only follows them sinks in.
 *  What stands further off keeps its place, or a breastplate would rise past the shoulder plates over it. */
final class StandOff {
    private static final float MOST = 0.007f;

    private StandOff() {
    }

    static void restore(Garments.Body body, float[] p, float[] g, boolean[] ok, float[] profile, float[] share, Neighbours neighbours) {
        int[] idx = new int[Clearance.K];
        float[] dist = new float[Clearance.K], lift = new float[g.length];
        Clearance.Side before = new Clearance.Side(), now = new Clearance.Side();
        for (int v = 0; v < ok.length; v++) {
            if (!ok[v]) continue;
            float x = p[v * 3], y = p[v * 3 + 1], z = p[v * 3 + 2];
            int found = body.sampleGrid.nearest(x, y, z, Clearance.K, Clearance.QUERY, idx, dist);
            if (found == 0) continue;
            before.of(body.gameSkin, 6, idx, found, x, y, z);
            if (before.d <= 0) continue;
            x = g[v * 3];
            y = g[v * 3 + 1];
            z = g[v * 3 + 2];
            found = body.cloudGrid.nearest(x, y, z, Clearance.K, Clearance.QUERY, idx, dist);
            if (found == 0) continue;
            now.of(body.cloud, 6, idx, found, x, y, z);
            double lost = Math.max(0, Math.min(before.d, MOST) - Math.max(0, now.d)) * share[v];
            lost *= Math.max(0, 1 - 2 * FingerParts.onFingers(body, profile, v));
            for (int k = 0; k < 3; k++) lift[v * 3 + k] = (float) (lost * now.n[k]);
        }
        neighbours.average(lift, 3);
        neighbours.average(lift, 3);
        for (int i = 0; i < g.length; i++) g[i] += lift[i];
        neighbours.keepShape(p, g);
    }
}
