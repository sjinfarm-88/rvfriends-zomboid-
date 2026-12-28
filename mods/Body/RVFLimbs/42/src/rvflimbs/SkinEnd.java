package rvflimbs;

import java.io.ByteArrayOutputStream;
import java.util.zip.CRC32;
import java.util.zip.Deflater;

public final class SkinEnd {
    public static final int SIZE = 1024;
    private static final double MM = 1840, NOT_ON_THIS_LIMB = -60, SHARE = 1e-6;

    private SkinEnd() {
    }

    public enum Bone {
        UPPER_ARM("UpperArm", "Forearm", "UpperArm", "Forearm", "Hand", "Finger"),
        FOREARM("Forearm", "Hand", "Forearm", "Hand", "Finger"),
        THIGH("Thigh", "Calf", "Thigh", "Calf", "Foot", "Toe"),
        CALF("Calf", "Foot", "Calf", "Foot", "Toe");

        final String name, next;
        final String[] down;

        Bone(String name, String next, String... down) {
            this.name = name;
            this.next = next;
            this.down = down;
        }

        public boolean arm() {
            return this == UPPER_ARM || this == FOREARM;
        }

        public static Bone of(String skeletonName) {
            for (Bone b : values()) if (skeletonName.endsWith("_" + b.name)) return b;
            return null;
        }
    }

    public static byte[] stays(SkinnedShape body, char side, Bone bone, double mmBelowJoint, byte[] partOfDot, int part) {
        double[] from = body.joint("Bip01_" + side + "_" + bone.name), to = body.joint("Bip01_" + side + "_" + bone.next);
        if (from == null || to == null || body.uv == null) return null;
        double ux = to[0] - from[0], uy = to[1] - from[1], uz = to[2] - from[2], length = Math.sqrt(ux * ux + uy * uy + uz * uz);
        boolean[] below = new boolean[body.names.length];
        for (int i = 0; i < below.length; i++) {
            for (String down : bone.down) below[i] |= body.names[i] != null && body.names[i].contains("_" + side + "_" + down);
        }
        float[] past = new float[body.points.length / 3];
        for (int v = 0; v < past.length; v++) {
            double share = 0;
            for (int k = v * 4; k < v * 4 + 4; k++) if (body.weights[k] > 0 && below[body.bones[k]]) share += body.weights[k];
            double along = ((body.points[v * 3] - from[0]) * ux + (body.points[v * 3 + 1] - from[1]) * uy + (body.points[v * 3 + 2] - from[2]) * uz) / length * MM;
            past[v] = (float) (share > SHARE ? along - mmBelowJoint : NOT_ON_THIS_LIMB);
        }
        float[] dots = drawn(body, past);
        spread(dots);
        byte[] stays = new byte[SIZE * SIZE];
        for (int i = 0; i < stays.length; i++) stays[i] = (byte) (partOfDot[i] == part && !(dots[i] > 0) ? 1 : 0);
        return stays;
    }

    private static float[] drawn(SkinnedShape body, float[] past) {
        float[] dots = new float[SIZE * SIZE];
        java.util.Arrays.fill(dots, Float.NaN);
        double[] x = new double[3], y = new double[3];
        for (int t = 0; t < body.triangles.length; t += 3) {
            for (int k = 0; k < 3; k++) {
                x[k] = body.uv[body.triangles[t + k] * 2] * SIZE - .5;
                y[k] = body.uv[body.triangles[t + k] * 2 + 1] * SIZE - .5;
            }
            double x0 = Math.min(x[0], Math.min(x[1], x[2])), x1 = Math.max(x[0], Math.max(x[1], x[2])), y0 = Math.min(y[0], Math.min(y[1], y[2])), y1 = Math.max(y[0], Math.max(y[1], y[2]));
            double twice = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0]);
            if (Math.abs(twice) < 1e-9 || x1 - x0 >= SIZE / 2 || y1 - y0 >= SIZE / 2) continue;
            float a = past[body.triangles[t]], b = past[body.triangles[t + 1]], c = past[body.triangles[t + 2]];
            for (int row = Math.max(0, (int) Math.floor(y0)); row <= Math.min(SIZE - 1, (int) Math.ceil(y1)); row++) {
                for (int col = Math.max(0, (int) Math.floor(x0)); col <= Math.min(SIZE - 1, (int) Math.ceil(x1)); col++) {
                    double p = ((col - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (row - y[0])) / twice, q = ((x[1] - x[0]) * (row - y[0]) - (col - x[0]) * (y[1] - y[0])) / twice;
                    if (p >= -1e-6 && q >= -1e-6 && p + q <= 1 + 1e-6) dots[row * SIZE + col] = (float) (a + p * (b - a) + q * (c - a));
                }
            }
        }
        return dots;
    }

    private static void spread(float[] dots) {
        int[] queue = new int[dots.length];
        int end = 0;
        for (int i = 0; i < dots.length; i++) if (!Float.isNaN(dots[i])) queue[end++] = i;
        int[] around = {-1, 1, -SIZE, SIZE, -SIZE - 1, -SIZE + 1, SIZE - 1, SIZE + 1};
        for (int next = 0; next < end; next++) {
            int i = queue[next], col = i % SIZE;
            for (int step : around) {
                int j = i + step;
                if (j < 0 || j >= dots.length || Math.abs(j % SIZE - col) > 1 || !Float.isNaN(dots[j])) continue;
                dots[j] = dots[i];
                queue[end++] = j;
            }
        }
    }

    public static byte[] png(byte[] stays) {
        byte[] rows = new byte[SIZE * (SIZE * 4 + 1)];
        java.util.Arrays.fill(rows, (byte) 255);
        for (int row = 0, at = 0; row < SIZE; row++) {
            rows[at++] = 0;
            for (int col = 0; col < SIZE; col++, at += 4) rows[at + 3] = (byte) (stays[row * SIZE + col] == 0 ? 0 : 255);
        }
        Deflater deflater = new Deflater(Deflater.BEST_SPEED);
        deflater.setInput(rows);
        deflater.finish();
        ByteArrayOutputStream packed = new ByteArrayOutputStream();
        byte[] part = new byte[1 << 16];
        while (!deflater.finished()) packed.write(part, 0, deflater.deflate(part));
        deflater.end();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.writeBytes(new byte[] {(byte) 0x89, 'P', 'N', 'G', '\r', '\n', 0x1a, '\n'});
        chunk(out, "IHDR", java.nio.ByteBuffer.allocate(13).putInt(SIZE).putInt(SIZE).put(new byte[] {8, 6, 0, 0, 0}).array());
        chunk(out, "IDAT", packed.toByteArray());
        chunk(out, "IEND", new byte[0]);
        return out.toByteArray();
    }

    private static void chunk(ByteArrayOutputStream out, String type, byte[] data) {
        byte[] name = type.getBytes(java.nio.charset.StandardCharsets.US_ASCII);
        CRC32 crc = new CRC32();
        crc.update(name);
        crc.update(data);
        out.writeBytes(java.nio.ByteBuffer.allocate(4).putInt(data.length).array());
        out.writeBytes(name);
        out.writeBytes(data);
        out.writeBytes(java.nio.ByteBuffer.allocate(4).putInt((int) crc.getValue()).array());
    }
}
