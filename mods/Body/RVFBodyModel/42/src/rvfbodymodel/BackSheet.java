package rvfbodymodel;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.WeakHashMap;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.model.SkinningData;

/** How far something stands out behind the trunk of a body in its bind pose, cell by cell. Long hair lies on it. */
final class BackSheet {
    private static final double MM = 1 / 1840.0, CELL = 20 * MM, LOW = 880 * MM, STEEPEST = 8, ON_EDGE = -1e-6;
    private static final int WIDE = 26, HIGH = 36;
    private static final double LEFT = -WIDE / 2.0 * CELL, NOTHING = Double.NEGATIVE_INFINITY;

    /** The game keeps a mesh's first bone matrix for as long as the mesh, so it leads from the mesh to its sheet. */
    private static final Map<Matrix4f, BackSheet> byFirstBone = Collections.synchronizedMap(new WeakHashMap<>());

    private final double[] out = new double[WIDE * HIGH];

    BackSheet() {
        clear();
    }

    static BackSheet of(SkinningData mesh) {
        List<Matrix4f> bones = mesh.boneOffset;
        return bones == null || bones.isEmpty() ? null : byFirstBone.get(bones.get(0));
    }

    static void remember(Object firstBone, BackSheet sheet) {
        if (firstBone instanceof Matrix4f key) byFirstBone.put(key, sheet);
    }

    /** What a garment on our body stands out, without its sleeves, and only the part from a height on when the rest swings. */
    static BackSheet worn(Garments.Body body, float[] p, int[] elements, float[] weights, int[] bones, String[] names, double from) {
        BackSheet s = new BackSheet(), skin = skin(body);
        for (int t = 0; t + 2 < elements.length; t += 3) {
            int a = elements[t], b = elements[t + 1], c = elements[t + 2];
            if (Math.min(p[a * 3 + 1], Math.min(p[b * 3 + 1], p[c * 3 + 1])) < from) continue;
            if (onAnArm(names[strongest(weights, bones, a)]) || onAnArm(names[strongest(weights, bones, b)])) continue;
            s.triangle(p[a * 3], p[a * 3 + 1], p[a * 3 + 2], p[b * 3], p[b * 3 + 1], p[b * 3 + 2], p[c * 3], p[c * 3 + 1], p[c * 3 + 2]);
        }
        for (int i = 0; i < s.out.length; i++) if (s.out[i] < skin.out[i]) s.out[i] = NOTHING;
        s.spread();
        return s;
    }

    static BackSheet skin(Garments.Body body) {
        BackSheet s = new BackSheet();
        for (int i = 0; i < body.cloud.length / 6; i++) {
            int c = (int) Math.floor((body.cloud[i * 6] - LEFT) / CELL), r = (int) Math.floor((body.cloud[i * 6 + 1] - LOW) / CELL);
            if (c < 0 || r < 0 || c >= WIDE || r >= HIGH || onAnArm(body.bones[strongest(body.cloudWeights, body.cloudBones, i)])) continue;
            s.out[r * WIDE + c] = Math.max(s.out[r * WIDE + c], body.cloud[i * 6 + 2]);
        }
        for (boolean open = true; open;) open = s.spread();
        return s;
    }

    /** Grows by one cell all round, so that a rim does not cut into the hair; true while something is still empty. */
    private boolean spread() {
        double[] was = out.clone();
        boolean open = false, any = false;
        for (int i = 0; i < out.length; i++) {
            any |= was[i] != NOTHING;
            if (was[i] != NOTHING) continue;
            open = true;
            for (int k : new int[] {i % WIDE > 0 ? i - 1 : i, i % WIDE < WIDE - 1 ? i + 1 : i, i >= WIDE ? i - WIDE : i, i < out.length - WIDE ? i + WIDE : i}) out[i] = Math.max(out[i], was[k]);
        }
        return open && any;
    }

    private static boolean onAnArm(String bone) {
        return bone != null && (bone.contains("Arm") || bone.contains("arm") || bone.contains("Hand") || bone.contains("Finger"));
    }

