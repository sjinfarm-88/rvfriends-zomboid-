package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

public final class Garments {
    public static final String TAG = "#rvf.";
    public static String dataDir;
    public static volatile boolean fileHookLive;
    public static volatile Boolean forced;

    static final int SAMPLE_K = 12;
    static final float SAMPLE_REACH = 0.12f;
    static final float WEIGHT_FLOOR = 0.05f;
    static final int CLOUD_K = 4;
    static final float CLOUD_REACH = 0.04f;
    static final float CLOUD_QUERY = 0.06f;
    static final float NORMAL_QUERY = 0.3f;
    static final float CLEARANCE = 0.0008f;
    static final float STEP_CAP = 0.006f;
    static final float TOTAL_CAP = 0.012f;
    static final int CLEARANCE_PASSES = 3;
    static final float BOX_MARGIN = 0.15f;
    static final double MAX_CONDITION = 1e4;
    static final int DRESS = 1 << 11;

    private static final Map<String, String> canonical = new ConcurrentHashMap<>();
    private static final Map<String, Body> bodies = new ConcurrentHashMap<>();
    private static final Set<String> missing = ConcurrentHashMap.newKeySet();

    private Garments() {
    }

    public static boolean fitAllowed() {
        Boolean f = forced;
        if (f != null) return f;
        try {
            zombie.SandboxOptions.SandboxOption o = zombie.SandboxOptions.instance.getOptionByName("RVFBodyModel.FitClothes");
            return !(o instanceof zombie.SandboxOptions.BooleanSandboxOption b) || b.getValue();
        } catch (RuntimeException | LinkageError e) {
            return true;
        }
    }

    public static String tag(String meshName, String body, int hidden) {
        if (!usable(meshName, body)) return meshName;
        return insert(meshName, text(body, hidden, null));
    }

    public static String tagStatic(String meshName, String body, String bone, int hidden) {
        if (bone == null || !usable(meshName, body)) return meshName;
        Body b = load(body);
        if (b == null || b.bindOf(bone) == null) return meshName;
        return insert(meshName, text(body, hidden, bone));
    }

    private static boolean usable(String meshName, String body) {
        if (meshName == null || body == null || !fileHookLive || meshName.contains(TAG)) return false;
        if (meshName.toLowerCase(Locale.ROOT).contains("rvfbodymodel") || !fitAllowed()) return false;
        canonical.putIfAbsent(body.toLowerCase(Locale.ROOT), body);
        return load(body) != null;
    }

    private static String text(String body, int hidden, String bone) {
        StringBuilder s = new StringBuilder(TAG).append(body.toLowerCase(Locale.ROOT));
        if (hidden != 0) s.append('!').append(Integer.toHexString(hidden));
        if (bone != null) s.append('@').append(bone.toLowerCase(Locale.ROOT));
        return s.toString();
    }

    private static String insert(String meshName, String tag) {
        int bar = meshName.indexOf('|');
        return bar < 0 ? meshName + tag : meshName.substring(0, bar) + tag + meshName.substring(bar);
    }

    public static String fileName(String path) {
        fileHookLive = true;
        return untag(path);
    }

    public static String untag(String path) {
        if (path == null) return null;
        int at = path.indexOf(TAG);
        if (at < 0) return path;
        int bar = path.indexOf('|', at);
        return bar < 0 ? path.substring(0, at) : path.substring(0, at) + path.substring(bar);
    }

    static final class Tag {
        final String body;
        final int hidden;
        final String bone;

        Tag(String body, int hidden, String bone) {
            this.body = body;
            this.hidden = hidden;
            this.bone = bone;
        }
    }

    static Tag parse(String path) {
        int at = path == null ? -1 : path.indexOf(TAG);
        if (at < 0) return null;
        int end = path.indexOf('|', at);
        String s = path.substring(at + TAG.length(), end < 0 ? path.length() : end);
        String bone = null;
        int hidden = 0;
        int b = s.indexOf('@');
        if (b >= 0) {
            bone = s.substring(b + 1);
            s = s.substring(0, b);
        }
        int h = s.indexOf('!');
        if (h >= 0) {
            hidden = Integer.parseUnsignedInt(s.substring(h + 1), 16);
            s = s.substring(0, h);
        }
        return s.isEmpty() ? null : new Tag(s, hidden, bone);
    }

    static final class Result {
        float[] positions;
        float[] weights;
        int[] bones;
        int fitted;
        String skipped;

