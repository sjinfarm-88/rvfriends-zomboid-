package rvflimbs;

import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.function.LongConsumer;

public final class LimbFit {
    private static final int FITS = 0x46465652, FEEL = 0x41465652, NAME = 16, HOLDS = 6, LIFTS = 5;
    private static final double MM = 1840, MOVE_STEP = 1e-5, SAME_POINT = 2e-5, CELL = 1e-4;
    private static final double REACH = 45, FAR = 90, BROAD = 80, STIFF = .05, HELD = 1, CLOSE = 15, ROOM = .5, TOP = 10, FACES_OUT = .2, WIDTH = 12, NEAR = 30, ALIKE = .2, RAISE = 1.6, HOLD_WIDTH = 6, SHARE = .105, SMALLEST = .01, TIP_REACH = 20, GRID = 16;
    private static final double[] ALONG_AN_EDGE = {.2, .4, .6, .8};
    private static final int ARM = 1, LEG = 2, TRUNK = 4, SKIN_IS_SEEN = 8, NONE = 255;

    private final float[] file;
    private final double[] home;
    private final byte[] along, hard;
    private final double[] place, out, run;
    private final byte[] groups;
    private final Bones bones;
    private final Map<String, double[]> atEase;
    private final LimbFit armDown;
    private final byte[] outer;
    private double[] start;
    private int[] holds;
    private double[] holdWeights;

    private record Bones(String[] names, byte[] withSkin, byte[] first, byte[] second, byte[] shareOfSecond) {
    }

    private record Tips(double[] at, double[] out, int[] group) {
    }

    private record Feelers(double[] place, double[] out, double[] run, byte[] groups) {
        static Feelers read(ByteBuffer in, int n) {
            Feelers all = new Feelers(new double[n * 3], new double[n * 3], new double[n * 3], new byte[n]);
            for (int i = 0; i < n * 3; i++) all.place[i] = in.getFloat() * MM;
            for (int i = 0; i < n * 3; i++) all.out[i] = in.getFloat();
            for (int i = 0; i < n * 3; i++) all.run[i] = in.getFloat();
            in.get(all.groups);
            return all;
        }
    }

    private record Placed(double[] corners, double[] bones) {
    }

    public record Fitted(float[] points, float[] weights, int[] bones) {
    }

    private static final class Felt {
        final double[] far;
        final int[] triangle;

        Felt(int n) {
            far = new double[n];
            triangle = new int[n];
            Arrays.fill(far, Double.NaN);
        }
    }

    private static double[] partsOfCorners(double[] skin, int a, int b, int c, double x, double y, double z) {
        double uu = 0, uv = 0, vv = 0, pu = 0, pv = 0;
        double[] at = {x, y, z};
        for (int r = 0; r < 3; r++) {
            double u = skin[b + r] - skin[a + r], v = skin[c + r] - skin[a + r], p = at[r] - skin[a + r];
            uu += u * u;
            uv += u * v;
            vv += v * v;
            pu += p * u;
            pv += p * v;
        }
        double det = uu * vv - uv * uv, second = Math.clamp((vv * pu - uv * pv) / det, 0, 1), third = Math.clamp((uu * pv - uv * pu) / det, 0, 1);
        return new double[] {Math.clamp(1 - second - third, 0, 1), second, third};
    }

    private LimbFit(float[] file, double[] home, byte[] along, byte[] hard, Feelers feelers, Bones bones, Map<String, double[]> atEase, LimbFit armDown, byte[] outer) {
        this.file = file;
        this.home = home;
        this.along = along;
        this.hard = hard;
        this.place = feelers.place;
        this.out = feelers.out;
        this.run = feelers.run;
        this.groups = feelers.groups;
        this.bones = bones;
        this.atEase = atEase;
        this.armDown = armDown;
        this.outer = outer;
    }

    public static LimbFit read(byte[] fits, byte[] feel) throws IOException {
        ByteBuffer a = ByteBuffer.wrap(feel).order(ByteOrder.LITTLE_ENDIAN), b = ByteBuffer.wrap(fits).order(ByteOrder.LITTLE_ENDIAN);
        if (a.getInt() != FEEL || a.getInt() != 3 || b.getInt() != FITS || b.getInt() != 1) throw new IOException("not a fits table of version 1 and a feel table of version 3");
        int n = a.getInt(), m = a.getInt();
        String body = name(a);
        if (b.getInt() != n) throw new IOException("the two tables belong to different meshes");
        int bodies = b.getInt();
        float[] file = new float[n * 3];
        for (int i = 0; i < file.length; i++) file[i] = b.getFloat();
        double[] home = null;
        for (int k = 0; k < bodies && home == null; k++) {
            boolean ours = name(b).equals(body);
            if (ours) home = new double[n * 3];
            for (int i = 0; i < n * 3; i++) {
                short move = b.getShort();
                if (ours) home[i] = (file[i] + move * MOVE_STEP) * MM;
            }
        }
        if (home == null) throw new IOException("no moves for " + body);
        byte[] along = new byte[n], hard = new byte[n];
        a.get(along).get(hard);
        Feelers feelers = Feelers.read(a, m);
        String[] names = new String[a.get()];
        for (int i = 0; i < names.length; i++) names[i] = name(a);
        Bones bones = new Bones(names, new byte[n], new byte[n], new byte[n], new byte[n]);
        a.get(bones.withSkin).get(bones.first).get(bones.second).get(bones.shareOfSecond);
        int more = a.getInt();
        if (more == 0) return new LimbFit(file, home, along, hard, feelers, bones, Map.of(), null, null);
        Feelers armDown = Feelers.read(a, more);
        byte[] outer = new byte[n];
        a.get(outer);
        Map<String, double[]> atEase = new HashMap<>();
        for (int i = a.get(); i > 0; i--) {
            String bone = name(a);
            double[] way = new double[12];
            for (int k = 0; k < way.length; k++) way[k] = a.getFloat();
            atEase.put(bone, way);
        }
        return new LimbFit(file, home, along, hard, feelers, bones, Map.of(), new LimbFit(file, home, along, hard, armDown, bones, atEase, null, null), outer);
    }

