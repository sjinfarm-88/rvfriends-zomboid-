package rvfbodymodel;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/** Lays the swinging grid into a mesh that hangs down the back, and shares the mesh out to the grid's bones. */
final class SwingRig {
    private static final int EVERY = 2, LEVELS = 24;
    private static final double REACH_OF_LENGTH = 1.7, SELVEDGE = 0.15, MOST = 0.9, PARTING = 0.012;

    final Swing.Rig rig = new Swing.Rig();
    /** Per vertex four bones and shares; bones from the first new one on are the swinging ones. */
    int[] bones;
    float[] shares;
    /** The vertices whose bones have changed. */
    final boolean[] swings;
    int moved;

    private final float[] at;
    private final int columns, rows;
    private final int[] boneRows;
    private final double pin, behind;
    private final boolean[] back;
    private final double[] loose;
    private final double[] left = new double[LEVELS + 1], right = new double[LEVELS + 1], hem = new double[LEVELS + 1];
    private double lowest;

    private SwingRig(float[] at, int[] bones, float[] shares, boolean[] back, SwingKind kind) {
        SwingKind.Cut cut = kind.cut;
        this.at = at;
        this.back = back;
        pin = kind.pin;
        columns = cut.columns;
        rows = cut.rows;
        boneRows = cut.boneRows;
        loose = loose(bones, shares, back);
        for (int v = 0; v < loose.length; v++) loose[v] *= Math.max(0, Math.min(1, (at[v * 3 + 2] - kind.behind) / PARTING));
        behind = kind.behind;
        swings = new boolean[at.length / 3];
    }

    /** A sheet hanging behind the body. Only what the back bones carry below pin is let go. */
    static SwingRig sheet(float[] at, int[] bones, float[] shares, boolean[] back, SwingKind kind) {
        SwingRig s = new SwingRig(at, bones, shares, back, kind);
        s.rig.bundled = kind.cut.isTail();
        s.outline();
        s.grid(bones, shares);
        s.share(bones, shares, back.length, kind.cut.fade);
        s.thickness();
        return s;
    }

    int newBones() {
        return ((columns - 1) / EVERY + 1) * boneRows.length;
    }

    /** How much of each vertex is carried by the back and not by an arm or the head. */
    private static double[] loose(int[] bones, float[] shares, boolean[] back) {
        double[] l = new double[bones.length / 4];
        for (int i = 0; i < bones.length; i++) if (bones[i] >= 0 && back[bones[i]]) l[i / 4] += shares[i];
        return l;
    }

    private void outline() {
        double low = Double.MAX_VALUE;
        for (int v = 1; v < at.length; v += 3) if (at[v + 1] > behind) low = Math.min(low, at[v]);
        double tall = (pin - low) / LEVELS;
        for (int l = 0; l <= LEVELS; l++) {
            double y = low + l * tall, reach = tall;
            left[l] = Double.MAX_VALUE;
            right[l] = -Double.MAX_VALUE;
            while (left[l] > right[l] && reach < 1) {
                for (int v = 0; v < at.length; v += 3) {
                    if (Math.abs(at[v + 1] - y) > reach || loose[v / 3] < 0.9) continue;
                    left[l] = Math.min(left[l], at[v]);
                    right[l] = Math.max(right[l], at[v]);
                }
                reach *= 1.5;
            }
        }
        int narrow = 0;
        for (int l = 1; l <= LEVELS * 2 / 3; l++) if (right[l] - left[l] < right[narrow] - left[narrow]) narrow = l;
        for (int l = narrow + 1; l <= LEVELS; l++) {
            left[l] = Math.min(left[l], left[l - 1]);
            right[l] = Math.max(right[l], right[l - 1]);
        }
        smooth(left);
        smooth(right);
        Arrays.fill(hem, Double.MAX_VALUE);
        for (int v = 0; v < at.length; v += 3) {
            if (at[v + 1] > pin || at[v + 2] <= behind) continue;
            int u = (int) Math.round(across(at[v], at[v + 1], low) * LEVELS);
            hem[u] = Math.min(hem[u], at[v + 1]);
        }
        for (int u = 0; u <= LEVELS; u++) if (hem[u] > pin) hem[u] = u > 0 ? hem[u - 1] : low;
        if (rig.bundled) Arrays.fill(hem, low);
        else smooth(hem);
        lowest = low;
    }

