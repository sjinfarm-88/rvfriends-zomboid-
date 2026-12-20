package rvfbodymodel;

import java.util.Arrays;

final class Arms {
    static final float NEAR = 0.015f;
    static final float FAR = 0.04f;
    private static final String[][] CHAINS = {
        {"Bip01_L_UpperArm", "Bip01_L_Forearm", "Bip01_L_Hand"},
        {"Bip01_R_UpperArm", "Bip01_R_Forearm", "Bip01_R_Hand"}};

    private Arms() {
    }

    static int reweigh(Garments.Body body, float[] g, boolean[] direct, float[] weights, int[] bones, float[][] offsets, int[] toBody,
                       double[] blend, long deadline) {
        int n = g.length / 3, nb = body.bones.length;
        int[] skelOf = new int[nb];
        Arrays.fill(skelOf, -1);
        boolean[] used = new boolean[toBody.length];
        for (int i = 0; i < weights.length; i++) if (weights[i] > 0f && bones[i] >= 0 && bones[i] < used.length) used[bones[i]] = true;
        for (int s = 0; s < toBody.length; s++) if (used[s] && toBody[s] >= 0) skelOf[toBody[s]] = s;
        int[][] chains = new int[CHAINS.length][];
        boolean any = false;
        for (int c = 0; c < CHAINS.length; c++) {
            chains[c] = new int[CHAINS[c].length];
            for (int j = 0; j < CHAINS[c].length; j++) {
                chains[c][j] = body.indexOf(CHAINS[c][j]);
                any |= chains[c][j] >= 0 && skelOf[chains[c][j]] >= 0;
            }
        }
        if (!any) return 0;
        PointGrid skin = body.skinGrid();
        int[] idx = new int[Garments.CLOUD_K];
        float[] dist = new float[Garments.CLOUD_K];
        double[] dense = new double[nb], fromSkin = new double[nb], next = new double[nb], m = new double[12], b = new double[12];
        int[] top = new int[4];
        double[] tw = new double[4];
        int moved = 0;
        for (int v = 0; v < n; v++) {
            if ((v & 255) == 0 && System.nanoTime() > deadline) return -1;
            if (!direct[v]) continue;
            Arrays.fill(dense, 0);
            for (int k = 0; k < 4; k++) {
                int s = bones[v * 4 + k];
                if (weights[v * 4 + k] > 0f && s >= 0 && s < toBody.length && toBody[s] >= 0) dense[toBody[s]] += weights[v * 4 + k];
            }
            int dom = -1;
            double most = 0;
            for (int c = 0; c < chains.length; c++) {
                double mass = 0;
                for (int bone : chains[c]) if (bone >= 0) mass += dense[bone];
                if (dom < 0 || mass > most) {
                    dom = c;
                    most = mass;
                }
            }
            if (most < 0.5) continue;
            int found = skin.nearest(g[v * 3], g[v * 3 + 1], g[v * 3 + 2], Garments.CLOUD_K, Garments.NORMAL_QUERY, idx, dist);
            if (found < Garments.CLOUD_K || !(dist[0] < FAR)) continue;
            double t = Math.min(1.0, Math.max(0.0, (FAR - dist[0]) / (FAR - NEAR)));
            if (t <= 0) continue;
            Arrays.fill(fromSkin, 0);
            double sum = 0;
            for (int j = 0; j < found; j++) sum += 1.0 / (dist[j] + 1e-5);
            for (int j = 0; j < found; j++) {
                double w = 1.0 / (dist[j] + 1e-5) / sum;
                int c = body.skinIndex[idx[j]];
                for (int k = 0; k < 4; k++) fromSkin[body.cloudBones[c * 4 + k] & 0xff] += w * body.cloudWeights[c * 4 + k];
            }
            double whole = 0, allowed = 0, own = 0;
            int kinds = 0;
            for (int bone : chains[dom]) {
                if (bone < 0) continue;
                whole += fromSkin[bone];
                if (skelOf[bone] < 0) continue;
                kinds++;
                allowed += fromSkin[bone];
                own += dense[bone];
            }
            if (kinds == 0 || !(whole >= 0.5 && allowed >= 0.5 * whole) || own <= 0) continue;
            System.arraycopy(dense, 0, next, 0, nb);
            for (int bone : chains[dom]) {
                if (bone >= 0 && skelOf[bone] >= 0) next[bone] = own * ((1 - t) * dense[bone] / own + t * fromSkin[bone] / allowed);
            }
            heaviest(next, top, tw);
            double total = tw[0] + tw[1] + tw[2] + tw[3];
            if (total > 1e-9) for (int k = 0; k < 4; k++) tw[k] /= total;
            Arrays.fill(b, 0);
            for (int k = 0; k < 4; k++) {
                if (tw[k] <= 0) continue;
                Affine.multiply(body.binds[top[k]], offsets[skelOf[top[k]]], m);
                for (int e = 0; e < 12; e++) b[e] += tw[k] * m[e];
            }
            if (!Affine.wellConditioned(b, 0, Garments.MAX_CONDITION)) continue;
            for (int k = 0; k < 4; k++) {
                weights[v * 4 + k] = (float) tw[k];
                bones[v * 4 + k] = tw[k] > 0 ? skelOf[top[k]] : 0;
            }
            System.arraycopy(b, 0, blend, v * 12, 12);
            moved++;
        }
        return moved;
    }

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
    }
}