    private static String name(ByteBuffer in) {
        byte[] letters = new byte[NAME];
        in.get(letters);
        return new String(letters, StandardCharsets.US_ASCII).trim();
    }

    public Fitted on(SkinnedShape limb, SkinnedShape body, char side) {
        int[] point = new int[limb.points.length / 3];
        int turn = match(limb.points, point);
        double[] skin = turn == 0 ? null : body.restingLike(limb);
        if (skin == null || Arrays.stream(skin).allMatch(Double::isNaN)) return null;
        for (int i = 0; i < skin.length; i++) skin[i] *= i % 3 == 2 ? MM * turn : MM;
        Placed placed = once(limb, body, side, skin, point);
        double[] bones = placed.bones;
        if (armDown != null) {
            Placed down = armDown.once(limb, body, side, skin, point);
            int count = limb.names.length;
            for (int i = 0; i < placed.corners.length; i++) placed.corners[i] = mixed(placed.corners[i], down.corners[i], point[i / 3]);
            for (int i = 0; i < bones.length; i++) bones[i] = mixed(bones[i], down.bones[i], i / count);
        }
        float[] points = new float[limb.points.length], weights = new float[point.length * 4];
        int[] of = new int[point.length * 4];
        for (int i = 0; i < points.length; i++) points[i] = (float) (placed.corners[i] / MM * (i % 3 == 2 ? turn : 1));
        for (int v = 0; v < point.length; v++) largest(bones, point[v] * limb.names.length, limb.names.length, weights, of, v * 4);
        return new Fitted(points, weights, of);
    }

    private double mixed(double armOut, double down, int point) {
        double share = (outer[point] & 255) / 255.;
        return armOut * (1 - share) + down * share;
    }

    private Placed once(SkinnedShape limb, SkinnedShape body, char side, double[] resting, int[] point) {
        double[] skin = body.moved(resting, atEase);
        start = homeAtEase(limb, point);
        hold();
        double[] way = shift(feel(skin, body, side, place, out, groups, FAR).far), there = new double[way.length];
        for (int i = 0; i < way.length; i++) there[i] = place[i] + way[i];
        Felt near = feel(skin, body, side, there, out, groups, REACH);
        double[] rest = calm(near.far);
        for (int i = 0; i < way.length; i++) way[i] += rest[i / 3] * out[i];
        Tips tips = tips(skin, body, side);
        int[] faces = faces(limb.triangles, point);
        for (int k = 0; k < LIFTS; k++) lift(way, skin, body, side, tips, faces);
        double[] bones = borrow(near, skin, there, limb, body);
        return new Placed(cornersAtRest(moves(way), bones, limb, point), bones);
    }

    private double[] homeAtEase(SkinnedShape limb, int[] point) {
        double[] corners = new double[limb.points.length], points = home.clone();
        for (int i = 0; i < corners.length; i++) corners[i] = home[point[i / 3] * 3 + i % 3];
        corners = limb.moved(corners, atEase);
        for (int i = 0; i < corners.length; i++) points[point[i / 3] * 3 + i % 3] = corners[i];
        return points;
    }

    private double[] cornersAtRest(double[] moves, double[] borrowed, SkinnedShape limb, int[] point) {
        double[][] ways = limb.ways(atEase);
        double[] corners = new double[limb.points.length];
        float[] weights = new float[4];
        int[] of = new int[4];
        for (int v = 0; v < point.length; v++) {
            Arrays.fill(weights, 0);
            largest(borrowed, point[v] * limb.names.length, limb.names.length, weights, of, 0);
            boolean taken = weights[0] > 0;
            double[] back = SkinnedShape.inverse(SkinnedShape.mixed(taken ? weights : limb.weights, taken ? of : limb.bones, taken ? 0 : v * 4, ways));
            double x = start[point[v] * 3] + moves[point[v] * 3], y = start[point[v] * 3 + 1] + moves[point[v] * 3 + 1], z = start[point[v] * 3 + 2] + moves[point[v] * 3 + 2];
            for (int r = 0; r < 3; r++) corners[v * 3 + r] = back[r * 4] * x + back[r * 4 + 1] * y + back[r * 4 + 2] * z + back[r * 4 + 3];
        }
        return corners;
    }

