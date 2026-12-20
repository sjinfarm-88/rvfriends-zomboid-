package rvfbodymodel;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import zombie.core.skinnedmodel.model.SkinningData;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexArray;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexType;

public final class Garments {
    public static final String TAG = "#rvf.";
    public static String dataDir;

    private static final int SAMPLE_K = 12;
    private static final float SAMPLE_REACH = 0.12f;
    private static final float WEIGHT_FLOOR = 0.05f;
    private static final int CLOUD_K = 4;
    private static final float CLOUD_REACH = 0.04f;
    private static final float CLEARANCE = 0.0008f;
    private static final float STEP_CAP = 0.006f;
    private static final float TOTAL_CAP = 0.012f;
    private static final int CLEARANCE_PASSES = 3;

    private static final Map<String, Body> bodies = new ConcurrentHashMap<>();
    private static final Map<String, Boolean> missing = new ConcurrentHashMap<>();
    private static volatile float zSign = 1f;

    private Garments() {
    }

    static final class Body {
        String[] bones;
        float[] samples;
        short[] sampleBones;
        float[] sampleWeights;
        float[] cloud;
        PointGrid sampleGrid;
        PointGrid cloudGrid;
        Map<String, float[]> binds = new HashMap<>();
    }

    public static String tagStatic(String meshName, String body, String bone) {
        Body b = body == null || bone == null ? null : load(body);
        if (b == null || !b.binds.containsKey(bone)) return meshName;
        return insertTag(meshName, body + "@" + bone);
    }

    public static boolean reshapeStatic(String path, VertexArray vertices, int[] elements) {
        String id = bodyIn(path);
        int at = id == null ? -1 : id.indexOf('@');
        if (at < 0) return false;
        Body body = load(id.substring(0, at));
        float[] bind = body == null ? null : body.binds.get(id.substring(at + 1));
        int bone = body == null ? -1 : java.util.Arrays.asList(body.bones).indexOf(id.substring(at + 1));
        if (bind == null || bone < 0 || vertices == null || elements == null) return false;
        int posElement = vertices.format.indexOf(VertexType.VertexArray);
        int n = vertices.numVertices, nb = body.bones.length;
        float[] pos = new float[n * 3];
        float[] bones = new float[n * nb];
        for (int v = 0; v < n; v++) {
            float x = vertices.getElementFloat(v, posElement, 0), y = vertices.getElementFloat(v, posElement, 1), z = vertices.getElementFloat(v, posElement, 2);
            for (int r = 0; r < 3; r++) pos[v * 3 + r] = bind[r * 4] * x + bind[r * 4 + 1] * y + bind[r * 4 + 2] * z + bind[r * 4 + 3];
            bones[v * nb + bone] = 1f;
        }
        float[] out = follow(body, pos, bones, true);
        keepClear(body, out, elements);
        float[] inv = invertRigid(bind);
        for (int v = 0; v < n; v++) {
            float x = out[v * 3], y = out[v * 3 + 1], z = out[v * 3 + 2];
            vertices.setElement(v, posElement, inv[0] * x + inv[1] * y + inv[2] * z + inv[3], inv[4] * x + inv[5] * y + inv[6] * z + inv[7],
                inv[8] * x + inv[9] * y + inv[10] * z + inv[11]);
        }
        return true;
    }

