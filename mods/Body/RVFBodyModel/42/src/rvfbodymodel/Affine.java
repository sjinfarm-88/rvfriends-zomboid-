package rvfbodymodel;

final class Affine {
    static final float[] IDENTITY = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};

    private Affine() {
    }

    static void multiply(float[] a, float[] b, double[] out) {
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 4; c++) {
                double s = 0;
                for (int k = 0; k < 4; k++) s += (double) a[r * 4 + k] * b[k * 4 + c];
                out[r * 4 + c] = s;
            }
        }
    }

    /** a * b for 3x4 matrices whose last row is 0 0 0 1. */
    static void multiply(double[] a, int ao, double[] b, int bo, double[] out, int oo) {
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 4; c++) {
                double s = c == 3 ? a[ao + r * 4 + 3] : 0;
                for (int k = 0; k < 3; k++) s += a[ao + r * 4 + k] * b[bo + k * 4 + c];
                out[oo + r * 4 + c] = s;
            }
        }
    }

    static void apply(double[] m, int off, float x, float y, float z, float[] out, int at) {
        out[at] = (float) (m[off] * x + m[off + 1] * y + m[off + 2] * z + m[off + 3]);
        out[at + 1] = (float) (m[off + 4] * x + m[off + 5] * y + m[off + 6] * z + m[off + 7]);
        out[at + 2] = (float) (m[off + 8] * x + m[off + 9] * y + m[off + 10] * z + m[off + 11]);
    }

    static void invert(double[] m, int off, double[] out) {
        double a = m[off], b = m[off + 1], c = m[off + 2];
        double d = m[off + 4], e = m[off + 5], f = m[off + 6];
        double g = m[off + 8], h = m[off + 9], i = m[off + 10];
        double c00 = e * i - f * h, c01 = c * h - b * i, c02 = b * f - c * e;
        double c10 = f * g - d * i, c11 = a * i - c * g, c12 = c * d - a * f;
        double c20 = d * h - e * g, c21 = b * g - a * h, c22 = a * e - b * d;
        double det = a * c00 + b * c10 + c * c20;
        double s = 1.0 / det;
        out[0] = c00 * s;
        out[1] = c01 * s;
        out[2] = c02 * s;
        out[4] = c10 * s;
        out[5] = c11 * s;
        out[6] = c12 * s;
        out[8] = c20 * s;
        out[9] = c21 * s;
        out[10] = c22 * s;
        double tx = m[off + 3], ty = m[off + 7], tz = m[off + 11];
        out[3] = -(out[0] * tx + out[1] * ty + out[2] * tz);
        out[7] = -(out[4] * tx + out[5] * ty + out[6] * tz);
        out[11] = -(out[8] * tx + out[9] * ty + out[10] * tz);
    }

    /** inverse(a) * b as a full 4x4, row by row. */
    static float[] inverseTimes(float[] a, double[] b) {
        double[] m = new double[12], inv = new double[12];
        for (int i = 0; i < 12; i++) m[i] = a[i];
        invert(m, 0, inv);
        float[] out = new float[16];
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 4; c++) {
                double s = c == 3 ? inv[r * 4 + 3] : 0;
                for (int k = 0; k < 3; k++) s += inv[r * 4 + k] * b[k * 4 + c];
                out[r * 4 + c] = (float) s;
            }
        }
        out[15] = 1f;
        return out;
    }

    static boolean wellConditioned(double[] m, int off, double maxCondition) {
        double[] l = {m[off], m[off + 1], m[off + 2], m[off + 4], m[off + 5], m[off + 6], m[off + 8], m[off + 9], m[off + 10]};
        double[] g = new double[9];
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 3; c++) {
                double s = 0;
                for (int k = 0; k < 3; k++) s += l[k * 3 + r] * l[k * 3 + c];
                g[r * 3 + c] = s;
            }
        }
        double[] eig = symmetricEigenvalues(g);
        double largest = eig[0], smallest = eig[2];
        if (!(largest > 0) || !(smallest > 0)) return false;
        double sMin = Math.sqrt(smallest);
        return sMin > 1e-9 && Math.sqrt(largest) / sMin < maxCondition;
    }

    static double[] symmetricEigenvalues(double[] a) {
        double p1 = a[1] * a[1] + a[2] * a[2] + a[5] * a[5];
        if (p1 == 0) {
            double[] d = {a[0], a[4], a[8]};
            java.util.Arrays.sort(d);
            return new double[]{d[2], d[1], d[0]};
        }
        double q = (a[0] + a[4] + a[8]) / 3;
        double p2 = (a[0] - q) * (a[0] - q) + (a[4] - q) * (a[4] - q) + (a[8] - q) * (a[8] - q) + 2 * p1;
        double p = Math.sqrt(p2 / 6);
        double b00 = (a[0] - q) / p, b11 = (a[4] - q) / p, b22 = (a[8] - q) / p, b01 = a[1] / p, b02 = a[2] / p, b12 = a[5] / p;
        double r = (b00 * (b11 * b22 - b12 * b12) - b01 * (b01 * b22 - b12 * b02) + b02 * (b01 * b12 - b11 * b02)) / 2;
        double phi = r <= -1 ? Math.PI / 3 : r >= 1 ? 0 : Math.acos(r) / 3;
        double e1 = q + 2 * p * Math.cos(phi);
        double e3 = q + 2 * p * Math.cos(phi + 2 * Math.PI / 3);
        return new double[]{e1, 3 * q - e1 - e3, e3};
    }

    static double[] boneScale(float[] bind, float f) {
        double[] b = new double[12];
        for (int i = 0; i < 12; i++) b[i] = bind[i];
        double[] inv = new double[12];
        invert(b, 0, inv);
        double[] bs = b.clone();
        for (int r = 0; r < 3; r++) {
            bs[r * 4 + 1] *= f;
            bs[r * 4 + 2] *= f;
        }
        double[] out = new double[12];
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 4; c++) {
                double s = 0;
                for (int k = 0; k < 3; k++) s += bs[r * 4 + k] * inv[k * 4 + c];
                if (c == 3) s += bs[r * 4 + 3];
                out[r * 4 + c] = s;
            }
        }
        return out;
    }

    static void blend(double[][] perBone, byte[] bones, float[] weights, int at, double[] out) {
        java.util.Arrays.fill(out, 0);
        double total = 0;
        for (int k = 0; k < 4; k++) {
            double w = weights[at + k];
            if (w <= 0) continue;
            double[] m = perBone[bones[at + k] & 0xff];
            if (m == null) {
                out[0] += w;
                out[5] += w;
                out[10] += w;
            } else {
                for (int e = 0; e < 12; e++) out[e] += w * m[e];
            }
            total += w;
        }
        if (total <= 0) {
            out[0] = out[5] = out[10] = 1;
        }
    }
}