    private int[] faces(int[] triangles, int[] point) {
        int[] faces = new int[triangles.length];
        int n = 0;
        for (int t = 0; t < triangles.length; t += 3) {
            boolean goes = true;
            for (int k = 0; k < 3; k++) goes &= (along[point[triangles[t + k]]] & 255) / 255. > .5;
            for (int k = 0; goes && k < 3; k++) faces[n++] = point[triangles[t + k]];
        }
        return Arrays.copyOf(faces, n);
    }

    private double[] borrow(Felt felt, double[] skin, double[] there, SkinnedShape limb, SkinnedShape body) {
        int n = along.length, m = groups.length, count = limb.names.length;
        double[] ofSkin = new double[m * count], all = new double[n * count];
        int[] same = new int[body.names.length], own = new int[bones.names.length];
        for (int i = 0; i < same.length; i++) same[i] = limb.boneCalled(body.names[i]);
        for (int i = 0; i < own.length; i++) own[i] = limb.boneCalled(bones.names[i]);
        for (int i = 0; i < m; i++) {
            int from = known(felt.far, i);
            if (from < 0) return all;
            int f = felt.triangle[from] * 3;
            double[] parts = partsOfCorners(skin, body.triangles[f] * 3, body.triangles[f + 1] * 3, body.triangles[f + 2] * 3, there[from * 3] + felt.far[from] * out[from * 3], there[from * 3 + 1] + felt.far[from] * out[from * 3 + 1], there[from * 3 + 2] + felt.far[from] * out[from * 3 + 2]);
            for (int c = 0; c < 3; c++) {
                int corner = body.triangles[f + c] * 4;
                double whole = 0;
                for (int k = 0; k < 4; k++) whole += Math.max(body.weights[corner + k], 0);
                for (int k = 0; k < 4 && whole > 0; k++) {
                    double w = body.weights[corner + k];
                    if (w > 0 && same[body.bones[corner + k]] >= 0) ofSkin[i * count + same[body.bones[corner + k]]] += parts[c] * w / whole;
                }
            }
        }
        for (int p = 0; p < n; p++) {
            double share = (bones.withSkin[p] & 255) / 255., second = (bones.shareOfSecond[p] & 255) / 255.;
            if (share == 0 || along[p] == 0) continue;
            for (int k = p * HOLDS; k < (p + 1) * HOLDS; k++) {
                for (int b = 0; b < count; b++) all[p * count + b] += share * holdWeights[k] * ofSkin[holds[k] * count + b];
            }
            if (own[bones.first[p]] >= 0) all[p * count + own[bones.first[p]]] += (1 - share) * (1 - second);
            if (own[bones.second[p]] >= 0) all[p * count + own[bones.second[p]]] += (1 - share) * second;
        }
        return all;
    }

    private int known(double[] far, int i) {
        if (!Double.isNaN(far[i])) return i;
        double nearest = Double.MAX_VALUE;
        int found = -1;
        for (int j = 0; j < far.length; j++) {
            if (Double.isNaN(far[j])) continue;
            double dx = place[i * 3] - place[j * 3], dy = place[i * 3 + 1] - place[j * 3 + 1], dz = place[i * 3 + 2] - place[j * 3 + 2], d = dx * dx + dy * dy + dz * dz;
            if (d < nearest) {
                nearest = d;
                found = j;
            }
        }
        return found;
    }

    private static void largest(double[] shares, int from, int count, float[] weights, int[] of, int at) {
        double sum = 0;
        for (int k = 0; k < 4; k++) {
            int best = -1;
            for (int b = 0; b < count; b++) {
                boolean taken = false;
                for (int j = 0; j < k; j++) taken |= of[at + j] == b && weights[at + j] > 0;
                if (!taken && shares[from + b] >= SMALLEST && (best < 0 || shares[from + b] > shares[from + best])) best = b;
            }
            if (best < 0) break;
            of[at + k] = best;
            weights[at + k] = (float) shares[from + best];
            sum += shares[from + best];
        }
        for (int k = 0; k < 4 && sum > 0; k++) weights[at + k] /= (float) sum;
    }

    private int match(float[] raw, int[] point) {
        Map<Long, int[]> cells = new HashMap<>();
        for (int i = 0; i < file.length / 3; i++) {
            long key = cell(file[i * 3], file[i * 3 + 1], file[i * 3 + 2], 0, 0, 0);
            int[] old = cells.get(key), more = old == null ? new int[1] : Arrays.copyOf(old, old.length + 1);
            more[more.length - 1] = i;
            cells.put(key, more);
        }
        return matches(cells, raw, 1, point) ? 1 : matches(cells, raw, -1, point) ? -1 : 0;
    }