    private static void smooth(double[] a) {
        for (int k = 0; k < 2; k++) {
            double[] b = a.clone();
            for (int i = 0; i < a.length; i++) a[i] = (b[Math.max(0, i - 1)] + 2 * b[i] + b[Math.min(a.length - 1, i + 1)]) / 4;
        }
    }

    private static double read(double[] a, double t) {
        double x = Math.max(0, Math.min(1, t)) * (a.length - 1);
        int i = Math.min(a.length - 2, (int) x);
        return a[i] + (a[i + 1] - a[i]) * (x - i);
    }

    private double across(double x, double y, double low) {
        double t = (y - low) / (pin - low), l = read(left, t), r = read(right, t);
        return Math.max(0, Math.min(1, (x - l) / Math.max(1e-6, r - l)));
    }

    private void grid(int[] bones, float[] shares) {
        rig.columns = columns;
        rig.rows = rows;
        rig.every = EVERY;
        rig.boneRows = boneRows;
        int n = columns * rows;
        rig.worn = rig.rest = new double[n * 3];
        rig.carriers = new int[n * 4];
        rig.shares = new double[n * 4];
        rig.reach = new double[n];
        for (int r = 0; r < rows; r++) {
            for (int c = 0; c < columns; c++) {
                int i = r * columns + c;
                double u = (double) c / (columns - 1), y = pin + (read(hem, u) - pin) * r / (rows - 1), t = (y - lowest) / (pin - lowest);
                double x = read(left, t) + (read(right, t) - read(left, t)) * u;
                rig.rest[i * 3] = x;
                rig.rest[i * 3 + 1] = y;
                rig.rest[i * 3 + 2] = depth(x, y);
                rig.reach[i] = REACH_OF_LENGTH * (pin - y);
                carriers(bones, shares, i);
            }
        }
    }

    private double depth(double x, double y) {
        double sum = 0, all = 0, wide = 0.03;
        while (all < 1e-6 && wide < 1) {
            for (int v = 0; v < at.length; v += 3) {
                if (at[v + 2] <= behind) continue;
                double dx = (at[v] - x) / wide, dy = (at[v + 1] - y) / wide, w = Math.exp(-(dx * dx + dy * dy) / 2);
                sum += w * at[v + 2];
                all += w;
            }
            wide *= 1.6;
        }
        return sum / all;
    }

    /** How far the folds reach in towards the body from the grid that stands for them. */
    double folds() {
        double[] in = new double[at.length / 3];
        int n = 0;
        for (int v = 0; v < in.length; v++) {
            double x = at[v * 3], y = Math.min(at[v * 3 + 1], pin), u = across(x, y, lowest);
            if (swings[v] && u > SELVEDGE && u < 1 - SELVEDGE) in[n++] = laid(u, (pin - y) / (pin - read(hem, u))) - at[v * 3 + 2];
        }
        Arrays.sort(in, 0, n);
        return n == 0 ? 0 : in[(int) (0.95 * (n - 1))];
    }

    private void thickness() {
        rig.inward = new double[columns * rows];
        rig.outward = new double[columns * rows];
        rig.innermost = new double[columns * rows];
        rig.outermost = new double[columns * rows];
        List<List<Double>> near = new ArrayList<>();
        for (int i = 0; i < columns * rows; i++) near.add(new ArrayList<>());
        for (int v = 0; v < swings.length; v++) {
            if (!swings[v]) continue;
            double x = at[v * 3], y = Math.min(at[v * 3 + 1], pin), u = across(x, y, lowest), d = Math.max(0, Math.min(1, (pin - y) / (pin - read(hem, u))));
            near.get((int) Math.round(d * (rows - 1)) * columns + (int) Math.round(u * (columns - 1))).add(at[v * 3 + 2] - laid(u, d));
        }
        for (int i = 0; i < near.size(); i++) {
            List<Double> z = near.get(i);
            if (z.isEmpty()) continue;
            Collections.sort(z);
            rig.inward[i] = Math.max(0, -z.get((int) ((1 - MOST) * (z.size() - 1))));
            rig.outward[i] = Math.max(0, z.get((int) (MOST * (z.size() - 1))));
            rig.innermost[i] = Math.max(0, -z.get(0));
            rig.outermost[i] = Math.max(0, z.get(z.size() - 1));
        }
    }

