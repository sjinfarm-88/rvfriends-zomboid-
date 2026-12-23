package rvfbodymodel;

import java.util.Arrays;

/** Where the garment's own rig places each of our bones, for garments that were bound in another pose than our body. */
final class GarmentRig {
    /** Garment bone for each of our bones, or -1. */
    final int[] garmentBone;
    /** From the garment's raw space to our bind pose, per bone of ours; null where the garment's skeleton lacks the bone. */
    final double[][] toBind;
    /** The bone that carries most of the garment, or -1. A bone the garment never used is placed like this one. */
    final int main;

    GarmentRig(Garments.Body body, boolean[] direct, float[] profile, float[][] offsets, int[] toBody, boolean[] used) {
        int nb = body.bones.length;
        garmentBone = new int[nb];
        Arrays.fill(garmentBone, -1);
        for (int s = 0; s < toBody.length; s++) if (toBody[s] >= 0 && (used[s] || garmentBone[toBody[s]] < 0)) garmentBone[toBody[s]] = s;
        double[] total = new double[nb];
        for (int v = 0; v < direct.length; v++) if (direct[v]) for (int b = 0; b < nb; b++) total[b] += profile[v * nb + b];
        int heaviest = -1;
        for (int b = 0; b < nb; b++) {
            if (garmentBone[b] >= 0 && used[garmentBone[b]] && total[b] > 0 && (heaviest < 0 || total[b] > total[heaviest])) heaviest = b;
        }
        main = heaviest;
        toBind = new double[nb][];
        for (int b = 0; b < nb; b++) {
            if (garmentBone[b] < 0) continue;
            int from = used[garmentBone[b]] ? b : main;
            if (from < 0) continue;
            toBind[b] = new double[12];
            Affine.multiply(body.binds[from], offsets[garmentBone[from]], toBind[b]);
        }
    }

    /** Each point's move from the bind pose to the standing pose. */
    double[] hang(Garments.Body body, boolean[] ok, float[] profile, double[] blend) {
        int nb = body.bones.length;
        double[][] standing = new double[nb][];
        for (int b = 0; b < nb; b++) {
            if (toBind[b] == null) continue;
            standing[b] = new double[12];
            Affine.multiply(body.stand[b], 0, toBind[b], 0, standing[b], 0);
        }
        double[] out = new double[ok.length * 12], m = new double[12], inv = new double[12];
        for (int v = 0; v < ok.length; v++) {
            if (!ok[v]) {
                out[v * 12] = out[v * 12 + 5] = out[v * 12 + 10] = 1;
                continue;
            }
            Arrays.fill(m, 0);
            for (int b = 0; b < nb; b++) {
                float w = profile[v * nb + b];
                if (w > 0f && standing[b] != null) for (int e = 0; e < 12; e++) m[e] += w * standing[b][e];
            }
            Affine.invert(blend, v * 12, inv);
            Affine.multiply(m, 0, inv, 0, out, v * 12);
        }
        return out;
    }
}