    private boolean matches(Map<Long, int[]> cells, float[] raw, int turn, int[] point) {
        for (int v = 0; v < point.length; v++) {
            double x = raw[v * 3], y = raw[v * 3 + 1], z = raw[v * 3 + 2] * turn, best = SAME_POINT * SAME_POINT;
            int found = -1;
            for (int c = 0; c < 27; c++) {
                int[] here = cells.get(cell(x, y, z, c % 3 - 1, c / 3 % 3 - 1, c / 9 - 1));
                if (here == null) continue;
                for (int i : here) {
                    double dx = file[i * 3] - x, dy = file[i * 3 + 1] - y, dz = file[i * 3 + 2] - z, d = dx * dx + dy * dy + dz * dz;
                    if (d <= best) {
                        best = d;
                        found = i;
                    }
                }
            }
            if (found < 0) return false;
            point[v] = found;
        }
        return true;
    }

    private static long cell(double x, double y, double z, int dx, int dy, int dz) {
        long a = (long) Math.floor(x / CELL) + dx, b = (long) Math.floor(y / CELL) + dy, c = (long) Math.floor(z / CELL) + dz;
        return (a & 0x1fffff) << 42 | (b & 0x1fffff) << 21 | c & 0x1fffff;
    }

    private double[] shift(double[] far) {
        double[] way = new double[place.length];
        for (int i = 0; i < far.length; i++) {
            double xx = 0, xy = 0, xz = 0, yy = 0, yz = 0, zz = 0, x = 0, y = 0, z = 0, all = 0;
            for (int j = 0; j < far.length; j++) {
                if (Double.isNaN(far[j])) continue;
                double dx = place[i * 3] - place[j * 3], dy = place[i * 3 + 1] - place[j * 3 + 1], dz = place[i * 3 + 2] - place[j * 3 + 2];
                double w = Math.exp(-(dx * dx + dy * dy + dz * dz) / (2 * BROAD * BROAD)), nx = out[j * 3], ny = out[j * 3 + 1], nz = out[j * 3 + 2], ux = run[j * 3], uy = run[j * 3 + 1], uz = run[j * 3 + 2], held = w * HELD;
                all += w;
                xx += w * nx * nx + held * ux * ux;
                xy += w * nx * ny + held * ux * uy;
                xz += w * nx * nz + held * ux * uz;
                yy += w * ny * ny + held * uy * uy;
                yz += w * ny * nz + held * uy * uz;
                zz += w * nz * nz + held * uz * uz;
                x += w * nx * far[j];
                y += w * ny * far[j];
                z += w * nz * far[j];
            }
            if (all <= 0) continue;
            xx += STIFF * all;
            yy += STIFF * all;
            zz += STIFF * all;
            double a = yy * zz - yz * yz, b = xz * yz - xy * zz, c = xy * yz - xz * yy, det = xx * a + xy * b + xz * c;
            way[i * 3] = (a * x + b * y + c * z) / det;
            way[i * 3 + 1] = (b * x + (xx * zz - xz * xz) * y + (xy * xz - xx * yz) * z) / det;
            way[i * 3 + 2] = (c * x + (xy * xz - xx * yz) * y + (xx * yy - xy * xy) * z) / det;
        }
        return way;
    }

    private Felt feel(double[] skin, SkinnedShape body, char side, double[] place, double[] out, byte[] groups, double reach) {
        int[] f = body.triangles;
        int n = f.length / 3;
        int[] of = groupsOf(body, side);
        double volume = 0;
        double[] normal = new double[n * 3];
        for (int t = 0; t < n; t++) {
            int a = f[t * 3] * 3, b = f[t * 3 + 1] * 3, c = f[t * 3 + 2] * 3;
            double ux = skin[b] - skin[a], uy = skin[b + 1] - skin[a + 1], uz = skin[b + 2] - skin[a + 2], vx = skin[c] - skin[a], vy = skin[c + 1] - skin[a + 1], vz = skin[c + 2] - skin[a + 2];
            double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, length = Math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-12;
            double part = skin[a] * nx + skin[a + 1] * ny + skin[a + 2] * nz;
            if (!Double.isNaN(part)) volume += part;
            normal[t * 3] = nx / length;
            normal[t * 3 + 1] = ny / length;
            normal[t * 3 + 2] = nz / length;
        }
        double outward = Math.signum(volume);
        Felt felt = new Felt(groups.length);
        double[] far = felt.far, low = {1e9, 1e9, 1e9}, high = {-1e9, -1e9, -1e9};
        for (int i = 0; i < place.length; i++) {
            low[i % 3] = Math.min(low[i % 3], place[i]);
            high[i % 3] = Math.max(high[i % 3], place[i]);
        }
        for (int t = 0; t < n; t++) {
            int a = f[t * 3] * 3, b = f[t * 3 + 1] * 3, c = f[t * 3 + 2] * 3, group = of[a / 3] | of[b / 3] | of[c / 3];
            double nx = normal[t * 3] * outward, ny = normal[t * 3 + 1] * outward, nz = normal[t * 3 + 2] * outward;
            double x0 = Math.min(skin[a], Math.min(skin[b], skin[c])) - reach, x1 = Math.max(skin[a], Math.max(skin[b], skin[c])) + reach;
            double y0 = Math.min(skin[a + 1], Math.min(skin[b + 1], skin[c + 1])) - reach, y1 = Math.max(skin[a + 1], Math.max(skin[b + 1], skin[c + 1])) + reach;
            double z0 = Math.min(skin[a + 2], Math.min(skin[b + 2], skin[c + 2])) - reach, z1 = Math.max(skin[a + 2], Math.max(skin[b + 2], skin[c + 2])) + reach;
            if (group == 0 || x1 < low[0] || x0 > high[0] || y1 < low[1] || y0 > high[1] || z1 < low[2] || z0 > high[2]) continue;
            for (int i = 0; i < far.length; i++) {
                int p = i * 3;
                if ((groups[i] & group) == 0 || place[p] < x0 || place[p] > x1 || place[p + 1] < y0 || place[p + 1] > y1 || place[p + 2] < z0 || place[p + 2] > z1) continue;
                double facing = nx * out[p] + ny * out[p + 1] + nz * out[p + 2];
                if (!(facing > FACES_OUT)) continue;
                double s = ((skin[a] - place[p]) * nx + (skin[a + 1] - place[p + 1]) * ny + (skin[a + 2] - place[p + 2]) * nz) / facing;
                if (Math.abs(s) >= reach || Math.abs(s) >= Math.abs(far[i])) continue;
                double hx = place[p] + s * out[p], hy = place[p + 1] + s * out[p + 1], hz = place[p + 2] + s * out[p + 2];
                if (!inside(skin, a, b, c, hx, hy, hz, nx, ny, nz) || !inside(skin, b, c, a, hx, hy, hz, nx, ny, nz) || !inside(skin, c, a, b, hx, hy, hz, nx, ny, nz)) continue;
                far[i] = s;
                felt.triangle[i] = t;
            }
        }
        return felt;
    }

