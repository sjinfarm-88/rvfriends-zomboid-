package rvfbodymodel;

/** Clothes that replace the chest or the arms rest on the shoulders, instead of standing off them like pads. */
final class Shoulders {
    static final int UPPER_BODY = 1 << 3 | 1 << 5 | 1 << 12;
    static final float EASE = 0.0033f;
    static final float SETTLE = 0.6f;
    static final float FLAT_FROM = 0.1f;
    static final float FLAT_TO = 0.6f;
    private static final String[] BONES = {"Bip01_Neck", "Bip01_Spine1", "Bip01_L_Clavicle", "Bip01_R_Clavicle", "Bip01_L_UpperArm", "Bip01_R_UpperArm"};

    private Shoulders() {
    }

    /** Where the skin below faces up, takes away most of the air above EASE. Outer layers stay outside inner ones. */
    static void rest(Garments.Body body, float[] g, boolean[] ok, float[] share, double[] stand) {
        boolean[] shoulder = new boolean[body.bones.length];
        for (String bone : BONES) if (body.indexOf(bone) >= 0) shoulder[body.indexOf(bone)] = true;
        int[] idx = new int[Clearance.K];
        float[] dist = new float[Clearance.K], hung = new float[3];
        double[] inv = new double[12];
        Clearance.Side side = new Clearance.Side();
        for (int v = 0; v < ok.length; v++) {
            if (!ok[v]) continue;
            int found = body.cloudGrid.nearest(g[v * 3], g[v * 3 + 1], g[v * 3 + 2], Clearance.K, Clearance.QUERY, idx, dist);
            if (found == 0 || dist[0] >= Clearance.REACH) continue;
            Affine.apply(stand, v * 12, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], hung, 0);
            side.of(body.standing(), 6, idx, found, hung[0], hung[1], hung[2]);
            double flat = Math.min(1, (side.n[1] - FLAT_FROM) / (FLAT_TO - FLAT_FROM));
            if (flat <= 0 || side.d <= EASE) continue;
            double there = 0;
            for (int j = 0; j < found; j++) {
                for (int k = idx[j] * 4; k < idx[j] * 4 + 4; k++) if (shoulder[body.cloudBones[k] & 0xff]) there += side.w[j] * body.cloudWeights[k];
            }
            double down = SETTLE * flat * there * share[v] * (side.d - EASE);
            Affine.invert(stand, v * 12, inv);
            for (int k = 0; k < 3; k++) {
                g[v * 3 + k] -= (float) (down * (inv[k * 4] * side.n[0] + inv[k * 4 + 1] * side.n[1] + inv[k * 4 + 2] * side.n[2]));
            }
        }
    }
}