    private double laid(double u, double d) {
        double cu = u * (columns - 1), ru = Math.max(0, Math.min(1, d)) * (rows - 1);
        int c = Math.min(columns - 2, (int) cu), r = Math.min(rows - 2, (int) ru), i = (r * columns + c) * 3 + 2, below = i + columns * 3;
        double fc = cu - c, fr = ru - r;
        double[] z = rig.rest;
        return (z[i] * (1 - fc) + z[i + 3] * fc) * (1 - fr) + (z[below] * (1 - fc) + z[below + 3] * fc) * fr;
    }

    private void carriers(int[] bones, float[] shares, int i) {
        double[] sum = new double[back.length];
        double found = 0, all = 0;
        for (double wide = 0.04; found < 1e-6 && wide < 1; wide *= 1.6) {
            for (int v = 0; v < at.length / 3; v++) {
                double dx = (at[v * 3] - rig.rest[i * 3]) / wide, dy = (at[v * 3 + 1] - rig.rest[i * 3 + 1]) / wide, dz = (at[v * 3 + 2] - rig.rest[i * 3 + 2]) / wide;
                double w = Math.exp(-(dx * dx + dy * dy + dz * dz) / 2);
                for (int k = v * 4; k < v * 4 + 4; k++) {
                    if (bones[k] < 0 || !back[bones[k]]) continue;
                    sum[bones[k]] += w * shares[k];
                    found += w * shares[k];
                }
            }
        }
        for (int k = 0; k < 4; k++) {
            int best = 0;
            for (int b = 1; b < sum.length; b++) if (sum[b] > sum[best]) best = b;
            rig.carriers[i * 4 + k] = best;
            rig.shares[i * 4 + k] = sum[best];
            all += sum[best];
            sum[best] = 0;
        }
        for (int k = 0; k < 4; k++) rig.shares[i * 4 + k] /= Math.max(all, 1e-12);
    }

    private void share(int[] oldBones, float[] oldShares, int first, double fade) {
        bones = oldBones.clone();
        shares = oldShares.clone();
        int wide = (columns - 1) / EVERY + 1;
        for (int v = 0; v < at.length / 3; v++) {
            double y = at[v * 3 + 1], own = Math.max(0, Math.min(1, (pin + fade - y) / fade)) * loose[v];
            if (own <= 0) continue;
            double u = across(at[v * 3], Math.min(y, pin), lowest), d = Math.max(0, Math.min(1, (pin - y) / (pin - read(hem, u))));
            double cu = u * (wide - 1), row = d * (rows - 1);
            int c = Math.min(wide - 2, (int) cu), r = rig.boneRowAbove(row);
            double fc = cu - c, fr = rig.pastBoneRow(r, row);
            int[] b = {first + r * wide + c, first + r * wide + c + 1, first + (r + 1) * wide + c, first + (r + 1) * wide + c + 1};
            double[] w = {(1 - fc) * (1 - fr), fc * (1 - fr), (1 - fc) * fr, fc * fr};
            if (own < 0.98) mix(v, b, w, own, fr > 0.5);
            for (int k = 0; k < 4; k++) {
                bones[v * 4 + k] = b[k];
                shares[v * 4 + k] = (float) w[k];
            }
            swings[v] = true;
            moved++;
        }
    }

    /** In the seam the two strongest body bones share the vertex with the two bones of the hung row. */
    private void mix(int v, int[] b, double[] w, double own, boolean lower) {
        if (lower) {
            b[0] = b[2];
            b[1] = b[3];
        }
        double side = w[0] + w[2];
        int one = 0, two = 1;
        for (int k = 0; k < 4; k++) if (shares[v * 4 + k] > shares[v * 4 + one]) one = k;
        if (one == 1) two = 0;
        for (int k = 0; k < 4; k++) if (k != one && shares[v * 4 + k] > shares[v * 4 + two]) two = k;
        double all = shares[v * 4 + one] + shares[v * 4 + two];
        b[2] = bones[v * 4 + one];
        b[3] = bones[v * 4 + two];
        w[0] = own * side;
        w[1] = own * (1 - side);
        w[2] = (1 - own) * shares[v * 4 + one] / all;
        w[3] = (1 - own) * shares[v * 4 + two] / all;
    }
}