    private static boolean inside(double[] p, int a, int b, int c, double x, double y, double z, double nx, double ny, double nz) {
        double ex = p[b] - p[a], ey = p[b + 1] - p[a + 1], ez = p[b + 2] - p[a + 2];
        double here = side(ex, ey, ez, x - p[a], y - p[a + 1], z - p[a + 2], nx, ny, nz), third = side(ex, ey, ez, p[c] - p[a], p[c + 1] - p[a + 1], p[c + 2] - p[a + 2], nx, ny, nz);
        return here * Math.signum(third) >= -1e-7 * Math.abs(third);
    }

    private static double side(double ex, double ey, double ez, double x, double y, double z, double nx, double ny, double nz) {
        return (ey * z - ez * y) * nx + (ez * x - ex * z) * ny + (ex * y - ey * x) * nz;
    }

    private static int[] groupsOf(SkinnedShape body, char side) {
        int[] ofBone = new int[body.names.length];
        String here = "_" + side + "_";
        for (int i = 0; i < ofBone.length; i++) {
            String bone = body.names[i];
            if (bone == null) continue;
            if (bone.contains(here + "Clavicle") || bone.contains(here + "UpperArm") || bone.contains(here + "Forearm") || bone.contains(here + "Hand") || bone.contains(here + "Finger")) ofBone[i] |= ARM;
            if (bone.contains(here + "Thigh") || bone.contains(here + "Calf") || bone.contains(here + "Foot") || bone.contains(here + "Toe")) ofBone[i] |= LEG;
            if (bone.contains("Spine") || bone.contains("Pelvis") || bone.contains("Neck") || bone.contains("Clavicle")) ofBone[i] |= TRUNK;
        }
        int[] of = new int[body.points.length / 3];
        for (int v = 0; v < of.length; v++) {
            double all = 0, arm = 0, leg = 0, trunk = 0;
            for (int k = v * 4; k < v * 4 + 4; k++) {
                double w = body.weights[k];
                if (w <= 0) continue;
                int bits = ofBone[body.bones[k]];
                all += w;
                if ((bits & ARM) != 0) arm += w;
                if ((bits & LEG) != 0) leg += w;
                if ((bits & TRUNK) != 0) trunk += w;
            }
            of[v] = (arm > SHARE * all ? ARM : 0) | (leg > SHARE * all ? LEG : 0) | (trunk > SHARE * all ? TRUNK : 0);
        }
        return of;
    }

