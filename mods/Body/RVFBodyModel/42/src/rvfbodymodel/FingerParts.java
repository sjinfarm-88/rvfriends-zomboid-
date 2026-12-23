package rvfbodymodel;

/** The game's hand is a mitten and ours has free fingers, so a glove's finger plates and tubes each move as one piece and keep their shape. */
final class FingerParts {
    private static final String[] BONES = {"Bip01_L_Finger0", "Bip01_L_Finger1", "Bip01_R_Finger0", "Bip01_R_Finger1"};
    private static final double ON_A_FINGER = 0.5, SHARE = 0.35;
    private static final int LEAST_POINTS = 4;
    private static final String[] SIDES = {"L", "R"};
    private static final int[] HAND_MASKS = {1 << 4, 1 << 6};
    private static final double WRIST = 0.5, ALL_HAND = 0.95;

    private FingerParts() {
    }

    /** p are the points on the game's body, g where they follow our skin to; first names one point for all that touch. */
    static void keepWhole(Garments.Body body, float[] p, float[] g, boolean[] ok, float[] profile, int[] elements, int[] first) {
        int n = ok.length;
        double[] finger = new double[n];
        boolean any = false;
        for (int v = 0; v < n; v++) {
            finger[v] = onFingers(body, profile, v);
            any |= ok[v] && finger[v] > ON_A_FINGER;
        }
        if (!any) return;
        int[] piece = pieces(elements, first);
        int[] size = new int[n];
        double[] share = new double[n];
        boolean[] touched = new boolean[n], loose = new boolean[n];
        for (int v = 0; v < n; v++) {
            int r = piece[v];
            size[r]++;
            share[r] += finger[v];
            touched[r] |= ok[v] && finger[v] > ON_A_FINGER;
            loose[r] |= !ok[v];
        }
        for (int r = 0; r < n; r++) {
            if (touched[r] && !loose[r] && size[r] >= LEAST_POINTS && share[r] / size[r] > SHARE) moveWhole(piece, r, size[r], p, g);
        }
    }

    static double onFingers(Garments.Body body, float[] profile, int v) {
        double sum = 0;
        for (String bone : BONES) {
            int b = body.indexOf(bone);
            if (b >= 0) sum += profile[v * body.bones.length + b];
        }
        return sum;
    }

    /** A glove that hides the whole hand need not follow it: from the wrist on it moves as one piece and bends as its maker meant.
     *  Returns how much each point does so, 0 to 1. */
    static float[] keepGloves(Garments.Body body, int hidden, float[] p, float[] g, boolean[] ok, float[] profile) {
        int n = ok.length, nb = body.bones.length;
        float[] kept = new float[n];
        for (int side = 0; side < 2; side++) {
            int hand = body.indexOf("Bip01_" + SIDES[side] + "_Hand"), one = body.indexOf(BONES[side * 2]), two = body.indexOf(BONES[side * 2 + 1]);
            if ((hidden & HAND_MASKS[side]) == 0 || hand < 0 || one < 0 || two < 0) continue;
            double[] palm = new double[n], part = new double[n];
            int found = 0;
            for (int v = 0; v < n; v++) {
                if (!ok[v]) continue;
                double onHand = profile[v * nb + hand], all = onHand + profile[v * nb + one] + profile[v * nb + two];
                part[v] = Math.max(0, Math.min(1, (all - WRIST) / (ALL_HAND - WRIST)));
                if (all <= ALL_HAND || onHand < all / 2) continue;
                palm[v] = 1;
                found++;
            }
            if (found < LEAST_POINTS) continue;
            double[] m = Similarity.between(p, g, palm, 0);
            for (int v = 0; v < n; v++) {
                if (part[v] <= 0) continue;
                kept[v] = (float) part[v];
                for (int k = 0; k < 3; k++) g[v * 3 + k] += (float) (part[v] * (moved(m, p, v, k) - g[v * 3 + k]));
            }
        }
        return kept;
    }

    private static double moved(double[] m, float[] p, int v, int k) {
        return m[k * 4] * p[v * 3] + m[k * 4 + 1] * p[v * 3 + 1] + m[k * 4 + 2] * p[v * 3 + 2] + m[k * 4 + 3];
    }

    private static void moveWhole(int[] piece, int r, int size, float[] p, float[] g) {
        float[] from = new float[size * 3], to = new float[size * 3];
        int i = 0;
        for (int v = 0; v < piece.length; v++) {
            if (piece[v] != r) continue;
            System.arraycopy(p, v * 3, from, i, 3);
            System.arraycopy(g, v * 3, to, i, 3);
            i += 3;
        }
        double[] m = Similarity.between(from, to, new double[size], 1);
        for (int v = 0; v < piece.length; v++) {
            if (piece[v] == r) for (int k = 0; k < 3; k++) g[v * 3 + k] = (float) moved(m, p, v, k);
        }
    }

    /** One number for all points that faces or touching copies join. */
    private static int[] pieces(int[] elements, int[] first) {
        int[] up = new int[first.length];
        for (int v = 0; v < up.length; v++) up[v] = v;
        for (int v = 0; v < up.length; v++) join(up, v, first[v]);
        for (int f = 0; f + 2 < elements.length; f += 3) {
            join(up, elements[f], elements[f + 1]);
            join(up, elements[f], elements[f + 2]);
        }
        for (int v = 0; v < up.length; v++) up[v] = root(up, v);
        return up;
    }

    private static void join(int[] up, int a, int b) {
        int x = root(up, a), y = root(up, b);
        if (x != y) up[Math.max(x, y)] = Math.min(x, y);
    }

    private static int root(int[] up, int v) {
        while (up[v] != v) {
            up[v] = up[up[v]];
            v = up[v];
        }
        return v;
    }
}