        static Result skip(String why) {
            Result r = new Result();
            r.skipped = why;
            return r;
        }
    }

    static Result fitSkinned(Body body, int hidden, float[] raw, float[] blendWeights, int[] blendBones, float[][] offsets,
                             String[] skeleton, int[] parents, int[] elements, long deadline) {
        int n = raw.length / 3, nb = body.bones.length, ns = skeleton.length;
        boolean[] used = new boolean[ns];
        for (int i = 0; i < n * 4; i++) {
            int s = blendBones[i];
            if (blendWeights[i] > 0f && s >= 0 && s < ns) used[s] = true;
        }
        int[] toBody = new int[ns];
        for (int s = 0; s < ns; s++) {
            int b = skeleton[s] == null ? -1 : body.indexOf(skeleton[s]);
            toBody[s] = b >= 0 && body.binds[b] != null && offsets[s] != null ? b : -1;
        }
        int[] carrier = new int[ns];
        for (int s = 0; s < ns; s++) carrier[s] = carrier(s, skeleton, parents, toBody, used);
        double[] blend = new double[n * 12];
        float[] profile = new float[n * nb];
        float[] share = new float[n];
        boolean[] ok = new boolean[n];
        boolean[] direct = new boolean[n];
        double[] m = new double[12];
        for (int v = 0; v < n; v++) {
            double carried = 0, total = 0;
            boolean all = true;
            for (int k = 0; k < 4; k++) {
                float w = blendWeights[v * 4 + k];
                int s = blendBones[v * 4 + k];
                if (w <= 0f) continue;
                total += w;
                int c = s >= 0 && s < ns ? carrier[s] : -1;
                if (c != s) all = false;
                if (c < 0) continue;
                Affine.multiply(body.binds[toBody[c]], offsets[c], m);
                for (int e = 0; e < 12; e++) blend[v * 12 + e] += w * m[e];
                profile[v * nb + toBody[c]] += w;
                carried += w;
            }
            if (carried <= 0) continue;
            for (int e = 0; e < 12; e++) blend[v * 12 + e] /= carried;
            for (int b = 0; b < nb; b++) profile[v * nb + b] /= (float) carried;
            share[v] = (float) Math.min(1.0, carried / total);
            ok[v] = Affine.wellConditioned(blend, v * 12, MAX_CONDITION);
            direct[v] = ok[v] && all;
        }
        Result r = new Result();
        float[] g = target(body, hidden, raw, blend, ok, profile, share, elements, deadline, r);
        if (g == null) return r;
        float[] weights = blendWeights.clone();
        int[] bones = blendBones.clone();
        int moved = Arms.reweigh(body, g, direct, weights, bones, offsets, toBody, blend, deadline);
        if (moved < 0) return Result.skip("over the time limit");
        if (moved > 0) {
            r.weights = weights;
            r.bones = bones;
        }
        r.positions = solve(raw, blend, ok, g);
        return r;
    }

    private static int carrier(int s, String[] skeleton, int[] parents, int[] toBody, boolean[] used) {
        if (toBody[s] >= 0) return s;
        for (int a = s, step = 0; a >= 0 && step <= skeleton.length; step++) {
            if (held(skeleton[a])) return -1;
            if (a != s && toBody[a] >= 0 && used[a]) return a;
            a = parents != null && a < parents.length && parents[a] < skeleton.length ? parents[a] : -1;
        }
        return -1;
    }

    private static boolean held(String bone) {
        return bone != null && bone.toLowerCase(Locale.ROOT).contains("prop");
    }

    static Result fitStatic(Body body, String bone, int hidden, float[] raw, float[] meshTransform, int[] elements, long deadline) {
        int b = body.indexOf(bone);
        if (b < 0 || body.binds[b] == null) return Result.skip("bone " + bone + " is not on our body");
        double[] m = new double[12];
        Affine.multiply(body.binds[b], meshTransform == null ? Affine.IDENTITY : meshTransform, m);
        if (!Affine.wellConditioned(m, 0, MAX_CONDITION)) return Result.skip("bad mesh transform");
        int n = raw.length / 3, nb = body.bones.length;
        double[] blend = new double[n * 12];
        float[] profile = new float[n * nb];
        boolean[] ok = new boolean[n];
        for (int v = 0; v < n; v++) {
            System.arraycopy(m, 0, blend, v * 12, 12);
            profile[v * nb + b] = 1f;
            ok[v] = true;
        }
        Result r = new Result();
        float[] g = target(body.forStatics(), hidden, raw, blend, ok, profile, null, elements, deadline, r);
        if (g != null) r.positions = solve(raw, blend, ok, g);
        return r;
    }

