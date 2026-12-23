package rvfbodymodel;

import java.lang.reflect.Field;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexArray;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexType;

public final class GarmentLoad {
    public static final long BUDGET_NANOS = 6_000_000_000L;
    static final AtomicInteger fitted = new AtomicInteger();
    static final AtomicInteger skipped = new AtomicInteger();
    static final AtomicInteger failed = new AtomicInteger();

    private static Field meshField;
    private static Field skeletonField;
    private static Field skinnedMeshField;
    private static Field staticMeshesField;
    private static Field boneIndicesField;
    private static Field parentsField;
    private static Field offsetsField;
    private static Field bindPoseField;
    private static Field unbindPoseField;
    private static Field verticesField;
    private static Field elementsField;
    private static Field staticVerticesField;
    private static Field staticElementsField;
    private static Field staticTransformField;
    private static Field staticMinField;
    private static Field staticMaxField;
    private static volatile boolean broken;

    private GarmentLoad() {
    }

    public static void loaded(Object task, Object scene) {
        if (broken || task == null || scene == null) return;
        String path;
        try {
            path = pathOf(task);
        } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
            off(e);
            return;
        }
        Garments.Tag tag = path == null ? null : Garments.parse(path);
        if (tag == null) return;
        long start = WorkClock.now();
        try {
            if (tag.change == Garments.Change.GONE) {
                sceneFields(scene);
                Arrays.fill((int[]) elementsField.get(skinnedMeshField.get(scene)), 0);
                return;
            }
            Garments.Body body = Garments.load(tag.body);
            if (body == null) return;
            if (tag.change != null) {
                System.out.println("[RVFBodyModel] " + changed(scene, body, tag) + ": " + Garments.untag(path) + " for " + tag.body);
                return;
            }
            long deadline = start + BUDGET_NANOS;
            Garments.Result r = tag.bone == null ? skinned(scene, path, body, tag, deadline) : statik(scene, body, tag, deadline);
            long ms = (WorkClock.now() - start) / 1_000_000;
            if (r.positions != null) {
                fitted.incrementAndGet();
                System.out.println("[RVFBodyModel] fitted " + Garments.untag(path) + " to " + tag.body + " (" + r.fitted + " vertices, " + ms + " ms)");
            } else {
                skipped.incrementAndGet();
                System.out.println("[RVFBodyModel] left " + Garments.untag(path) + " as it is: " + r.skipped + " (" + ms + " ms)");
            }
        } catch (ReflectiveOperationException e) {
            off(e);
        } catch (RuntimeException | LinkageError e) {
            failed.incrementAndGet();
            System.out.println("[RVFBodyModel] could not fit " + Garments.untag(path) + ", left as it is: " + e);
        }
    }

    private static void off(Throwable e) {
        broken = true;
        System.out.println("[RVFBodyModel] clothes fitting off for this session, the game's mesh loader has changed: " + e);
    }

    private static String pathOf(Object task) throws ReflectiveOperationException {
        if (meshField == null) meshField = open(task.getClass(), "mesh");
        ModelMesh mesh = (ModelMesh) meshField.get(task);
        return mesh == null || mesh.getPath() == null ? null : mesh.getPath().getPath();
    }

    private static synchronized void sceneFields(Object scene) throws ReflectiveOperationException {
        if (staticMaxField != null) return;
        Class<?> type = scene.getClass();
        skeletonField = open(type, "skeleton");
        skinnedMeshField = open(type, "skinnedMesh");
        staticMeshesField = open(type, "staticMeshes");
        boneIndicesField = open(skeletonField.getType(), "boneIndices");
        parentsField = open(skeletonField.getType(), "skeletonHierarchy");
        offsetsField = open(skeletonField.getType(), "skinOffsetMatrices");
        bindPoseField = open(skeletonField.getType(), "bindPose");
        unbindPoseField = open(skeletonField.getType(), "invBindPose");
        verticesField = open(skinnedMeshField.getType(), "vertices");
        elementsField = open(skinnedMeshField.getType(), "elements");
        Class<?> staticType = Class.forName(type.getPackageName() + ".ImportedStaticMesh", false, type.getClassLoader());
        staticVerticesField = open(staticType, "verticesUnskinned");
        staticElementsField = open(staticType, "elements");
        staticTransformField = open(staticType, "transform");
        staticMinField = open(staticType, "minXyz");
        staticMaxField = open(staticType, "maxXyz");
    }

    private static Field open(Class<?> type, String name) throws NoSuchFieldException {
        Field f = type.getDeclaredField(name);
        f.setAccessible(true);
        return f;
    }

    /** Makes the change the tag asks for and says what was done. */
    private static String changed(Object scene, Garments.Body body, Garments.Tag tag) throws ReflectiveOperationException {
        sceneFields(scene);
        Map<?, ?> boneIndices = (Map<?, ?>) boneIndicesField.get(skeletonField.get(scene));
        List<?> offsetList = (List<?>) offsetsField.get(skeletonField.get(scene));
        VertexArray va = (VertexArray) verticesField.get(skinnedMeshField.get(scene));
        int[] elements = (int[]) elementsField.get(skinnedMeshField.get(scene));
        int pos = va.format.indexOf(VertexType.VertexArray), normal = va.format.indexOf(VertexType.NormalArray);
        float[] bind = body.bindOf(Garments.HEAD);
        if (pos < 0 || normal < 0 || bind == null || !(boneIndices.get(Garments.HEAD) instanceof Integer head)) {
            throw new IllegalStateException("no head in the file");
        }
        float[] offset = rows((Matrix4f) offsetList.get(head));
        java.io.File data = Garments.changeFile(tag.body, tag.change);
        try {
            float[] raw = read(va, pos);
            if (tag.change == Garments.Change.EARS_FOLDED) {
                int moved = ElfEars.fold(ElfEars.read(data), bind, offset, raw);
                write(va, pos, raw);
                return "folded the ears away, " + moved + " vertices";
            }
            double[] toBind = new double[12], toRaw = new double[12];
            Affine.multiply(bind, offset, toBind);
            Affine.invert(toBind, 0, toRaw);
            Heads.Neck neck = Heads.read(data);
            float[] p = new float[raw.length];
            for (int i = 0; i < p.length; i += 3) Affine.apply(toBind, 0, raw[i], raw[i + 1], raw[i + 2], p, i);
            if (tag.change == Garments.Change.HEAD_LEFT_OUT) return "left the body's own head out, " + Heads.leaveOut(neck, p, elements) + " triangles";
            float[] n = turned(toBind, read(va, normal)), was = p.clone();
            if (tag.change == Garments.Change.ON_THE_NECK_WITH_OWN_HAIR) Heads.realSkull(p, n, elements);
            int moved = Heads.toNeck(neck, p, n, elements), open = Heads.openJoins(neck, p);
            if (open > 0) System.out.println("[RVFBodyModel] could not close the neck between " + tag.body + " and this head at " + open + " points");
            for (int i = 0; i < p.length; i += 3) {
                if (p[i] != was[i] || p[i + 1] != was[i + 1] || p[i + 2] != was[i + 2]) Affine.apply(toRaw, 0, p[i], p[i + 1], p[i + 2], raw, i);
            }
            write(va, pos, raw);
            write(va, normal, turned(toRaw, n));
            return "brought the head to the neck, " + moved + " vertices";
        } catch (java.io.IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
    }

    private static float[] read(VertexArray va, int element) {
        float[] out = new float[va.numVertices * 3];
        for (int v = 0; v < va.numVertices; v++) for (int k = 0; k < 3; k++) out[v * 3 + k] = va.getElementFloat(v, element, k);
        return out;
    }

    /** Directions through the turning part of m, each brought back to length 1. */
    private static float[] turned(double[] m, float[] n) {
        double[] turn = m.clone();
        turn[3] = turn[7] = turn[11] = 0;
        float[] out = new float[n.length];
        for (int i = 0; i < n.length; i += 3) {
            Affine.apply(turn, 0, n[i], n[i + 1], n[i + 2], out, i);
            float length = (float) Math.sqrt(out[i] * out[i] + out[i + 1] * out[i + 1] + out[i + 2] * out[i + 2]) + 1e-12f;
            for (int k = i; k < i + 3; k++) out[k] /= length;
        }
        return out;
    }

    private static Garments.Result skinned(Object scene, String path, Garments.Body body, Garments.Tag tag, long deadline) throws ReflectiveOperationException {
        sceneFields(scene);
        Object skeleton = skeletonField.get(scene);
        Object mesh = skinnedMeshField.get(scene);
        if (skeleton == null || mesh == null) return Garments.Result.skip("no skinned mesh in the file");
        Map<?, ?> boneIndices = (Map<?, ?>) boneIndicesField.get(skeleton);
        List<?> offsetList = (List<?>) offsetsField.get(skeleton);
        VertexArray va = (VertexArray) verticesField.get(mesh);
        int[] elements = (int[]) elementsField.get(mesh);
        if (va == null || elements == null || offsetList == null || boneIndices == null) return Garments.Result.skip("empty mesh");
        int pos = va.format.indexOf(VertexType.VertexArray);
        int bw = va.format.indexOf(VertexType.BlendWeightArray);
        int bi = va.format.indexOf(VertexType.BlendIndexArray);
        if (pos < 0 || bw < 0 || bi < 0) return Garments.Result.skip("no bone weights");
        String[] names = new String[offsetList.size()];
        for (Map.Entry<?, ?> e : boneIndices.entrySet()) {
            if (e.getKey() instanceof String name && e.getValue() instanceof Integer i && i >= 0 && i < names.length) names[i] = name;
        }
        float[][] offsets = new float[names.length][];
        for (int i = 0; i < names.length; i++) {
            if (offsetList.get(i) instanceof Matrix4f m) offsets[i] = rows(m);
        }
        int[] parents = new int[names.length];
        Arrays.fill(parents, -1);
        List<?> hierarchy = (List<?>) parentsField.get(skeleton);
        for (int i = 0; hierarchy != null && i < Math.min(hierarchy.size(), parents.length); i++) {
            if (hierarchy.get(i) instanceof Integer p) parents[i] = p;
        }
        int n = va.numVertices;
        float[] raw = new float[n * 3];
        float[] weights = new float[n * 4];
        int[] bones = new int[n * 4];
        for (int v = 0; v < n; v++) {
            for (int k = 0; k < 3; k++) raw[v * 3 + k] = va.getElementFloat(v, pos, k);
            for (int k = 0; k < 4; k++) {
                weights[v * 4 + k] = va.getElementFloat(v, bw, k);
                bones[v * 4 + k] = (int) va.getElementFloat(v, bi, k);
            }
        }
        Garments.Result r = Garments.fitSkinned(body, tag.hidden, raw, weights, bones, offsets, names, parents, elements, Snug.of(path, tag.body), deadline);
        if (r.positions == null) return r;
        write(va, pos, r.positions);
        if (r.weights != null) {
            weights = r.weights;
            bones = r.bones;
            share(va, bw, bi, weights, bones);
            @SuppressWarnings("unchecked") List<Object> writable = (List<Object>) offsetList;
            for (int i = 0; i < r.offsets.length; i++) {
                if (r.offsets[i] == null) continue;
                writable.set(i, matrix(r.offsets[i]));
                offsets[i] = r.offsets[i];
            }
        }
        SwingKind kind = r.onOurBody == null ? null : SwingKind.of(path, tag.body);
        boolean swings = false;
        if (kind != null) {
            String did;
            try {
                SwingPiece.Mesh hung = SwingPiece.hang(body, kind, names, offsets, r.positions, r.onOurBody, weights, bones);
                swings = hung.left == null;
                did = swings ? letSwing(skeleton, va, new int[] {pos, bw, bi}, hung) : "does not swing, " + hung.left;
            } catch (RuntimeException e) {
                swings = false;
                did = "does not swing: " + e;
            }
            System.out.println("[RVFBodyModel] " + Garments.untag(path) + " on " + tag.body + " " + did);
        }
        if (r.onOurBody != null && (kind == null || kind.cut == SwingKind.Cut.CLOAK)) {
            BackSheet.remember(offsetList.get(0), BackSheet.worn(body, r.onOurBody, elements, weights, bones, names, swings ? kind.pin - kind.cut.fade / 2 : 0));
        }
        if (r.onOurBody != null) SkirtPanels.remember(path, tag.body, swings ? null : r.onOurBody, elements);
        return r;
    }

    private static void share(VertexArray va, int bw, int bi, float[] weights, int[] bones) {
        for (int v = 0; v < va.numVertices; v++) {
            int o = v * 4;
            va.setElement(v, bw, weights[o], weights[o + 1], weights[o + 2], weights[o + 3]);
            va.setElement(v, bi, bones[o], bones[o + 1], bones[o + 2], bones[o + 3]);
        }
    }

    /** Adds the swinging bones to the mesh's own skeleton; the game sizes the mesh's bone list by it. */
    @SuppressWarnings("unchecked")
    private static String letSwing(Object skeleton, VertexArray va, int[] elements, SwingPiece.Mesh hung) throws ReflectiveOperationException {
        List<Object> parents = (List<Object>) parentsField.get(skeleton);
        List<Object> offsets = (List<Object>) offsetsField.get(skeleton), binds = (List<Object>) bindPoseField.get(skeleton), unbinds = (List<Object>) unbindPoseField.get(skeleton);
        int first = offsets.size();
        if (parents.size() != first || binds.size() != first || unbinds.size() != first) throw new IllegalStateException("bone lists of different lengths");
        for (int k = 0; k < hung.piece.newBones; k++) {
            parents.add(0);
            for (List<Object> list : List.of(offsets, binds, unbinds)) list.add(new Matrix4f());
        }
        hung.piece.nameBones((Map<Object, Object>) boneIndicesField.get(skeleton), first);
        write(va, elements[0], hung.positions);
        share(va, elements[1], elements[2], hung.weights, hung.bones);
        return "swings on " + hung.piece.newBones + " bones of its own, " + (first + hung.piece.newBones) + " in all";
    }

    private static Garments.Result statik(Object scene, Garments.Body body, Garments.Tag tag, long deadline) throws ReflectiveOperationException {
        sceneFields(scene);
        List<?> list = (List<?>) staticMeshesField.get(scene);
        if (list == null || list.isEmpty()) return Garments.Result.skip("no static mesh in the file");
        Object mesh = list.get(0);
        VertexArray va = (VertexArray) staticVerticesField.get(mesh);
        int[] elements = (int[]) staticElementsField.get(mesh);
        if (va == null || elements == null) return Garments.Result.skip("empty mesh");
        int pos = va.format.indexOf(VertexType.VertexArray);
        if (pos < 0) return Garments.Result.skip("no positions");
        Matrix4f transform = (Matrix4f) staticTransformField.get(mesh);
        int n = va.numVertices;
        float[] raw = new float[n * 3];
        for (int v = 0; v < n; v++) for (int k = 0; k < 3; k++) raw[v * 3 + k] = va.getElementFloat(v, pos, k);
        Garments.Result r = Garments.fitStatic(body, tag.bone, tag.hidden, raw, transform == null ? null : rows(transform), elements, deadline);
        if (r.positions == null || n == 0) return r;
        write(va, pos, r.positions);
        float[] lo = {Float.MAX_VALUE, Float.MAX_VALUE, Float.MAX_VALUE}, hi = {-Float.MAX_VALUE, -Float.MAX_VALUE, -Float.MAX_VALUE};
        for (int v = 0; v < n; v++) {
            for (int k = 0; k < 3; k++) {
                lo[k] = Math.min(lo[k], r.positions[v * 3 + k]);
                hi[k] = Math.max(hi[k], r.positions[v * 3 + k]);
            }
        }
        ((org.joml.Vector3f) staticMinField.get(mesh)).set(lo[0], lo[1], lo[2]);
        ((org.joml.Vector3f) staticMaxField.get(mesh)).set(hi[0], hi[1], hi[2]);
        return r;
    }

    private static void write(VertexArray va, int pos, float[] p) {
        for (int v = 0; v < va.numVertices; v++) va.setElement(v, pos, p[v * 3], p[v * 3 + 1], p[v * 3 + 2]);
    }

    private static Matrix4f matrix(float[] r) {
        Matrix4f m = new Matrix4f();
        m.m00 = r[0];
        m.m01 = r[1];
        m.m02 = r[2];
        m.m03 = r[3];
        m.m10 = r[4];
        m.m11 = r[5];
        m.m12 = r[6];
        m.m13 = r[7];
        m.m20 = r[8];
        m.m21 = r[9];
        m.m22 = r[10];
        m.m23 = r[11];
        m.m30 = r[12];
        m.m31 = r[13];
        m.m32 = r[14];
        m.m33 = r[15];
        return m;
    }

    static float[] rows(Matrix4f m) {
        return new float[]{m.m00, m.m01, m.m02, m.m03, m.m10, m.m11, m.m12, m.m13, m.m20, m.m21, m.m22, m.m23, m.m30, m.m31, m.m32, m.m33};
    }
}