    private static float[] invertRigid(float[] m) {
        float[] r = new float[12];
        for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) r[i * 4 + j] = m[j * 4 + i];
        for (int i = 0; i < 3; i++) r[i * 4 + 3] = -(r[i * 4] * m[3] + r[i * 4 + 1] * m[7] + r[i * 4 + 2] * m[11]);
        return r;
    }

    public static String tag(String meshName, String body) {
        if (meshName == null || body == null || load(body) == null) return meshName;
        return insertTag(meshName, body);
    }

    private static String insertTag(String meshName, String body) {
        if (meshName.contains(TAG)) return meshName;
        int bar = meshName.indexOf('|');
        return bar < 0 ? meshName + TAG + body : meshName.substring(0, bar) + TAG + body + meshName.substring(bar);
    }

    public static String untag(String path) {
        if (path == null) return null;
        int at = path.indexOf(TAG);
        if (at < 0) return path;
        int bar = path.indexOf('|', at);
        return bar < 0 ? path.substring(0, at) : path.substring(0, at) + path.substring(bar);
    }

    public static String bodyIn(String path) {
        if (path == null) return null;
        int at = path.indexOf(TAG);
        if (at < 0) return null;
        int end = path.indexOf('|', at);
        return path.substring(at + TAG.length(), end < 0 ? path.length() : end);
    }

    public static void noteGameBody(String path, VertexArray vertices) {
        if (path == null || vertices == null) return;
        String p = path.toLowerCase();
        if (!p.endsWith("skinned/malebody")) return;
        int pos = vertices.format.indexOf(VertexType.VertexArray);
        float min = Float.MAX_VALUE, max = -Float.MAX_VALUE;
        for (int v = 0; v < vertices.numVertices; v++) {
            float z = vertices.getElementFloat(v, pos, 2);
            min = Math.min(min, z);
            max = Math.max(max, z);
        }
        zSign = Math.abs(max - 0.122f) < Math.abs(-min - 0.122f) ? 1f : -1f;
        System.out.println("[RVFBodyModel] game body z " + min + ".." + max + " -> garment space sign " + zSign);
    }

    public static boolean reshape(String path, VertexArray vertices, int[] elements, SkinningData skinnedTo) {
        String bodyId = bodyIn(path);
        Body body = bodyId == null ? null : load(bodyId);
        if (body == null || vertices == null || elements == null) return false;
        int posElement = vertices.format.indexOf(VertexType.VertexArray);
        int weightElement = vertices.format.indexOf(VertexType.BlendWeightArray);
        int indexElement = vertices.format.indexOf(VertexType.BlendIndexArray);
        if (posElement < 0) return false;
        int n = vertices.numVertices;
        float[] pos = new float[n * 3];
        for (int v = 0; v < n; v++) {
            pos[v * 3] = vertices.getElementFloat(v, posElement, 0);
            pos[v * 3 + 1] = vertices.getElementFloat(v, posElement, 1);
            pos[v * 3 + 2] = vertices.getElementFloat(v, posElement, 2) * zSign;
        }
        float[] bones = boneProfile(vertices, weightElement, indexElement, n, body, skinnedTo);
        float[] out = follow(body, pos, bones, false);
        keepClear(body, out, elements);
        for (int v = 0; v < n; v++) {
            vertices.setElement(v, posElement, out[v * 3], out[v * 3 + 1], out[v * 3 + 2] * zSign);
        }
        return true;
    }

    static float[] boneProfile(VertexArray vertices, int weightElement, int indexElement, int n, Body body, SkinningData skinnedTo) {
        int nb = body.bones.length;
        float[] profile = new float[n * nb];
        if (weightElement < 0 || indexElement < 0 || skinnedTo == null) return null;
        Map<Integer, Integer> toBody = new HashMap<>();
        for (int b = 0; b < nb; b++) {
            Integer idx = skinnedTo.boneIndices.get(body.bones[b]);
            if (idx != null) toBody.put(idx, b);
        }
        for (int v = 0; v < n; v++) {
            for (int k = 0; k < 4; k++) {
                float w = vertices.getElementFloat(v, weightElement, k);
                if (w <= 0f) continue;
                Integer b = toBody.get((int) vertices.getElementFloat(v, indexElement, k));
                if (b != null) profile[v * nb + b] += w;
            }
        }
        return profile;
    }

    static float[] follow(Body body, float[] pos, float[] bones, boolean tight) {
        int n = pos.length / 3, nb = body.bones.length;
        float[] out = pos.clone();
        int[] idx = new int[SAMPLE_K];
        float[] dist = new float[SAMPLE_K];
        int head = java.util.Arrays.asList(body.bones).indexOf("Bip01_Head");
        for (int v = 0; v < n; v++) {
            int found = body.sampleGrid.nearest(pos[v * 3], pos[v * 3 + 1], pos[v * 3 + 2], SAMPLE_K, SAMPLE_REACH, idx, dist);
            float sw = 0, dx = 0, dy = 0, dz = 0, nx = 0, ny = 0, nz = 0;
            float gl = bones == null ? 0 : norm(bones, v * nb, nb);
            for (int j = 0; j < found; j++) {
                int s = idx[j];
                float w = 1f / (dist[j] * dist[j] + 1e-6f);
                if (bones != null) w *= Math.max(0f, similarity(bones, v * nb, gl, body, s)) + WEIGHT_FLOOR;
                int o = s * 9;
                dx += w * body.samples[o + 3];
                dy += w * body.samples[o + 4];
                dz += w * body.samples[o + 5];
                nx += w * body.samples[o + 6];
                ny += w * body.samples[o + 7];
                nz += w * body.samples[o + 8];
                sw += w;
            }
            if (sw <= 0f) continue;
            dx /= sw;
            dy /= sw;
            dz /= sw;
            float nl = (float) Math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-12f;
            nx /= nl;
            ny /= nl;
            nz /= nl;
            float inward = dx * nx + dy * ny + dz * nz;
            if (inward < 0f) {
                float hold = tight ? 0f : 1f - (bones == null || head < 0 ? 0f : Math.min(1f, bones[v * nb + head]));
                dx -= nx * inward * hold;
                dy -= ny * inward * hold;
                dz -= nz * inward * hold;
            }
            out[v * 3] += dx;
            out[v * 3 + 1] += dy;
            out[v * 3 + 2] += dz;
        }
        return out;
    }

    private static float norm(float[] a, int off, int len) {
        float s = 0;
        for (int i = 0; i < len; i++) s += a[off + i] * a[off + i];
        return (float) Math.sqrt(s) + 1e-9f;
    }

    private static float similarity(float[] bones, int off, float gl, Body body, int s) {
        float dot = 0, sl = 0;
        for (int k = 0; k < 4; k++) {
            float w = body.sampleWeights[s * 4 + k];
            sl += w * w;
            dot += w * bones[off + body.sampleBones[s * 4 + k]];
        }
        return dot / (gl * ((float) Math.sqrt(sl) + 1e-9f));
    }

    static void keepClear(Body body, float[] g, int[] elements) {
        int n = g.length / 3;
        long[] edges = uniqueEdges(elements);
        float[] start = g.clone();
        float[] need = new float[n];
        float[] normal = new float[n * 3];
        float[] probe = new float[4];
        for (int pass = 0; pass < CLEARANCE_PASSES; pass++) {
            for (int v = 0; v < n; v++) {
                depth(body, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], probe);
                need[v] = probe[0];
                normal[v * 3] = probe[1];
                normal[v * 3 + 1] = probe[2];
                normal[v * 3 + 2] = probe[3];
            }
            for (long e : edges) {
                int a = (int) (e >>> 32), b = (int) e;
                float d = depth(body, (g[a * 3] + g[b * 3]) / 2, (g[a * 3 + 1] + g[b * 3 + 1]) / 2, (g[a * 3 + 2] + g[b * 3 + 2]) / 2, probe);
                need[a] = Math.max(need[a], d);
                need[b] = Math.max(need[b], d);
            }
            for (int t = 0; t + 2 < elements.length; t += 3) {
                int a = elements[t], b = elements[t + 1], c = elements[t + 2];
                float d = depth(body, (g[a * 3] + g[b * 3] + g[c * 3]) / 3, (g[a * 3 + 1] + g[b * 3 + 1] + g[c * 3 + 1]) / 3,
                    (g[a * 3 + 2] + g[b * 3 + 2] + g[c * 3 + 2]) / 3, probe);
                need[a] = Math.max(need[a], d);
                need[b] = Math.max(need[b], d);
                need[c] = Math.max(need[c], d);
            }
            boolean moved = false;
            for (int v = 0; v < n; v++) {
                float push = Math.min(need[v], STEP_CAP);
                if (push <= 1e-6f) continue;
                moved = true;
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
            if (!moved) break;
        }
    }

    private static final ThreadLocal<int[]> cloudIdx = ThreadLocal.withInitial(() -> new int[CLOUD_K]);
    private static final ThreadLocal<float[]> cloudDist = ThreadLocal.withInitial(() -> new float[CLOUD_K]);

    private static float depth(Body body, float x, float y, float z, float[] result) {
        int[] idx = cloudIdx.get();
        float[] dist = cloudDist.get();
        int found = body.cloudGrid.nearest(x, y, z, CLOUD_K, Float.MAX_VALUE, idx, dist);
        result[0] = 0;
        if (found == 0) return 0;
        float sw = 0, nx = 0, ny = 0, nz = 0;
        for (int j = 0; j < found; j++) {
            float w = 1f / (dist[j] + 1e-5f);
            int o = idx[j] * 6;
            nx += w * body.cloud[o + 3];
            ny += w * body.cloud[o + 4];
            nz += w * body.cloud[o + 5];
            sw += w;
        }
        float nl = (float) Math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-12f;
        nx /= nl;
        ny /= nl;
        nz /= nl;
        float side = 0;
        for (int j = 0; j < found; j++) {
            float w = 1f / (dist[j] + 1e-5f) / sw;
            int o = idx[j] * 6;
            side += w * ((x - body.cloud[o]) * nx + (y - body.cloud[o + 1]) * ny + (z - body.cloud[o + 2]) * nz);
        }
        float need = dist[0] < CLOUD_REACH ? Math.max(0f, CLEARANCE - side) : 0f;
        result[0] = need;
        result[1] = nx;
        result[2] = ny;
        result[3] = nz;
        return need;
    }

    private static long[] uniqueEdges(int[] elements) {
        java.util.HashSet<Long> set = new java.util.HashSet<>();
        for (int t = 0; t + 2 < elements.length; t += 3) {
            for (int k = 0; k < 3; k++) {
                int a = elements[t + k], b = elements[t + (k + 1) % 3];
                set.add(((long) Math.min(a, b) << 32) | (Math.max(a, b) & 0xffffffffL));
            }
        }
        long[] out = new long[set.size()];
        int i = 0;
        for (long e : set) out[i++] = e;
        return out;
    }

    static Body load(String bodyId) {
        Body body = bodies.get(bodyId);
        if (body != null || missing.containsKey(bodyId)) return body;
        File file = fileFor(bodyId);
        if (file == null || !file.isFile()) {
            missing.put(bodyId, true);
            return null;
        }
        try {
            body = read(file);
            bodies.put(bodyId, body);
            return body;
        } catch (IOException e) {
            System.out.println("[RVFBodyModel] could not read " + file + ": " + e);
            missing.put(bodyId, true);
            return null;
        }
    }

    private static File fileFor(String bodyId) {
        String rel = "media/RVFBodyModel/conform/" + bodyId + ".bin";
        if (dataDir != null) return new File(dataDir, bodyId + ".bin");
        String abs = zombie.ZomboidFileSystem.instance.getString(rel);
        return abs == null ? null : new File(abs);
    }

    static Body read(File file) throws IOException {
        try (DataInputStream in = new DataInputStream(new BufferedInputStream(new FileInputStream(file)))) {
            byte[] magic = new byte[4];
            in.readFully(magic);
            int version = "RVFC".equals(new String(magic)) ? in.readInt() : -1;
            if (version != 1 && version != 2) throw new IOException("not a conform file");
            Body body = new Body();
            body.bones = new String[in.readInt()];
            for (int i = 0; i < body.bones.length; i++) {
                byte[] name = new byte[in.readUnsignedShort()];
                in.readFully(name);
                body.bones[i] = new String(name);
            }
            int ns = in.readInt();
            body.samples = floats(in, ns * 9);
            body.sampleBones = new short[ns * 4];
            for (int i = 0; i < body.sampleBones.length; i++) body.sampleBones[i] = in.readShort();
            body.sampleWeights = floats(in, ns * 4);
            int nc = in.readInt();
            body.cloud = floats(in, nc * 6);
            int nbind = version >= 2 ? in.readInt() : 0;
            for (int i = 0; i < nbind; i++) {
                byte[] name = new byte[in.readUnsignedShort()];
                in.readFully(name);
                body.binds.put(new String(name), floats(in, 16));
            }
            body.sampleGrid = new PointGrid(body.samples, 9, 0.03f);
            body.cloudGrid = new PointGrid(body.cloud, 6, 0.02f);
            return body;
        }
    }

    private static float[] floats(DataInputStream in, int count) throws IOException {
        float[] out = new float[count];
        for (int i = 0; i < count; i++) out[i] = in.readFloat();
        return out;
    }
}
