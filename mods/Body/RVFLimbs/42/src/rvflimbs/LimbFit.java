package rvflimbs;

import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

public final class LimbFit {
    private static final int FITS = 0x46465652, FEEL = 0x41465652, NAME = 16, HOLDS = 6, LIFTS = 2;
    private static final double MM = 1840, MOVE_STEP = 1e-5, SAME_POINT = 2e-5, CELL = 1e-4;
    private static final double REACH = 45, FAR = 90, BROAD = 80, STIFF = .05, HELD = 1, CLOSE = 15, ROOM = .5, TOP = 10, FACES_OUT = .2, WIDTH = 12, NEAR = 30, ALIKE = .2, RAISE = 1.6, HOLD_WIDTH = 6, SHARE = .1, SMALLEST = .01;
    private static final int ARM = 1, LEG = 2, TRUNK = 4, NONE = 255;

    private final float[] file;
    private final double[] home;
    private final byte[] along, hard;
    private final double[] place, out, run;
    private final byte[] groups;
    private final Bones bones;
    private int[] holds;
    private double[] holdWeights;

    private record Bones(String[] names, byte[] withSkin, byte[] first, byte[] second, byte[] shareOfSecond) {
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

        double[] partsOfCorners(int i, double[] skin, int[] corners, double[] place, double[] out) {
            int a = corners[triangle[i] * 3] * 3, b = corners[triangle[i] * 3 + 1] * 3, c = corners[triangle[i] * 3 + 2] * 3;
            double uu = 0, uv = 0, vv = 0, pu = 0, pv = 0;
            for (int r = 0; r < 3; r++) {
                double u = skin[b + r] - skin[a + r], v = skin[c + r] - skin[a + r], p = place[i * 3 + r] + far[i] * out[i * 3 + r] - skin[a + r];
                uu += u * u;
                uv += u * v;
                vv += v * v;
                pu += p * u;
                pv += p * v;
            }
            double det = uu * vv - uv * uv, second = Math.clamp((vv * pu - uv * pv) / det, 0, 1), third = Math.clamp((uu * pv - uv * pu) / det, 0, 1);
            return new double[] {Math.clamp(1 - second - third, 0, 1), second, third};
        }
    }

    private LimbFit(float[] file, double[] home, byte[] along, byte[] hard, double[] place, double[] out, double[] run, byte[] groups, Bones bones) {
        this.file = file;
        this.home = home;
        this.along = along;
        this.hard = hard;
        this.place = place;
        this.out = out;
        this.run = run;
        this.groups = groups;
        this.bones = bones;
    }

