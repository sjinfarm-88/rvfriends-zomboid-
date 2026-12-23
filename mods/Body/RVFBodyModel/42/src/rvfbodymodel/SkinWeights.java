package rvfbodymodel;

import java.util.Arrays;
import java.util.Locale;

/** Garment points near our skin bend with it. What rides on the head alone stays there: first person hides the head by that bone. */
final class SkinWeights {
    static final float NEAR = 0.015f;
    static final float FAR = 0.04f;
    /** Skin that hangs on other bones than the garment point is another limb: below ALIEN it is not followed, from KIN on fully. */
    private static final double ALIEN = 0.4;
    private static final double KIN = 0.8;
    private static final double ON_NECK = 0.1;
    private static final double LEAST_CHANGE = 1e-4;

    private SkinWeights() {
    }

    private static boolean stays(String bone) {
        String b = bone.toLowerCase(Locale.ROOT);
        return b.contains("dress") || b.contains("prop") || b.equals("bip01") || b.equals("backpack");
    }

    /** Returns how many points changed, or -1 when out of time. A bone the garment never used gets its main bone's offset. */
    static int apply(Garments.Body body, float[] g, boolean[] direct, float[] profile, float[] weights, int[] bones, GarmentRig rig,
                     Neighbours neighbours, float[] kept, boolean[] used, double[] blend, float[][] newOffsets, long deadline) {
        int n = direct.length, nb = body.bones.length;
        if (rig.main < 0) return 0;
        boolean[] free = new boolean[nb];
        for (int b = 0; b < nb; b++) free[b] = rig.garmentBone[b] >= 0 && !stays(body.bones[b]);
        int[] idx = new int[Clearance.K], top = new int[4];
        float[] dist = new float[Clearance.K];
        int head = body.indexOf(Garments.HEAD);
        int[] neck = {body.indexOf("Bip01_Neck"), head, body.indexOf("Bip01_Spine1")};
        double[] fromSkin = new double[nb], next = new double[nb], tw = new double[4], m = new double[12];
        float[] change = new float[n * nb];
        for (int v = 0; v < n; v++) {
            if ((v & 255) == 0 && WorkClock.now() > deadline) return -1;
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
            double t = clamp((FAR - dist[0]) / (FAR - NEAR)) * clamp((covered - 0.5) / 0.3)
                * (roundTheNeck(neck, profile, v * nb, fromSkin) ? 1 : clamp((alike(profile, v * nb, fromSkin) - ALIEN) / (KIN - ALIEN)));
            if (t <= 0 || own <= 1e-9) continue;
            for (int b = 0; b < nb; b++) {
                if (!stays(body.bones[b])) change[v * nb + b] = (float) (t * ((free[b] ? own * fromSkin[b] / covered : 0) - profile[v * nb + b]));
            }
        }
        neighbours.average(change, nb);
        for (int v = 0; v < n; v++) for (int b = v * nb; b < (v + 1) * nb; b++) change[b] *= 1 - kept[v];
        int changed = 0;
        for (int v = 0; v < n; v++) {
            if (!direct[v] || head >= 0 && profile[v * nb + head] >= Garments.WHOLE) continue;
            double most = 0;
            for (int b = 0; b < nb; b++) {
                next[b] = Math.max(0, profile[v * nb + b] + change[v * nb + b]);
                if (rig.toBind[b] == null) next[b] = 0;
                most = Math.max(most, Math.abs(change[v * nb + b]));
            }
            if (most < LEAST_CHANGE) continue;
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

    /** Our neck is longer than the game's, so cloth that hangs on the head there can lie on skin that goes with the chest. neck: its own bone first. */
    private static boolean roundTheNeck(int[] neck, float[] profile, int at, double[] fromSkin) {
        double cloth = 0, skin = 0;
        for (int b : neck) {
            if (b < 0) return false;
            cloth += profile[at + b];
            skin += fromSkin[b];
        }
        return profile[at + neck[0]] >= ON_NECK && cloth > KIN && skin > KIN;
    }

    private static double alike(float[] profile, int at, double[] fromSkin) {
        double dot = 0, a = 0, b = 0;
        for (int i = 0; i < fromSkin.length; i++) {
            double w = profile[at + i], s = fromSkin[i];
            dot += w * s;
            a += w * w;
            b += s * s;
        }
        return a <= 1e-12 || b <= 1e-12 ? 0 : dot / Math.sqrt(a * b);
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
