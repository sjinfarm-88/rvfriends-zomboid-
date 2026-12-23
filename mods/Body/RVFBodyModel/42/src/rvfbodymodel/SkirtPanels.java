package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.zip.GZIPInputStream;

/** The two sheets between the legs that painted skirts lie on. They span the hollow between the thighs and would stand out of a coat, so what a coat covers stays empty. */
final class SkirtPanels {
    static final int SIZE = 256;
    private static final int MAGIC = 0x50465652;
    private static final float PER_UNIT = 18400;
    private static final float MM = 1f / 1840;
    private static final float BEHIND = 50 * MM;
    private static final float IN_FRONT = 150 * MM;
    private static final float CLEAR = 6 * MM;
    /** A coat covers a point only with these places beside it, as its hem swings more than its sides. A point that touches the coat or stands out of it is left out at once. */
    private static final float[][] AROUND = {{0, 0}, {8 * MM, 0}, {-8 * MM, 0}, {0, 8 * MM}, {0, -20 * MM}};
    private static final float CELL = 20 * MM;
    private static final double SKIRT = 0.05;
    private static final int WIDE = 32;
    private static final int HIGH = 64;
    private static final byte[] NOTHING = new byte[0];

    private static final Map<String, Optional<SkirtPanels>> all = new ConcurrentHashMap<>();
    private static final Map<String, byte[]> covered = new ConcurrentHashMap<>();

    private final float[] picture;
    private final float[] place;
    private final int[] triangles;

    private SkirtPanels(ByteBuffer in) throws IOException {
        if (in.getInt() != MAGIC) throw new IOException("not a file of skirt panels");
        int points = in.getInt(), count = in.getInt();
        picture = new float[points * 2];
        place = new float[points * 3];
        triangles = new int[count * 3];
        for (int k = 0; k < 2; k++) for (int i = 0; i < points; i++) picture[i * 2 + k] = (in.getShort() & 0xFFFF) / 65535f;
        for (int k = 0; k < 3; k++) for (int i = 0; i < points; i++) place[i * 3 + k] = in.getShort() / PER_UNIT;
        for (int k = 0; k < 3; k++) for (int i = 0; i < count; i++) triangles[i * 3 + k] = in.getShort() & 0xFFFF;
    }

    static SkirtPanels of(String body) {
        return all.computeIfAbsent(body, name -> {
            File file = Garments.beside(name, "panels");
            if (file == null || !file.isFile()) return Optional.empty();
            try (GZIPInputStream in = new GZIPInputStream(Files.newInputStream(file.toPath()))) {
                return Optional.of(new SkirtPanels(ByteBuffer.wrap(in.readAllBytes()).order(ByteOrder.LITTLE_ENDIAN)));
            } catch (IOException | RuntimeException e) {
                System.out.println("[RVFBodyModel] a skirt under a coat may show through on " + name + ": " + e);
                return Optional.empty();
            }
        }).orElse(null);
    }