    private static int strongest(float[] weights, int[] bones, int v) {
        int best = v * 4;
        for (int k = best + 1; k < v * 4 + 4; k++) if (weights[k] > weights[best]) best = k;
        return Math.max(0, bones[best]);
    }

    private static int strongest(float[] weights, byte[] bones, int v) {
        int best = v * 4;
        for (int k = best + 1; k < v * 4 + 4; k++) if (weights[k] > weights[best]) best = k;
        return bones[best] & 0xFF;
    }

    void clear() {
        Arrays.fill(out, NOTHING);
    }

    void outermost(BackSheet other) {
        for (int i = 0; i < out.length; i++) out[i] = Math.max(out[i], other.out[i]);
    }

    void triangle(double ax, double ay, double az, double bx, double by, double bz, double cx, double cy, double cz) {
        double area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
        if (Math.abs(area) < 1e-12) return;
        int fromC = firstMiddleAbove(Math.min(ax, Math.min(bx, cx)), LEFT), toC = firstMiddleAbove(Math.max(ax, Math.max(bx, cx)), LEFT) - 1;
        int fromR = firstMiddleAbove(Math.min(ay, Math.min(by, cy)), LOW), toR = firstMiddleAbove(Math.max(ay, Math.max(by, cy)), LOW) - 1;
        for (int r = Math.max(0, fromR); r <= Math.min(HIGH - 1, toR); r++) {
            for (int c = Math.max(0, fromC); c <= Math.min(WIDE - 1, toC); c++) {
                double x = LEFT + (c + 0.5) * CELL - ax, y = LOW + (r + 0.5) * CELL - ay;
                double b = (x * (cy - ay) - (cx - ax) * y) / area, d = ((bx - ax) * y - x * (by - ay)) / area;
                if (b < ON_EDGE || d < ON_EDGE || b + d > 1 - ON_EDGE) continue;
                out[r * WIDE + c] = Math.max(out[r * WIDE + c], az + b * (bz - az) + d * (cz - az));
            }
        }
    }

    private static int firstMiddleAbove(double place, double start) {
        return (int) Math.ceil(Math.max(-9, Math.min(99, (place - start) / CELL - 0.5)));
    }

    /** How far a point at x, y has to move to lie this far outside; false when it does or when nothing is there. */
    boolean lift(double x, double y, double z, double margin, double[] move) {
        double cx = (x - LEFT) / CELL - 0.5, ry = (y - LOW) / CELL - 0.5;
        int c = (int) Math.floor(cx), r = (int) Math.floor(ry);
        if (c < 0 || r < 0 || c + 1 >= WIDE || r + 1 >= HIGH) return false;
        double fc = cx - c, fr = ry - r, all = 0, there = 0;
        int i = r * WIDE + c;
        for (int k = 0; k < 4; k++) {
            double at = out[i + k % 2 + k / 2 * WIDE], w = (k % 2 == 0 ? 1 - fc : fc) * (k < 2 ? 1 - fr : fr);
            if (at == NOTHING) continue;
            there += w * at;
            all += w;
        }
        if (all < 0.5) return false;
        double in = there / all + margin - z;
        if (in <= 0) return false;
        double sx = slope(i, i + 1, i + WIDE, i + WIDE + 1), sy = slope(i, i + WIDE, i + 1, i + WIDE + 1), part = in / (1 + sx * sx + sy * sy);
        move[0] = -sx * part;
        move[1] = -sy * part;
        move[2] = part;
        return true;
    }

    private double slope(int a, int b, int c, int d) {
        double one = out[b] - out[a], two = out[d] - out[c];
        double s = Double.isFinite(one) ? Double.isFinite(two) ? (one + two) / 2 : one : Double.isFinite(two) ? two : 0;
        return Math.max(-STEEPEST, Math.min(STEEPEST, s / CELL));
    }

    double gap(double x, double y, double z) {
        int c = Math.max(0, Math.min(WIDE - 1, (int) Math.floor((x - LEFT) / CELL))), r = Math.max(0, Math.min(HIGH - 1, (int) Math.floor((y - LOW) / CELL)));
        return z - out[r * WIDE + c];
    }
}