    private double[] calm(double[] far) {
        int n = far.length;
        double[] way = new double[n];
        double[][] weight = new double[n][];
        double[] sum = new double[n];
        for (int i = 0; i < n; i++) {
            weight[i] = new double[n];
            double total = 0;
            for (int j = 0; j < n; j++) {
                if (Double.isNaN(far[j])) continue;
                double dx = place[i * 3] - place[j * 3], dy = place[i * 3 + 1] - place[j * 3 + 1], dz = place[i * 3 + 2] - place[j * 3 + 2], d = dx * dx + dy * dy + dz * dz;
                if (d >= NEAR * NEAR || out[i * 3] * out[j * 3] + out[i * 3 + 1] * out[j * 3 + 1] + out[i * 3 + 2] * out[j * 3 + 2] <= ALIKE) continue;
                double w = Math.exp(-d / (2 * WIDTH * WIDTH));
                weight[i][j] = w;
                sum[i] += w;
                total += w * far[j];
            }
            way[i] = sum[i] > .05 ? total / sum[i] : Double.NaN;
        }
        double[] known = way.clone();
        for (int i = 0; i < n; i++) {
            if (!Double.isNaN(known[i])) continue;
            double nearest = Double.MAX_VALUE;
            way[i] = 0;
            for (int j = 0; j < n; j++) {
                if (Double.isNaN(known[j])) continue;
                double dx = place[i * 3] - place[j * 3], dy = place[i * 3 + 1] - place[j * 3 + 1], dz = place[i * 3 + 2] - place[j * 3 + 2], d = dx * dx + dy * dy + dz * dz;
                if (d < nearest) {
                    nearest = d;
                    way[i] = known[j];
                }
            }
        }
        double[] raised = way.clone();
        for (int i = 0; i < n; i++) {
            double left = 0;
            for (int j = 0; j < n; j++) if (weight[i][j] > 0) left += weight[i][j] * Math.max(far[j] - way[j], 0);
            raised[i] += RAISE * left / Math.max(sum[i], 1e-9);
        }
        return raised;
    }

    private void hold() {
        int n = along.length, m = groups.length;
        holds = new int[n * HOLDS];
        holdWeights = new double[n * HOLDS];
        double[] dist = new double[HOLDS];
        for (int p = 0; p < n; p++) {
            if (along[p] == 0) continue;
            int at = p * HOLDS;
            Arrays.fill(dist, Double.MAX_VALUE);
            for (int i = 0; i < m; i++) {
                double dx = start[p * 3] - place[i * 3], dy = start[p * 3 + 1] - place[i * 3 + 1], dz = start[p * 3 + 2] - place[i * 3 + 2], d = dx * dx + dy * dy + dz * dz;
                if (d >= dist[HOLDS - 1]) continue;
                int k = HOLDS - 1;
                for (; k > 0 && dist[k - 1] > d; k--) {
                    dist[k] = dist[k - 1];
                    holds[at + k] = holds[at + k - 1];
                }
                dist[k] = d;
                holds[at + k] = i;
            }
            double all = 0;
            for (int k = 0; k < HOLDS && dist[k] < Double.MAX_VALUE; k++) {
                double e = (Math.sqrt(dist[k]) - Math.sqrt(dist[0])) / HOLD_WIDTH;
                holdWeights[at + k] = Math.exp(-e * e / 2);
                all += holdWeights[at + k];
            }
            for (int k = 0; k < HOLDS; k++) holdWeights[at + k] /= all;
        }
    }

    private void lift(double[] way, double[] skin, SkinnedShape body, char side, Tips tips, int[] faces) {
        double[] moves = moves(way);
        int n = 0;
        int[] point = new int[along.length];
        double[] at = new double[start.length], facing = new double[start.length];
        byte[] group = new byte[along.length];
        for (int p = 0; p < along.length; p++) {
            if ((along[p] & 255) / 255. <= .5 || (hard[p] & 255) != NONE) continue;
            double x = 0, y = 0, z = 0, above = 0;
            for (int k = p * HOLDS; k < (p + 1) * HOLDS; k++) {
                int i = holds[k] * 3;
                double w = holdWeights[k];
                x += w * out[i];
                y += w * out[i + 1];
                z += w * out[i + 2];
                above += w * ((start[p * 3] - place[i]) * out[i] + (start[p * 3 + 1] - place[i + 1]) * out[i + 1] + (start[p * 3 + 2] - place[i + 2]) * out[i + 2]);
            }
            if (above <= 1) continue;
            double length = Math.sqrt(x * x + y * y + z * z);
            for (int r = 0; r < 3; r++) at[n * 3 + r] = start[p * 3 + r] + moves[p * 3 + r];
            facing[n * 3] = x / length;
            facing[n * 3 + 1] = y / length;
            facing[n * 3 + 2] = z / length;
            group[n] = groups[holds[p * HOLDS]];
            point[n++] = p;
        }
        double[] over = feel(skin, body, side, Arrays.copyOf(at, n * 3), Arrays.copyOf(facing, n * 3), Arrays.copyOf(group, n), CLOSE).far, need = new double[groups.length], top = new double[need.length];
        for (int i = 0; i < n; i++) {
            if (Double.isNaN(over[i])) continue;
            for (int k = 0; k < 2; k++) need[holds[point[i] * HOLDS + k]] = Math.max(need[holds[point[i] * HOLDS + k]], over[i] + ROOM);
        }
        stick(need, way, moves, tips, faces);
        for (int pass = 0; pass < 2; pass++) {
            for (int i = 0; i < need.length; i++) {
                double most = 0, sum = 0, all = 0;
                for (int j = 0; j < need.length; j++) {
                    double dx = place[i * 3] - place[j * 3], dy = place[i * 3 + 1] - place[j * 3 + 1], dz = place[i * 3 + 2] - place[j * 3 + 2], d = Math.sqrt(dx * dx + dy * dy + dz * dz);
                    if (d >= 2 * TOP || out[i * 3] * out[j * 3] + out[i * 3 + 1] * out[j * 3 + 1] + out[i * 3 + 2] * out[j * 3 + 2] <= ALIKE) continue;
                    double w = Math.exp(-d * d / (TOP * TOP / 2));
                    if (d < TOP) most = Math.max(most, need[j]);
                    sum += w * top[j];
                    all += w;
                }
                if (pass == 0) top[i] = most;
                else for (int r = 0; r < 3; r++) way[i * 3 + r] += sum / all * out[i * 3 + r];
            }
        }
    }

