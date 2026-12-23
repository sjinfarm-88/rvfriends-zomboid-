package rvfbodymodel;

/** The outside of a swinging cloak as it hangs now, seen from the bind pose of the trunk: long hair lies on it and follows it. */
final class Drape {
    private static final double MM = 1 / 1840.0, BESIDE = 55 * MM, THROUGH = 200 * MM, FOLLOWS = 150 * MM;
    private static final int FINE = 2, REACH = 6;

    private final int wide, tall;
    private double[] last, next;
    private final double[] now, before, out;
    private double follow, off;
    private int near;
    private boolean drawn, beside;

    Drape(Swing.Rig rig) {
        wide = (rig.columns - 1) * FINE + 1;
        tall = Math.min(REACH, rig.rows - 1) * FINE + 1;
        last = new double[wide * tall * 3];
        next = new double[wide * tall * 3];
        now = new double[wide * tall * 3];
        before = new double[wide * tall * 3];
        out = new double[wide * tall * 3];
    }

    void draw(double[] gridPoints, int columns) {
        double[] old = last;
        last = next;
        next = old;
        for (int r = 0; r < tall; r++) {
            int above = r / FINE, below = Math.min(above + 1, (tall - 1) / FINE);
            double fr = (double) (r % FINE) / FINE;
            for (int c = 0; c < wide; c++) {
                int left = c / FINE, right = Math.min(left + 1, columns - 1);
                double fc = (double) (c % FINE) / FINE;
                for (int e = 0; e < 3; e++) {
                    double high = gridPoints[(above * columns + left) * 3 + e] * (1 - fc) + gridPoints[(above * columns + right) * 3 + e] * fc;
                    double low = gridPoints[(below * columns + left) * 3 + e] * (1 - fc) + gridPoints[(below * columns + right) * 3 + e] * fc;
                    next[(r * wide + c) * 3 + e] = high * (1 - fr) + low * fr;
                }
            }
        }
        if (!drawn) System.arraycopy(next, 0, last, 0, next.length);
        drawn = true;
    }

    /** At a part of the frame. follow: how much of its own way hair near the cloak gives up for the cloak's in this step. */
    void at(double part, double follow) {
        this.follow = follow;
        System.arraycopy(now, 0, before, 0, now.length);
        for (int i = 0; i < now.length; i++) now[i] = last[i] + (next[i] - last[i]) * part;
        for (int r = 0; r < tall; r++) {
            for (int c = 0; c < wide; c++) {
                Swing.cross(now, (r * wide + Math.max(0, c - 1)) * 3, (r * wide + Math.min(wide - 1, c + 1)) * 3, (Math.min(tall - 1, r + 1) * wide + c) * 3, (Math.max(0, r - 1) * wide + c) * 3, out, (r * wide + c) * 3);
            }
        }
    }

    void nearest(double[] p) {
        double best = Double.MAX_VALUE;
        for (int i = 0; i < now.length; i += 3) {
            double dx = p[0] - now[i], dy = p[1] - now[i + 1], dz = p[2] - now[i + 2], d = dx * dx + dy * dy + dz * dz;
            if (d < best) {
                best = d;
                near = i;
            }
        }
        outside(p);
        beside = off > -THROUGH && best - off * off < BESIDE * BESIDE;
    }

    private void outside(double[] p) {
        off = 0;
        for (int e = 0; e < 3; e++) off += (p[e] - now[near + e]) * out[near + e];
    }

    /** Hair just above the cloak moves along with it instead of being tossed up. */
    boolean takeAlong(double[] p, double[] seen, int o, double margin, double[] move) {
        double part = follow * Math.min(1, 1 - (off - margin) / FOLLOWS);
        if (!beside || part <= 0) return false;
        for (int e = 0; e < 3; e++) move[e] = part * (now[near + e] - before[near + e] - p[e] + seen[o + e]);
        return true;
    }

    boolean lift(double[] p, double margin, double[] move) {
        outside(p);
        if (off >= margin || !beside) return false;
        for (int e = 0; e < 3; e++) move[e] = out[near + e] * (margin - off);
        return true;
    }
}
