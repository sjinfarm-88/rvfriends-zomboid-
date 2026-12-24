package rvfbodymodel;

import java.util.Arrays;

/** The way back from a posed trunk to its bind pose, blended from hip to chest by height as the skin of the back is. */
final class Trunk {
    private static final String[] BONES = {"Bip01_Pelvis", "Bip01_Spine", "Bip01_Spine1"};
    static final int COUNT = BONES.length, NUMBERS = COUNT * 12;
    private static final int ROWS = 48;
    private static final double LOW = 0.45, TALL = 0.45;

    private final int[] bones = new int[COUNT];
    private final double[] shares = new double[ROWS * COUNT];

    Trunk(Garments.Body body) {
        for (int k = 0; k < COUNT; k++) bones[k] = body.indexOf(BONES[k]);
        for (int i = 0; i < body.cloudBones.length; i++) {
            float x = body.cloud[i / 4 * 6], y = body.cloud[i / 4 * 6 + 1], z = body.cloud[i / 4 * 6 + 2];
            if (z < 0 || Math.abs(x) > 0.08) continue;
            for (int k = 0; k < COUNT; k++) if ((body.cloudBones[i] & 0xFF) == bones[k]) shares[row(y) * COUNT + k] += body.cloudWeights[i];
        }
        for (int r = 0; r < ROWS; r++) {
            double all = 0;
            for (int k = 0; k < COUNT; k++) all += shares[r * COUNT + k];
            if (all <= 0) System.arraycopy(shares, Math.max(0, r - 1) * COUNT, shares, r * COUNT, COUNT);
            else for (int k = 0; k < COUNT; k++) shares[r * COUNT + k] /= all;
        }
    }

    private static int row(double y) {
        return (int) Math.max(0, Math.min(ROWS - 1, (y - LOW) / TALL * ROWS));
    }

    /** posed: each bone's way from the bind pose to where it is, 12 numbers by rows. */
    void back(float[] posed, double[] out) {
        double[] there = new double[12], back = new double[12];
        for (int k = 0; k < COUNT; k++) {
            for (int e = 0; e < 12; e++) there[e] = posed[bones[k] * 12 + e];
            Affine.invert(there, 0, back);
            System.arraycopy(back, 0, out, k * 12, 12);
        }
    }

    void blend(double[] ways, double y, double[] out) {
        Arrays.fill(out, 0);
        int r = row(y) * COUNT;
        for (int k = 0; k < COUNT; k++) if (shares[r + k] > 0) for (int e = 0; e < 12; e++) out[e] += shares[r + k] * ways[k * 12 + e];
    }
}
