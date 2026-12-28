package rvflimbs;

import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

public final class SkinnedShape {
    private static final String[] FROM_THE_TRUNK_OUT = {"Spine", "Pelvis", "Neck", "Clavicle", "Thigh", "UpperArm", "Calf", "Forearm", "Foot", "Hand"};
    public final float[] points;
    public final float[] uv;
    public final int[] triangles;
    public final float[] weights;
    public final int[] bones;
    public final String[] names;
    private final double[][] toBone;
    private final Map<String, Integer> indexOf = new HashMap<>();

    public SkinnedShape(float[] points, float[] uv, int[] triangles, float[] weights, int[] bones, String[] names, double[][] toBone) {
        this.points = points;
        this.uv = uv;
        this.triangles = triangles;
        this.weights = weights;
        this.bones = bones;
        this.names = names;
        this.toBone = toBone;
        for (int i = 0; i < names.length; i++) if (names[i] != null) indexOf.put(names[i], i);
    }

    public SkinnedShape without(byte[] partOfDot, int part) {
        int[] kept = new int[triangles.length];
        int n = 0;
        for (int t = 0; t < triangles.length; t += 3) {
            int a = triangles[t] * 2, b = triangles[t + 1] * 2, c = triangles[t + 2] * 2;
            int x = dot((uv[a] + uv[b] + uv[c]) / 3), y = dot((uv[a + 1] + uv[b + 1] + uv[c + 1]) / 3);
            if (partOfDot[y * SkinEnd.SIZE + x] == part) continue;
            for (int k = 0; k < 3; k++) kept[n++] = triangles[t + k];
        }
        return new SkinnedShape(points, uv, Arrays.copyOf(kept, n), weights, bones, names, toBone);
    }

    private static int dot(float place) {
        return Math.max(0, Math.min(SkinEnd.SIZE - 1, (int) (place * SkinEnd.SIZE)));
    }

    int boneCalled(String name) {
        Integer i = name == null ? null : indexOf.get(name);
        return i == null || toBone[i] == null ? -1 : i;
    }

    public double[] joint(String bone) {
        Integer i = indexOf.get(bone);
        if (i == null || toBone[i] == null) return null;
        double[] m = inverse(toBone[i]);
        return m == null ? null : new double[] {m[3], m[7], m[11]};
    }

    public double[] restingLike(SkinnedShape other) {
        double[][] way = new double[names.length][];
        for (int i = 0; i < names.length; i++) {
            Integer j = names[i] == null ? null : other.indexOf.get(names[i]);
            if (j == null || toBone[i] == null || other.toBone[j] == null) continue;
            double[] back = inverse(other.toBone[j]);
            if (back != null) way[i] = times(back, toBone[i]);
        }
        double[] ofTrunk = nearestTheTrunk(way);
        for (int i = 0; i < way.length; i++) if (way[i] == null) way[i] = ofTrunk;
        double[] out = new double[points.length];
        for (int v = 0; v < points.length / 3; v++) {
            double x = points[v * 3], y = points[v * 3 + 1], z = points[v * 3 + 2], sum = 0;
            for (int k = v * 4; k < v * 4 + 4; k++) {
                double w = weights[k];
                if (w <= 0) continue;
                double[] m = way[bones[k]];
                if (m == null) continue;
                for (int r = 0; r < 3; r++) out[v * 3 + r] += w * (m[r * 4] * x + m[r * 4 + 1] * y + m[r * 4 + 2] * z + m[r * 4 + 3]);
                sum += w;
            }
            for (int r = 0; r < 3; r++) out[v * 3 + r] = sum > 0 ? out[v * 3 + r] / sum : Double.NaN;
        }
        return out;
    }

    private double[] nearestTheTrunk(double[][] way) {
        for (String part : FROM_THE_TRUNK_OUT) {
            for (int i = 0; i < way.length; i++) if (way[i] != null && names[i].contains(part)) return way[i];
        }
        return null;
    }

    double[][] ways(Map<String, double[]> ofBones) {
        double[][] ways = new double[names.length][];
        for (int i = 0; i < ways.length; i++) ways[i] = names[i] == null ? null : ofBones.get(names[i]);
        return ways;
    }

    double[] moved(double[] from, Map<String, double[]> ofBones) {
        double[][] ways = ways(ofBones);
        double[] to = new double[from.length];
        for (int v = 0; v < from.length / 3; v++) {
            double[] m = mixed(weights, bones, v * 4, ways);
            for (int r = 0; r < 3; r++) to[v * 3 + r] = m[r * 4] * from[v * 3] + m[r * 4 + 1] * from[v * 3 + 1] + m[r * 4 + 2] * from[v * 3 + 2] + m[r * 4 + 3];
        }
        return to;
    }

    static double[] mixed(float[] weights, int[] bones, int at, double[][] ways) {
        double[] m = new double[12];
        double all = 0;
        for (int k = at; k < at + 4; k++) {
            double w = weights[k];
            if (w <= 0 || ways[bones[k]] == null) continue;
            all += w;
            for (int i = 0; i < 12; i++) m[i] += w * ways[bones[k]][i];
        }
        for (int i = 0; i < 12; i++) m[i] = all > 0 ? m[i] / all : i % 5 == 0 ? 1 : 0;
        return m;
    }

    static double[] times(double[] a, double[] b) {
        double[] m = new double[12];
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 4; c++) m[r * 4 + c] = a[r * 4] * b[c] + a[r * 4 + 1] * b[4 + c] + a[r * 4 + 2] * b[8 + c] + (c == 3 ? a[r * 4 + 3] : 0);
        }
        return m;
    }

    static double[] inverse(double[] a) {
        double c0 = a[5] * a[10] - a[6] * a[9], c1 = a[6] * a[8] - a[4] * a[10], c2 = a[4] * a[9] - a[5] * a[8];
        double det = a[0] * c0 + a[1] * c1 + a[2] * c2;
        if (Math.abs(det) < 1e-18) return null;
        double[] m = {
            c0 / det, (a[2] * a[9] - a[1] * a[10]) / det, (a[1] * a[6] - a[2] * a[5]) / det, 0,
            c1 / det, (a[0] * a[10] - a[2] * a[8]) / det, (a[2] * a[4] - a[0] * a[6]) / det, 0,
            c2 / det, (a[1] * a[8] - a[0] * a[9]) / det, (a[0] * a[5] - a[1] * a[4]) / det, 0
        };
        for (int r = 0; r < 3; r++) m[r * 4 + 3] = -(m[r * 4] * a[3] + m[r * 4 + 1] * a[7] + m[r * 4 + 2] * a[11]);
        return m;
    }
}