    private static Tips tips(double[] skin, SkinnedShape body, char side) {
        int[] f = body.triangles, of = groupsOf(body, side), corner = new int[skin.length / 3];
        Map<String, Integer> places = new HashMap<>();
        for (int v = 0; v < corner.length; v++) corner[v] = places.computeIfAbsent(Math.round(skin[v * 3] * 50) + " " + Math.round(skin[v * 3 + 1] * 50) + " " + Math.round(skin[v * 3 + 2] * 50), key -> places.size());
        double[] normal = new double[places.size() * 3];
        boolean[] used = new boolean[corner.length];
        double volume = 0;
        int sound = 0;
        for (int t = 0; t < f.length; t += 3) {
            int a = f[t] * 3, b = f[t + 1] * 3, c = f[t + 2] * 3;
            double ux = skin[b] - skin[a], uy = skin[b + 1] - skin[a + 1], uz = skin[b + 2] - skin[a + 2], vx = skin[c] - skin[a], vy = skin[c + 1] - skin[a + 1], vz = skin[c + 2] - skin[a + 2];
            double[] n = {uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx};
            if (Double.isNaN(n[0] + n[1] + n[2])) continue;
            volume += skin[a] * n[0] + skin[a + 1] * n[1] + skin[a + 2] * n[2];
            sound++;
            for (int k = 0; k < 3; k++) {
                used[f[t + k]] = true;
                for (int r = 0; r < 3; r++) normal[corner[f[t + k]] * 3 + r] += n[r];
            }
        }
        for (int i = 0; i < normal.length; i += 3) {
            double length = Math.sqrt(normal[i] * normal[i] + normal[i + 1] * normal[i + 1] + normal[i + 2] * normal[i + 2]) * Math.signum(volume);
            for (int r = 0; length != 0 && r < 3; r++) normal[i + r] /= length;
        }
        int most = corner.length + sound * 3 * ALONG_AN_EDGE.length, n = 0;
        Tips tips = new Tips(new double[most * 3], new double[most * 3], new int[most]);
        for (int v = 0; v < corner.length; v++) if (used[v]) tip(tips, n++, skin, normal, corner, of, v, v, 0);
        for (int t = 0; t < f.length; t++) {
            int a = f[t], b = f[t % 3 == 2 ? t - 2 : t + 1];
            if (used[a] && used[b]) for (double z : ALONG_AN_EDGE) if (n < most) tip(tips, n++, skin, normal, corner, of, a, b, z);
        }
        return tips;
    }

    private static void tip(Tips tips, int n, double[] skin, double[] normal, int[] corner, int[] group, int a, int b, double share) {
        double length = 0;
        for (int r = 0; r < 3; r++) {
            tips.at[n * 3 + r] = skin[a * 3 + r] * (1 - share) + skin[b * 3 + r] * share;
            tips.out[n * 3 + r] = normal[corner[a] * 3 + r] * (1 - share) + normal[corner[b] * 3 + r] * share;
            length += tips.out[n * 3 + r] * tips.out[n * 3 + r];
        }
        for (int r = 0; length > 0 && r < 3; r++) tips.out[n * 3 + r] /= Math.sqrt(length);
        tips.group[n] = group[a] | group[b];
    }

