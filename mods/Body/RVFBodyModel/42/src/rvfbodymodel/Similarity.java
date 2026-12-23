package rvfbodymodel;

/** The turn, single scale and shift that carry one set of points closest to another (Horn 1987, unit quaternions). */
final class Similarity {
    private Similarity() {
    }

    /** Points are weighted by weight + floor. Returns a 3x4 matrix, row by row. */
    static double[] between(float[] from, float[] to, double[] weight, double floor) {
        int n = weight.length;
        double[] a = new double[3], b = new double[3];
        double total = 0, size = 0;
        for (int v = 0; v < n; v++) {
            double w = weight[v] + floor;
            total += w;
            for (int k = 0; k < 3; k++) {
                a[k] += w * from[v * 3 + k];
                b[k] += w * to[v * 3 + k];
            }
        }
        for (int k = 0; k < 3; k++) {
            a[k] /= total;
            b[k] /= total;
        }
        double[][] s = new double[3][3];
        for (int v = 0; v < n; v++) {
            double w = weight[v] + floor;
            for (int i = 0; i < 3; i++) {
                double x = from[v * 3 + i] - a[i];
                size += w * x * x;
                for (int j = 0; j < 3; j++) s[i][j] += w * x * (to[v * 3 + j] - b[j]);
            }
        }
        double[][] m = {
            {s[0][0] + s[1][1] + s[2][2], s[1][2] - s[2][1], s[2][0] - s[0][2], s[0][1] - s[1][0]},
            {s[1][2] - s[2][1], s[0][0] - s[1][1] - s[2][2], s[0][1] + s[1][0], s[2][0] + s[0][2]},
            {s[2][0] - s[0][2], s[0][1] + s[1][0], s[1][1] - s[0][0] - s[2][2], s[1][2] + s[2][1]},
            {s[0][1] - s[1][0], s[2][0] + s[0][2], s[1][2] + s[2][1], s[2][2] - s[0][0] - s[1][1]}};
        double[] q = new double[4];
        double scale = largest(m, q) / Math.max(size, 1e-18);
        double w = q[0], x = q[1], y = q[2], z = q[3];
        double[] r = {
            w * w + x * x - y * y - z * z, 2 * (x * y - w * z), 2 * (x * z + w * y),
            2 * (x * y + w * z), w * w - x * x + y * y - z * z, 2 * (y * z - w * x),
            2 * (x * z - w * y), 2 * (y * z + w * x), w * w - x * x - y * y + z * z};
        double[] out = new double[12];
        for (int i = 0; i < 3; i++) {
            out[i * 4 + 3] = b[i];
            for (int j = 0; j < 3; j++) {
                out[i * 4 + j] = scale * r[i * 3 + j];
                out[i * 4 + 3] -= out[i * 4 + j] * a[j];
            }
        }
        return out;
    }

    /** Largest eigenvalue of a symmetric 4x4 matrix by Jacobi rotations; its unit eigenvector goes to vector. */
    private static double largest(double[][] m, double[] vector) {
        double[][] e = {{1, 0, 0, 0}, {0, 1, 0, 0}, {0, 0, 1, 0}, {0, 0, 0, 1}};
        for (int sweep = 0; sweep < 50; sweep++) {
            double off = 0, on = 0;
            for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) if (i != j) off += m[i][j] * m[i][j]; else on += m[i][i] * m[i][i];
            if (off <= 1e-28 * on) break;
            for (int i = 0; i < 3; i++) {
                for (int j = i + 1; j < 4; j++) {
                    if (m[i][j] == 0) continue;
                    double angle = 0.5 * Math.atan2(2 * m[i][j], m[j][j] - m[i][i]), c = Math.cos(angle), s = Math.sin(angle);
                    for (int k = 0; k < 4; k++) {
                        double x = m[k][i], y = m[k][j];
                        m[k][i] = c * x - s * y;
                        m[k][j] = s * x + c * y;
                    }
                    for (int k = 0; k < 4; k++) {
                        double x = m[i][k], y = m[j][k];
                        m[i][k] = c * x - s * y;
                        m[j][k] = s * x + c * y;
                        double u = e[k][i], v = e[k][j];
                        e[k][i] = c * u - s * v;
                        e[k][j] = s * u + c * v;
                    }
                }
            }
        }
        int top = 0;
        for (int i = 1; i < 4; i++) if (m[i][i] > m[top][top]) top = i;
        for (int k = 0; k < 4; k++) vector[k] = e[k][top];
        return m[top][top];
    }
}