    /** Which of these points of the body, in the bind pose, are on a sheet. */
    static boolean[] on(String body, float[] p) {
        boolean[] out = new boolean[p.length / 3];
        SkirtPanels panels = of(body);
        if (panels == null) return out;
        PointGrid sheets = new PointGrid(panels.place, 3, CELL);
        int[] idx = new int[1];
        float[] dist = new float[1];
        for (int v = 0; v < out.length; v++) out[v] = sheets.nearest(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], 1, 2 / PER_UNIT, idx, dist) > 0;
        return out;
    }

    /** Called while a garment loads. mesh: its path with our tag; p: its points on our body in the bind pose. */
    static void remember(String mesh, String body, float[] p, int[] elements) {
        SkirtPanels panels = of(body);
        if (panels == null) return;
        byte[] map = p == null ? null : panels.map(panels.under(p, elements));
        covered.put(mesh, map == null ? NOTHING : map);
    }

    /** Where a garment covers the sheets, in the skin's layout; null when it covers nothing. */
    static byte[] coveredBy(String mesh) {
        byte[] map = covered.get(mesh);
        return map == null || map.length == 0 ? null : map;
    }

    static boolean knows(String mesh) {
        return covered.containsKey(mesh);
    }

    boolean carry(StainPainter.Pixels garment) {
        int on = 0;
        for (int t = 0; t < triangles.length; t += 3) {
            float u = 0, v = 0;
            for (int k = t; k < t + 3; k++) {
                u += picture[triangles[k] * 2] / 3;
                v += picture[triangles[k] * 2 + 1] / 3;
            }
            if (garment.alpha((int) (u * garment.width()), (int) (v * garment.height())) > 127) on += 3;
        }
        return on > SKIRT * triangles.length;
    }

    boolean[] under(float[] p, int[] elements) {
        int points = place.length / 3, samples = points * AROUND.length;
        int[] next = new int[samples], first = new int[WIDE * HIGH];
        Arrays.fill(first, -1);
        for (int s = 0; s < samples; s++) {
            int cell = row(y(s)) * WIDE + column(x(s));
            next[s] = first[cell];
            first[cell] = s;
        }
        boolean[] hit = new boolean[samples], over = new boolean[samples];
        for (int t = 0; t + 2 < elements.length; t += 3) {
            int a = elements[t] * 3, b = elements[t + 1] * 3, c = elements[t + 2] * 3;
            float lowX = Math.min(p[a], Math.min(p[b], p[c])), highX = Math.max(p[a], Math.max(p[b], p[c]));
            float lowY = Math.min(p[a + 1], Math.min(p[b + 1], p[c + 1])), highY = Math.max(p[a + 1], Math.max(p[b + 1], p[c + 1]));
            double area = (p[b] - p[a]) * (double) (p[c + 1] - p[a + 1]) - (p[c] - p[a]) * (double) (p[b + 1] - p[a + 1]);
            if (Math.abs(area) < 1e-12) continue;
            for (int row = row(lowY); row <= row(highY); row++) {
                for (int column = column(lowX); column <= column(highX); column++) {
                    for (int s = first[row * WIDE + column]; s >= 0; s = next[s]) {
                        if (over[s]) continue;
                        double x = x(s), y = y(s);
                        double wb = ((x - p[a]) * (p[c + 1] - p[a + 1]) - (p[c] - p[a]) * (y - p[a + 1])) / area;
                        double wc = ((p[b] - p[a]) * (y - p[a + 1]) - (x - p[a]) * (p[b + 1] - p[a + 1])) / area;
                        if (wb < 0 || wc < 0 || wb + wc > 1) continue;
                        int point = s / AROUND.length;
                        double out = p[a + 2] + wb * (p[b + 2] - p[a + 2]) + wc * (p[c + 2] - p[a + 2]) - place[point * 3 + 2];
                        if (picture[point * 2] < 0.5f) out = -out;
                        hit[s] |= out > -BEHIND && out < IN_FRONT;
                        over[s] = out > CLEAR && out < IN_FRONT;
                    }
                }
            }
        }
        boolean[] under = new boolean[points];
        for (int i = 0; i < points; i++) {
            int at = i * AROUND.length;
            boolean touches = hit[at] && !over[at];
            under[i] = true;
            for (int k = 0; k < AROUND.length && !touches; k++) under[i] &= hit[at + k];
        }
        return under;
    }

    private float x(int sample) {
        return place[sample / AROUND.length * 3] + AROUND[sample % AROUND.length][0];
    }

    private float y(int sample) {
        return place[sample / AROUND.length * 3 + 1] + AROUND[sample % AROUND.length][1];
    }

    private static int column(float x) {
        return Math.clamp((int) Math.floor(x / CELL) + WIDE / 2, 0, WIDE - 1);
    }

    private static int row(float y) {
        return Math.clamp((int) Math.floor(y / CELL), 0, HIGH - 1);
    }

    private byte[] map(boolean[] under) {
        byte[] map = new byte[SIZE * SIZE];
        boolean any = false;
        for (int t = 0; t < triangles.length; t += 3) {
            int a = triangles[t], b = triangles[t + 1], c = triangles[t + 2];
            if (!under[a] && !under[b] && !under[c]) continue;
            any = true;
            float ax = picture[a * 2] * SIZE, ay = picture[a * 2 + 1] * SIZE, bx = picture[b * 2] * SIZE - ax, by = picture[b * 2 + 1] * SIZE - ay;
            float cx = picture[c * 2] * SIZE - ax, cy = picture[c * 2 + 1] * SIZE - ay, area = bx * cy - cx * by;
            if (Math.abs(area) < 1e-6f) continue;
            float slack = 1.5f * (Math.abs(bx) + Math.abs(by) + Math.abs(cx) + Math.abs(cy)) / Math.abs(area);
            int fromX = (int) (ax + Math.min(0, Math.min(bx, cx))) - 1, toX = (int) (ax + Math.max(0, Math.max(bx, cx))) + 1;
            int fromY = (int) (ay + Math.min(0, Math.min(by, cy))) - 1, toY = (int) (ay + Math.max(0, Math.max(by, cy))) + 1;
            for (int y = Math.max(0, fromY); y <= Math.min(SIZE - 1, toY); y++) {
                for (int x = Math.max(0, fromX); x <= Math.min(SIZE - 1, toX); x++) {
                    float px = x + 0.5f - ax, py = y + 0.5f - ay, wb = (px * cy - cx * py) / area, wc = (bx * py - px * by) / area;
                    if (Math.min(1 - wb - wc, Math.min(wb, wc)) < -slack) continue;
                    float hidden = (under[a] ? 1 - wb - wc : 0) + (under[b] ? wb : 0) + (under[c] ? wc : 0);
                    int at = y * SIZE + x;
                    map[at] = (byte) Math.max(map[at] & 0xFF, Math.clamp((int) (hidden * 255), 0, 255));
                }
            }
        }
        return any ? map : null;
    }
}
