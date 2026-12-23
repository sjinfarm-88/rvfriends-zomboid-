package rvfbodymodel;

import java.util.Arrays;
import java.util.Locale;

/**
 * Garment points near our skin take the skin's own bone weights, so both bend the same way.
 * What rides on the head alone stays there: first person hides the head by that bone.
 */
final class SkinWeights {
    static final float NEAR = 0.015f;
    static final float FAR = 0.04f;

    private SkinWeights() {
    }

    /** Dress, prop, root and backpack weights are the garment's own business. */
    private static boolean stays(String bone) {
        String b = bone.toLowerCase(Locale.ROOT);
        return b.contains("dress") || b.contains("prop") || b.equals("bip01") || b.equals("backpack");
    }

    /**
     * Rewrites weights, bones, blend and profile of the points that change and returns how many did, or -1 when out of time.
     * A bone the garment never used gets the offset of the garment's main bone, written to newOffsets.
     */
    static int apply(Garments.Body body, float[] g, boolean[] direct, float[] profile, float[] weights, int[] bones, GarmentRig rig,
                     boolean[] used, double[] blend, float[][] newOffsets, long deadline) {
        int n = direct.length, nb = body.bones.length;
        if (rig.main < 0) return 0;
        boolean[] free = new boolean[nb];
        for (int b = 0; b < nb; b++) free[b] = rig.garmentBone[b] >= 0 && !stays(body.bones[b]);
        int[] idx = new int[Clearance.K], top = new int[4];
        float[] dist = new float[Clearance.K];
        int head = body.indexOf(Garments.HEAD);
        double[] fromSkin = new double[nb], next = new double[nb], tw = new double[4], m = new double[12];
        int changed = 0;
        for (int v = 0; v < n; v++) {
            if ((v & 255) == 0 && System.nanoTime() > deadline) return -1;
            if (!direct[v] || head >= 0 && profile[v * nb + head] >= Garments.WHOLE) continue;
            int found = body.cloudGrid.nearest(g[v * 3], g[v * 3 + 1], g[v * 3 + 2], Clearance.K, Clearance.FAR_QUERY, idx, dist);
            if (found < Clearance.K || dist[0] >= FAR) continue;
            Arrays.fill(fromSkin, 0);
            double sum = 0, covered = 0, own = 0;
            for (int j = 0; j < found; j++) sum += 1.0 / (dist[j] + 1e-5);
            for (int j = 0; j < found; j++) {
                double w = 1.0 / (dist[j] + 1e-5) / sum;
                int c = idx[j];
                for (int k = 0; k < 4; k++) fromSkin[body.cloudBones[c * 4 + k] & 0xff] += w * body.cloudWeights[c * 4 + k];
            }
            for (int b = 0; b < nb; b++) {
                if (free[b]) covered += fromSkin[b];
                if (!stays(body.bones[b])) own += profile[v * nb + b];
            }
            double t = clamp((FAR - dist[0]) / (FAR - NEAR)) * clamp((covered - 0.5) / 0.3);
            if (t <= 0 || own <= 1e-9) continue;
            for (int b = 0; b < nb; b++) {
                double w = profile[v * nb + b];
                next[b] = stays(body.bones[b]) ? w : (1 - t) * w + (free[b] ? own * t * fromSkin[b] / covered : 0);
            }
            heaviest(next, top, tw);
            Arrays.fill(m, 0);
            for (int k = 0; k < 4; k++) if (tw[k] > 0) for (int e = 0; e < 12; e++) m[e] += tw[k] * rig.toBind[top[k]][e];
            if (!Affine.wellConditioned(m, 0, Garments.MAX_CONDITION)) continue;
            System.arraycopy(m, 0, blend, v * 12, 12);
            Arrays.fill(profile, v * nb, (v + 1) * nb, 0f);
            for (int k = 0; k < 4; k++) {
                int s = tw[k] > 0 ? rig.garmentBone[top[k]] : 0;
                weights[v * 4 + k] = (float) tw[k];
                bones[v * 4 + k] = s;
                if (tw[k] <= 0) continue;
                profile[v * nb + top[k]] = (float) tw[k];
                if (!used[s] && newOffsets[s] == null) newOffsets[s] = Affine.inverseTimes(body.binds[top[k]], rig.toBind[top[k]]);
            }
            changed++;
        }
        return changed;
    }

    private static double clamp(double t) {
        return t < 0 ? 0 : Math.min(t, 1);
    }

    /** The four largest entries and their weights, scaled to a sum of 1. */
    private static void heaviest(double[] w, int[] top, double[] tw) {
        Arrays.fill(top, -1);
        Arrays.fill(tw, 0);
        for (int i = 0; i < w.length; i++) {
            int at = 4;
            while (at > 0 && (top[at - 1] < 0 || w[i] > tw[at - 1])) at--;
            if (at >= 4) continue;
            for (int k = 3; k > at; k--) {
                top[k] = top[k - 1];
                tw[k] = tw[k - 1];
            }
            top[at] = i;
            tw[at] = w[i];
        }
        double total = tw[0] + tw[1] + tw[2] + tw[3];
        if (total > 1e-9) for (int k = 0; k < 4; k++) tw[k] /= total;
    }
}