    private void stick(double[] need, double[] way, double[] moves, Tips tips, int[] faces) {
        double[] limb = new double[start.length];
        for (int i = 0; i < limb.length; i++) limb[i] = start[i] + moves[i];
        Map<Long, List<Integer>> reached = new HashMap<>(), cells = new HashMap<>();
        for (int i = 0; i < need.length; i++) {
            int feeler = i;
            double[] from = new double[3], to = new double[3];
            for (int r = 0; r < 3; r++) {
                from[r] = place[i * 3 + r] + way[i * 3 + r] - TIP_REACH;
                to[r] = from[r] + 2 * TIP_REACH;
            }
            within(from, to, key -> reached.computeIfAbsent(key, none -> new ArrayList<>()).add(feeler));
        }
        for (int t = 0; t < faces.length; t += 3) {
            double[] from = new double[3], to = new double[3];
            for (int r = 0; r < 3; r++) {
                double a = limb[faces[t] * 3 + r], b = limb[faces[t + 1] * 3 + r], c = limb[faces[t + 2] * 3 + r];
                from[r] = Math.min(a, Math.min(b, c));
                to[r] = Math.max(a, Math.max(b, c));
            }
            int face = t;
            within(from, to, key -> cells.computeIfAbsent(key, none -> new ArrayList<>()).add(face));
        }
        for (int i = 0; i < tips.group.length; i++) {
            double x = tips.at[i * 3], y = tips.at[i * 3 + 1], z = tips.at[i * 3 + 2], nx = tips.out[i * 3], ny = tips.out[i * 3 + 1], nz = tips.out[i * 3 + 2];
            List<Integer> near = tips.group[i] == 0 ? null : reached.get(gridCell(Math.floor(x / GRID), Math.floor(y / GRID), Math.floor(z / GRID)));
            if (near == null) continue;
            int nearest = -1;
            double least = TIP_REACH * TIP_REACH;
            for (int j : near) {
                double dx = place[j * 3] + way[j * 3] - x, dy = place[j * 3 + 1] + way[j * 3 + 1] - y, dz = place[j * 3 + 2] + way[j * 3 + 2] - z, d = dx * dx + dy * dy + dz * dz;
                if (d >= least) continue;
                least = d;
                nearest = j;
            }
            if (nearest < 0 || (groups[nearest] & SKIN_IS_SEEN) == 0 || (groups[nearest] & tips.group[i]) == 0 || nx * out[nearest * 3] + ny * out[nearest * 3 + 1] + nz * out[nearest * 3 + 2] <= FACES_OUT) continue;
            double[] eye = {x + nx * CLOSE, y + ny * CLOSE, z + nz * CLOSE}, end = {x - nx * CLOSE, y - ny * CLOSE, z - nz * CLOSE}, from = new double[3], to = new double[3], first = {2 * CLOSE, 0};
            for (int r = 0; r < 3; r++) {
                from[r] = Math.min(eye[r], end[r]);
                to[r] = Math.max(eye[r], end[r]);
            }
            within(from, to, key -> {
                for (int t : cells.getOrDefault(key, List.of())) meet(limb, faces, t, eye, nx, ny, nz, first);
            });
            if (first[1] > FACES_OUT) need[nearest] = Math.max(need[nearest], first[0] - CLOSE + ROOM);
        }
    }

    private static void within(double[] from, double[] to, LongConsumer cell) {
        for (double a = Math.floor(from[0] / GRID); a <= Math.floor(to[0] / GRID); a++) {
            for (double b = Math.floor(from[1] / GRID); b <= Math.floor(to[1] / GRID); b++) {
                for (double c = Math.floor(from[2] / GRID); c <= Math.floor(to[2] / GRID); c++) cell.accept(gridCell(a, b, c));
            }
        }
    }

    private static long gridCell(double a, double b, double c) {
        return ((long) a & 0x1fffff) << 42 | ((long) b & 0x1fffff) << 21 | (long) c & 0x1fffff;
    }

    private static void meet(double[] p, int[] faces, int t, double[] eye, double nx, double ny, double nz, double[] first) {
        int a = faces[t] * 3, b = faces[t + 1] * 3, c = faces[t + 2] * 3;
        double ux = p[b] - p[a], uy = p[b + 1] - p[a + 1], uz = p[b + 2] - p[a + 2], vx = p[c] - p[a], vy = p[c + 1] - p[a + 1], vz = p[c + 2] - p[a + 2];
        double fx = uy * vz - uz * vy, fy = uz * vx - ux * vz, fz = ux * vy - uy * vx, facing = fx * nx + fy * ny + fz * nz, wx = eye[0] - p[a], wy = eye[1] - p[a + 1], wz = eye[2] - p[a + 2];
        if (facing == 0) return;
        double far = (wx * fx + wy * fy + wz * fz) / facing;
        if (far < 0 || far >= first[0]) return;
        double qx = wy * nz - wz * ny, qy = wz * nx - wx * nz, qz = wx * ny - wy * nx, second = -(vx * qx + vy * qy + vz * qz) / facing, third = (ux * qx + uy * qy + uz * qz) / facing;
        if (second < -1e-9 || third < -1e-9 || second + third > 1 + 1e-9) return;
        first[0] = far;
        first[1] = Math.abs(facing) / Math.sqrt(fx * fx + fy * fy + fz * fz);
    }

    private double[] moves(double[] way) {
        int n = along.length;
        double[] move = new double[n * 3], middle = new double[NONE * 3];
        int[] members = new int[NONE];
        for (int p = 0; p < n; p++) {
            double share = (along[p] & 255) / 255.;
            for (int k = p * HOLDS; share > 0 && k < (p + 1) * HOLDS; k++) {
                for (int r = 0; r < 3; r++) move[p * 3 + r] += holdWeights[k] * way[holds[k] * 3 + r] * share;
            }
            int piece = hard[p] & 255;
            if (piece == NONE) continue;
            members[piece]++;
            for (int r = 0; r < 3; r++) middle[piece * 3 + r] += move[p * 3 + r];
        }
        for (int p = 0; p < n; p++) {
            int piece = hard[p] & 255;
            if (piece != NONE) for (int r = 0; r < 3; r++) move[p * 3 + r] = middle[piece * 3 + r] / members[piece];
        }
        return move;
    }
}