    public static LimbFit read(byte[] fits, byte[] feel) throws IOException {
        ByteBuffer a = ByteBuffer.wrap(feel).order(ByteOrder.LITTLE_ENDIAN), b = ByteBuffer.wrap(fits).order(ByteOrder.LITTLE_ENDIAN);
        if (a.getInt() != FEEL || a.getInt() != 2 || b.getInt() != FITS || b.getInt() != 1) throw new IOException("not a fits table of version 1 and a feel table of version 2");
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
        byte[] along = new byte[n], hard = new byte[n], groups = new byte[m];
        double[] place = new double[m * 3], out = new double[m * 3], run = new double[m * 3];
        a.get(along).get(hard);
        for (int i = 0; i < place.length; i++) place[i] = a.getFloat() * MM;
        for (int i = 0; i < out.length; i++) out[i] = a.getFloat();
        for (int i = 0; i < run.length; i++) run[i] = a.getFloat();
        a.get(groups);
        String[] names = new String[a.get()];
        for (int i = 0; i < names.length; i++) names[i] = name(a);
        Bones bones = new Bones(names, new byte[n], new byte[n], new byte[n], new byte[n]);
        a.get(bones.withSkin).get(bones.first).get(bones.second).get(bones.shareOfSecond);
        return new LimbFit(file, home, along, hard, place, out, run, groups, bones);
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
        hold();
        double[] way = shift(feel(skin, body, side, place, out, groups, FAR).far), there = new double[way.length];
        for (int i = 0; i < way.length; i++) there[i] = place[i] + way[i];
        Felt near = feel(skin, body, side, there, out, groups, REACH);
        double[] rest = calm(near.far);
        for (int i = 0; i < way.length; i++) way[i] += rest[i / 3] * out[i];
        for (int k = 0; k < LIFTS; k++) lift(way, skin, body, side);
        double[] moves = moves(way), borrowed = borrow(near, skin, there, limb, body);
        float[] placed = new float[limb.points.length], weights = new float[point.length * 4];
        int[] of = new int[point.length * 4];
        for (int v = 0; v < point.length; v++) {
            for (int k = 0; k < 3; k++) placed[v * 3 + k] = (float) ((home[point[v] * 3 + k] + moves[point[v] * 3 + k]) / MM * (k == 2 ? turn : 1));
            largest(borrowed, point[v] * limb.names.length, limb.names.length, weights, of, v * 4);
        }
        return new Fitted(placed, weights, of);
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
            double[] parts = felt.partsOfCorners(from, skin, body.triangles, there, out);
            for (int c = 0; c < 3; c++) {
                int corner = body.triangles[felt.triangle[from] * 3 + c] * 4;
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
        double[] far = felt.far;
        for (int t = 0; t < n; t++) {
            int a = f[t * 3] * 3, b = f[t * 3 + 1] * 3, c = f[t * 3 + 2] * 3, group = of[a / 3] | of[b / 3] | of[c / 3];
            double nx = normal[t * 3] * outward, ny = normal[t * 3 + 1] * outward, nz = normal[t * 3 + 2] * outward;
            double x0 = Math.min(skin[a], Math.min(skin[b], skin[c])) - reach, x1 = Math.max(skin[a], Math.max(skin[b], skin[c])) + reach;
            double y0 = Math.min(skin[a + 1], Math.min(skin[b + 1], skin[c + 1])) - reach, y1 = Math.max(skin[a + 1], Math.max(skin[b + 1], skin[c + 1])) + reach;
            for (int i = 0; i < far.length; i++) {
                int p = i * 3;
                if ((groups[i] & group) == 0 || place[p] < x0 || place[p] > x1 || place[p + 1] < y0 || place[p + 1] > y1) continue;
                double facing = nx * out[p] + ny * out[p + 1] + nz * out[p + 2];
                if (!(facing > FACES_OUT)) continue;
                double s = ((skin[a] - place[p]) * nx + (skin[a + 1] - place[p + 1]) * ny + (skin[a + 2] - place[p + 2]) * nz) / facing;
                if (Math.abs(s) >= reach || Math.abs(s) >= Math.abs(far[i])) continue;
                double hx = place[p] + s * out[p], hy = place[p + 1] + s * out[p + 1], hz = place[p + 2] + s * out[p + 2];
                if (inside(skin, a, b, c, hx, hy, hz, nx, ny, nz) && inside(skin, b, c, a, hx, hy, hz, nx, ny, nz) && inside(skin, c, a, b, hx, hy, hz, nx, ny, nz)) {
                    far[i] = s;
                    felt.triangle[i] = t;
                }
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
                double dx = home[p * 3] - place[i * 3], dy = home[p * 3 + 1] - place[i * 3 + 1], dz = home[p * 3 + 2] - place[i * 3 + 2], d = dx * dx + dy * dy + dz * dz;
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

    private void lift(double[] way, double[] skin, SkinnedShape body, char side) {
        double[] moves = moves(way);
        int n = 0;
        int[] point = new int[along.length];
        double[] at = new double[home.length], facing = new double[home.length];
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
                above += w * ((home[p * 3] - place[i]) * out[i] + (home[p * 3 + 1] - place[i + 1]) * out[i + 1] + (home[p * 3 + 2] - place[i + 2]) * out[i + 2]);
            }
            if (above <= 1) continue;
            double length = Math.sqrt(x * x + y * y + z * z);
            for (int r = 0; r < 3; r++) at[n * 3 + r] = home[p * 3 + r] + moves[p * 3 + r];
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