    private static float[] target(Body body, int hidden, float[] raw, double[] blend, boolean[] ok, float[] profile, float[] share,
                                  int[] elements, long deadline, Result r) {
        int n = raw.length / 3;
        float[] p = raw.clone();
        int count = 0, inBox = 0;
        for (int v = 0; v < n; v++) {
            if (!ok[v]) continue;
            Affine.apply(blend, v * 12, raw[v * 3], raw[v * 3 + 1], raw[v * 3 + 2], p, v * 3);
            count++;
            if (body.inBox(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], BOX_MARGIN)) inBox++;
        }
        if (count == 0) r.skipped = "no vertex is weighted to our body's bones";
        else if (inBox * 2 < count) r.skipped = "most of it lies away from the body (" + inBox + " of " + count + " vertices near it)";
        if (r.skipped != null) return null;
        float[] g = follow(body, p, ok, profile, deadline);
        if (g == null || !clear(body, hidden, g, ok, copiesOf(raw, ok), elements, deadline)) {
            r.skipped = "over the time limit";
            return null;
        }
        if (share != null) {
            for (int v = 0; v < n; v++) {
                if (!ok[v] || share[v] >= 1f) continue;
                for (int k = 0; k < 3; k++) g[v * 3 + k] = p[v * 3 + k] + share[v] * (g[v * 3 + k] - p[v * 3 + k]);
            }
        }
        r.fitted = count;
        return g;
    }

    private static float[] solve(float[] raw, double[] blend, boolean[] ok, float[] g) {
        float[] out = raw.clone();
        double[] inv = new double[12];
        for (int v = 0; v < out.length / 3; v++) {
            if (!ok[v]) continue;
            Affine.invert(blend, v * 12, inv);
            Affine.apply(inv, 0, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], out, v * 3);
        }
        return out;
    }

    static float[] follow(Body body, float[] p, boolean[] ok, float[] profile, long deadline) {
        int n = p.length / 3, nb = body.bones.length;
        float[] out = p.clone();
        int[] idx = new int[SAMPLE_K];
        float[] dist = new float[SAMPLE_K];
        for (int v = 0; v < n; v++) {
            if ((v & 255) == 0 && System.nanoTime() > deadline) return null;
            if (!ok[v]) continue;
            int found = body.sampleGrid.nearest(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], SAMPLE_K, SAMPLE_REACH, idx, dist);
            if (found == 0) continue;
            double gl = 0;
            for (int b = 0; b < nb; b++) gl += profile[v * nb + b] * profile[v * nb + b];
            gl = Math.sqrt(gl) + 1e-9;
            double sw = 0, dx = 0, dy = 0, dz = 0;
            for (int j = 0; j < found; j++) {
                int s = idx[j];
                double d = dist[j];
                double w = 1.0 / (d * d + 1e-6);
                double dot = 0;
                for (int k = 0; k < 4; k++) dot += body.sampleWeights[s * 4 + k] * profile[v * nb + (body.sampleBones[s * 4 + k] & 0xff)];
                double sim = dot / (gl * (body.sampleWeightLength[s] + 1e-9));
                w *= Math.min(1.0, Math.max(0.0, sim)) + WEIGHT_FLOOR;
                dx += w * body.samples[s * 6 + 3];
                dy += w * body.samples[s * 6 + 4];
                dz += w * body.samples[s * 6 + 5];
                sw += w;
            }
            if (sw <= 0) continue;
            out[v * 3] += (float) (dx / sw);
            out[v * 3 + 1] += (float) (dy / sw);
            out[v * 3 + 2] += (float) (dz / sw);
        }
        return out;
    }

    static int[] copiesOf(float[] raw, boolean[] ok) {
        int n = raw.length / 3;
        int[] first = new int[n];
        int size = Integer.highestOneBit(Math.max(2, n)) << 2;
        int[] table = new int[size];
        Arrays.fill(table, -1);
        for (int v = 0; v < n; v++) {
            first[v] = v;
            if (!ok[v]) continue;
            int x = Float.floatToIntBits(raw[v * 3]), y = Float.floatToIntBits(raw[v * 3 + 1]), z = Float.floatToIntBits(raw[v * 3 + 2]);
            int h = x * 0x9E3779B1 ^ y * 0x85EBCA77 ^ z * 0xC2B2AE3D;
            for (int slot = (h ^ h >>> 16) & (size - 1); ; slot = (slot + 1) & (size - 1)) {
                int u = table[slot];
                if (u < 0) {
                    table[slot] = v;
                    break;
                }
                if (Float.floatToIntBits(raw[u * 3]) == x && Float.floatToIntBits(raw[u * 3 + 1]) == y && Float.floatToIntBits(raw[u * 3 + 2]) == z) {
                    first[v] = u;
                    break;
                }
            }
        }
        return first;
    }

    static boolean clear(Body body, int hidden, float[] g, boolean[] ok, int[] first, int[] elements, long deadline) {
        int n = g.length / 3;
        int visible = ~(hidden | DRESS) & 0xffff;
        int[] faces = facesOf(elements, ok, n);
        long[] edges = edgesOf(faces);
        float[] start = g.clone();
        float[] need = new float[n];
        float[] normal = new float[n * 3];
        boolean[] hasNormal = new boolean[n];
        Probe probe = new Probe();
        for (int pass = 0; pass < CLEARANCE_PASSES; pass++) {
            Arrays.fill(need, 0f);
            Arrays.fill(hasNormal, false);
            for (int v = 0; v < n; v++) {
                if ((v & 255) == 0 && System.nanoTime() > deadline) return false;
                if (!ok[v]) continue;
                probe.at(body, visible, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], CLOUD_QUERY);
                need[v] = probe.need;
                if (probe.found) {
                    normal[v * 3] = probe.nx;
                    normal[v * 3 + 1] = probe.ny;
                    normal[v * 3 + 2] = probe.nz;
                    hasNormal[v] = true;
                }
            }
            for (int e = 0; e < edges.length; e++) {
                if ((e & 255) == 0 && System.nanoTime() > deadline) return false;
                int a = (int) (edges[e] >>> 32), b = (int) edges[e];
                probe.at(body, visible, (g[a * 3] + g[b * 3]) * 0.5f, (g[a * 3 + 1] + g[b * 3 + 1]) * 0.5f, (g[a * 3 + 2] + g[b * 3 + 2]) * 0.5f,
                    CLOUD_QUERY);
                need[a] = Math.max(need[a], probe.need);
                need[b] = Math.max(need[b], probe.need);
            }
            for (int t = 0; t + 2 < faces.length; t += 3) {
                if ((t & 1023) == 0 && System.nanoTime() > deadline) return false;
                int a = faces[t], b = faces[t + 1], c = faces[t + 2];
                probe.at(body, visible, (g[a * 3] + g[b * 3] + g[c * 3]) / 3f, (g[a * 3 + 1] + g[b * 3 + 1] + g[c * 3 + 1]) / 3f,
                    (g[a * 3 + 2] + g[b * 3 + 2] + g[c * 3 + 2]) / 3f, CLOUD_QUERY);
                need[a] = Math.max(need[a], probe.need);
                need[b] = Math.max(need[b], probe.need);
                need[c] = Math.max(need[c], probe.need);
            }
            for (int v = 0; v < n; v++) if (first[v] != v) need[first[v]] = Math.max(need[first[v]], need[v]);
            for (int v = 0; v < n; v++) if (first[v] != v) need[v] = need[first[v]];
            float most = 0f;
            for (int v = 0; v < n; v++) most = Math.max(most, need[v]);
            if (most < 1e-6f) break;
            for (int v = 0; v < n; v++) {
                if (need[v] <= 0f) continue;
                if (!hasNormal[v]) {
                    probe.at(body, visible, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], NORMAL_QUERY);
                    if (!probe.found) continue;
                    normal[v * 3] = probe.nx;
                    normal[v * 3 + 1] = probe.ny;
                    normal[v * 3 + 2] = probe.nz;
                }
                float push = Math.min(need[v], STEP_CAP);
                for (int k = 0; k < 3; k++) g[v * 3 + k] += normal[v * 3 + k] * push;
                float mx = g[v * 3] - start[v * 3], my = g[v * 3 + 1] - start[v * 3 + 1], mz = g[v * 3 + 2] - start[v * 3 + 2];
                float len = (float) Math.sqrt(mx * mx + my * my + mz * mz);
                if (len > TOTAL_CAP) {
                    float f = TOTAL_CAP / len;
                    g[v * 3] = start[v * 3] + mx * f;
                    g[v * 3 + 1] = start[v * 3 + 1] + my * f;
                    g[v * 3 + 2] = start[v * 3 + 2] + mz * f;
                }
            }
        }
        return true;
    }

    static final class Probe {
        final int[] idx = new int[CLOUD_K];
        final float[] dist = new float[CLOUD_K];
        boolean found;
        float need, nx, ny, nz;

        void at(Body body, int visible, float x, float y, float z, float reach) {
            need = 0f;
            int count = body.cloudGrid.nearest(x, y, z, CLOUD_K, reach, idx, dist);
            found = count > 0;
            if (!found) return;
            double sw = 0;
            for (int j = 0; j < count; j++) sw += 1.0 / (dist[j] + 1e-5);
            double ax = 0, ay = 0, az = 0, vis = 0;
            float[] c = body.cloud;
            for (int j = 0; j < count; j++) {
                double w = 1.0 / (dist[j] + 1e-5) / sw;
                int o = idx[j] * 6;
                ax += w * c[o + 3];
                ay += w * c[o + 4];
                az += w * c[o + 5];
                if ((body.cloudBits[idx[j]] & visible) != 0) vis += w;
            }
            double len = Math.sqrt(ax * ax + ay * ay + az * az) + 1e-12;
            ax /= len;
            ay /= len;
            az /= len;
            double side = 0;
            for (int j = 0; j < count; j++) {
                double w = 1.0 / (dist[j] + 1e-5) / sw;
                int o = idx[j] * 6;
                side += w * ((x - c[o]) * ax + (y - c[o + 1]) * ay + (z - c[o + 2]) * az);
            }
            nx = (float) ax;
            ny = (float) ay;
            nz = (float) az;
            if (dist[0] < CLOUD_REACH) need = (float) (Math.max(0.0, CLEARANCE - side) * vis);
        }
    }

    private static int[] facesOf(int[] elements, boolean[] ok, int n) {
        int[] out = new int[elements.length - elements.length % 3];
        int at = 0;
        for (int t = 0; t + 2 < elements.length; t += 3) {
            int a = elements[t], b = elements[t + 1], c = elements[t + 2];
            if (a < 0 || b < 0 || c < 0 || a >= n || b >= n || c >= n || !ok[a] || !ok[b] || !ok[c]) continue;
            out[at++] = a;
            out[at++] = b;
            out[at++] = c;
        }
        return Arrays.copyOf(out, at);
    }

    private static long[] edgesOf(int[] faces) {
        HashSet<Long> set = new HashSet<>();
        for (int t = 0; t + 2 < faces.length; t += 3) {
            for (int k = 0; k < 3; k++) {
                int a = faces[t + k], b = faces[t + (k + 1) % 3];
                set.add(((long) Math.min(a, b) << 32) | (Math.max(a, b) & 0xffffffffL));
            }
        }
        long[] out = new long[set.size()];
        int i = 0;
        for (long e : set) out[i++] = e;
        Arrays.sort(out);
        return out;
    }

    static final class Body {
        final String id;
        final String[] bones;
        final Map<String, Integer> boneIndex = new HashMap<>();
        final float[] samples;
        final byte[] sampleBones;
        final float[] sampleWeights;
        final float[] sampleWeightLength;
        final byte[] targetBones;
        final float[] targetWeights;
        final float[] cloud;
        final short[] cloudBits;
        final byte[] cloudBones;
        final float[] cloudWeights;
        final float[][] binds;
        final PointGrid sampleGrid;
        final PointGrid cloudGrid;
        final float[] box = new float[6];
        private volatile Body forStatics;
        private PointGrid skinGrid;
        int[] skinIndex;

        Body(String id, String[] bones, float[] samples, byte[] sampleBones, float[] sampleWeights, byte[] targetBones,
             float[] targetWeights, float[] cloud, short[] cloudBits, byte[] cloudBones, float[] cloudWeights, float[][] binds,
             PointGrid sampleGrid) {
            this.id = id;
            this.bones = bones;
            for (int i = 0; i < bones.length; i++) boneIndex.put(bones[i].toLowerCase(Locale.ROOT), i);
            this.samples = samples;
            this.sampleBones = sampleBones;
            this.sampleWeights = sampleWeights;
            this.targetBones = targetBones;
            this.targetWeights = targetWeights;
            this.cloud = cloud;
            this.cloudBits = cloudBits;
            this.cloudBones = cloudBones;
            this.cloudWeights = cloudWeights;
            this.binds = binds;
            int ns = samples.length / 6;
            sampleWeightLength = new float[ns];
            for (int s = 0; s < ns; s++) {
                double l = 0;
                for (int k = 0; k < 4; k++) l += sampleWeights[s * 4 + k] * sampleWeights[s * 4 + k];
                sampleWeightLength[s] = (float) Math.sqrt(l);
            }
            this.sampleGrid = sampleGrid != null ? sampleGrid : new PointGrid(samples, 6, 0.03f);
            this.cloudGrid = new PointGrid(cloud, 6, 0.02f);
            Arrays.fill(box, 0, 3, Float.MAX_VALUE);
            Arrays.fill(box, 3, 6, -Float.MAX_VALUE);
            for (int i = 0; i < cloud.length; i += 6) {
                for (int k = 0; k < 3; k++) {
                    box[k] = Math.min(box[k], cloud[i + k]);
                    box[3 + k] = Math.max(box[3 + k], cloud[i + k]);
                }
            }
        }

        int indexOf(String bone) {
            Integer i = bone == null ? null : boneIndex.get(bone.toLowerCase(Locale.ROOT));
            return i == null ? -1 : i;
        }

        synchronized PointGrid skinGrid() {
            if (skinGrid != null) return skinGrid;
            int nc = cloudBits.length, kept = 0;
            for (int c = 0; c < nc; c++) if ((cloudBits[c] & DRESS) == 0) kept++;
            float[] points = new float[kept * 3];
            int[] index = new int[kept];
            for (int c = 0, at = 0; c < nc; c++) {
                if ((cloudBits[c] & DRESS) != 0) continue;
                System.arraycopy(cloud, c * 6, points, at * 3, 3);
                index[at++] = c;
            }
            skinIndex = index;
            skinGrid = new PointGrid(points, 3, 0.02f);
            return skinGrid;
        }

        float[] bindOf(String bone) {
            int i = indexOf(bone);
            return i < 0 ? null : binds[i];
        }

        boolean inBox(float x, float y, float z, float margin) {
            return x >= box[0] - margin && y >= box[1] - margin && z >= box[2] - margin
                && x <= box[3] + margin && y <= box[4] + margin && z <= box[5] + margin;
        }

        Body forStatics() {
            Body b = forStatics;
            if (b != null) return b;
            Map<String, Float> girth = Girth.forBody(id);
            b = girth == null ? this : inflated(girth);
            forStatics = b;
            return b;
        }

        private Body inflated(Map<String, Float> girth) {
            double[][] scale = new double[bones.length][];
            for (Map.Entry<String, Float> e : girth.entrySet()) {
                int i = indexOf(e.getKey());
                if (i >= 0 && binds[i] != null) scale[i] = Affine.boneScale(binds[i], e.getValue());
            }
            int ns = samples.length / 6;
            float[] s2 = samples.clone();
            double[] m = new double[12];
            float[] t = new float[3];
            for (int s = 0; s < ns; s++) {
                float tx = samples[s * 6] + samples[s * 6 + 3], ty = samples[s * 6 + 1] + samples[s * 6 + 4], tz = samples[s * 6 + 2] + samples[s * 6 + 5];
                Affine.blend(scale, targetBones, targetWeights, s * 4, m);
                Affine.apply(m, 0, tx, ty, tz, t, 0);
                for (int k = 0; k < 3; k++) s2[s * 6 + 3 + k] = t[k] - samples[s * 6 + k];
            }
            int nc = cloud.length / 6;
            float[] c2 = cloud.clone();
            double[] inv = new double[12];
            for (int c = 0; c < nc; c++) {
                Affine.blend(scale, cloudBones, cloudWeights, c * 4, m);
                Affine.apply(m, 0, cloud[c * 6], cloud[c * 6 + 1], cloud[c * 6 + 2], c2, c * 6);
                Affine.invert(m, 0, inv);
                double nx = cloud[c * 6 + 3], ny = cloud[c * 6 + 4], nz = cloud[c * 6 + 5];
                double ax = inv[0] * nx + inv[4] * ny + inv[8] * nz;
                double ay = inv[1] * nx + inv[5] * ny + inv[9] * nz;
                double az = inv[2] * nx + inv[6] * ny + inv[10] * nz;
                double len = Math.sqrt(ax * ax + ay * ay + az * az) + 1e-12;
                c2[c * 6 + 3] = (float) (ax / len);
                c2[c * 6 + 4] = (float) (ay / len);
                c2[c * 6 + 5] = (float) (az / len);
            }
            return new Body(id, bones, s2, sampleBones, sampleWeights, targetBones, targetWeights, c2, cloudBits, cloudBones, cloudWeights,
                binds, sampleGrid);
        }
    }

    static Body load(String bodyId) {
        String key = bodyId.toLowerCase(Locale.ROOT);
        Body body = bodies.get(key);
        if (body != null || missing.contains(key)) return body;
        synchronized (bodies) {
            body = bodies.get(key);
            if (body != null || missing.contains(key)) return body;
            File file = fileFor(canonical.getOrDefault(key, bodyId));
            try {
                if (file == null || !file.isFile()) throw new IOException("no file " + file);
                body = read(key, file);
                bodies.put(key, body);
                return body;
            } catch (IOException | RuntimeException e) {
                System.out.println("[RVFBodyModel] no clothes fitting for " + bodyId + ": " + e);
                missing.add(key);
                return null;
            }
        }
    }

    private static File fileFor(String bodyId) {
        if (dataDir != null) return new File(dataDir, bodyId + ".bin");
        String abs = zombie.ZomboidFileSystem.instance.getString("media/RVFBodyModel/conform/" + bodyId + ".bin");
        return abs == null ? null : new File(abs);
    }

    static Body read(String id, File file) throws IOException {
        ByteBuffer in = ByteBuffer.wrap(Files.readAllBytes(file.toPath()));
        byte[] magic = new byte[4];
        in.get(magic);
        if (!"RVFC".equals(new String(magic, StandardCharsets.US_ASCII)) || in.getInt() != 3) {
            throw new IOException("not a version 3 fitting file");
        }
        String[] bones = new String[in.getInt()];
        for (int i = 0; i < bones.length; i++) bones[i] = string(in);
        int ns = in.getInt();
        float[] samples = floats(in, ns * 6);
        byte[] sampleBones = bytes(in, ns * 4);
        float[] sampleWeights = weights(in, ns * 4);
        byte[] targetBones = bytes(in, ns * 4);
        float[] targetWeights = weights(in, ns * 4);
        int nc = in.getInt();
        float[] cloud = floats(in, nc * 6);
        short[] bits = new short[nc];
        for (int i = 0; i < nc; i++) bits[i] = in.getShort();
        byte[] cloudBones = bytes(in, nc * 4);
        float[] cloudWeights = weights(in, nc * 4);
        float[][] binds = new float[bones.length][];
        int nbind = in.getInt();
        for (int i = 0; i < nbind; i++) {
            String name = string(in);
            float[] m = floats(in, 16);
            for (int b = 0; b < bones.length; b++) if (bones[b].equalsIgnoreCase(name)) binds[b] = m;
        }
        for (byte[] list : new byte[][]{sampleBones, targetBones, cloudBones}) {
            for (byte b : list) if ((b & 0xff) >= bones.length) throw new IOException("bone index out of range");
        }
        return new Body(id, bones, samples, sampleBones, sampleWeights, targetBones, targetWeights, cloud, bits, cloudBones, cloudWeights,
            binds, null);
    }

    private static String string(ByteBuffer in) {
        byte[] b = new byte[in.getShort() & 0xffff];
        in.get(b);
        return new String(b, StandardCharsets.UTF_8);
    }

    private static float[] floats(ByteBuffer in, int count) {
        float[] out = new float[count];
        in.asFloatBuffer().get(out);
        in.position(in.position() + count * 4);
        return out;
    }

    private static byte[] bytes(ByteBuffer in, int count) {
        byte[] out = new byte[count];
        in.get(out);
        return out;
    }

    private static float[] weights(ByteBuffer in, int count) {
        float[] out = new float[count];
        for (int i = 0; i < count; i++) out[i] = (in.get() & 0xff) / 255f;
        for (int i = 0; i + 3 < count; i += 4) {
            float s = out[i] + out[i + 1] + out[i + 2] + out[i + 3];
            if (s > 0f) for (int k = 0; k < 4; k++) out[i + k] /= s;
        }
        return out;
    }
}
