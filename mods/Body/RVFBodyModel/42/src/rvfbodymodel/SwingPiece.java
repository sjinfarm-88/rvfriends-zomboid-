package rvfbodymodel;

import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.model.SkinningData;

/** One loaded mesh with bones of its own for the part that swings. The mesh's bone names lead back to it. */
final class SwingPiece {
    /** The most bones the game's shaders hold for one mesh. */
    static final int MOST_BONES = 60;

    private static final String FIRST = "RVFSwing", MORE = "RVFSwing_";
    private static final Map<Integer, SwingPiece> byNumber = new ConcurrentHashMap<>();
    private static final AtomicInteger last = new AtomicInteger();

    final int number = last.incrementAndGet();
    final Swing.Rig rig;
    final Swing.Limb[] limbs;
    final SwingKind kind;
    final int newBones;
    final Trunk trunk;
    private final BackSheet skin;
    final String[] bodyBones;
    final float[][] fromBind;
    /** From the mesh file's own space to the bind pose. */
    final double[] toBind;

    private SwingPiece(Garments.Body body, SwingKind kind, SwingRig laid, double[] toBind) {
        this.kind = kind;
        this.toBind = toBind;
        rig = laid.rig;
        limbs = SwingLimbs.of(body, kind, laid.folds());
        if (kind.cut == SwingKind.Cut.HAIR) SwingLimbs.asCombed(limbs, rig.rest);
        if (kind.cut == SwingKind.Cut.CLOAK) SwingLimbs.asSewn(limbs, rig.rest);
        newBones = laid.newBones();
        trunk = new Trunk(body);
        skin = BackSheet.skin(body);
        boolean[] needed = new boolean[body.bones.length];
        for (Swing.Limb l : limbs) needed[l.boneA] = needed[l.boneB] = true;
        for (int b : rig.carriers) needed[b] = true;
        bodyBones = new String[body.bones.length];
        fromBind = new float[body.bones.length][];
        Map<String, Float> girth = Girth.forBody(body.id);
        for (int b = 0; b < needed.length; b++) {
            if (!needed[b]) continue;
            fromBind[b] = fromBind(body.binds[b], girth == null ? 1 : girth.getOrDefault(body.bones[b], 1f));
            bodyBones[b] = body.bones[b];
        }
        if (girth == null) return;
        for (Swing.Limb l : limbs) {
            float wide = girth.getOrDefault(body.bones[l.boneA], 1f);
            l.ra *= wide;
            l.rb *= girth.getOrDefault(body.bones[l.boneB], 1f);
            if (l.sewn != null) for (int i = 0; i < l.sewn.length; i++) l.sewn[i] *= wide;
        }
        rig.worn = worn(body);
    }

    /** Out of the bind pose into the bone's own space, widened as Girth does. */
    private static float[] fromBind(float[] bindPose, float wide) {
        double[] bind = new double[12], back = new double[12];
        for (int e = 0; e < 12; e++) bind[e] = bindPose[e];
        Affine.invert(bind, 0, back);
        float[] out = new float[12];
        for (int e = 0; e < 12; e++) out[e] = (float) (e < 4 ? back[e] : back[e] * wide);
        return out;
    }

    private double[] worn(Garments.Body body) {
        double[] out = new double[rig.rest.length], m = new double[12];
        float[] part = new float[12];
        for (int i = 0; i < rig.carriers.length; i++) {
            if (rig.shares[i] <= 0) continue;
            int b = rig.carriers[i], p = i / 4 * 3;
            Affine.multiply(body.binds[b], whole(fromBind[b]), m);
            for (int e = 0; e < 12; e++) part[e] = (float) m[e];
            Swing.apply(part, 0, rig.rest[p], rig.rest[p + 1], rig.rest[p + 2], rig.shares[i], out, p);
        }
        return out;
    }

    /** For hair, what keeps it outside of the clothes; null for a cloak. */
    HairBed bed() {
        return kind.cut == SwingKind.Cut.CLOAK ? null : new HairBed(trunk, kind.cut == SwingKind.Cut.HAIR ? skin : null, rig);
    }

    private static float[] whole(float[] m) {
        float[] out = java.util.Arrays.copyOf(m, 16);
        out[15] = 1;
        return out;
    }

    static final class Mesh {
        SwingPiece piece;
        float[] positions;
        float[] weights;
        int[] bones;
        String left;
    }

    /** Lets the loose part of a fitted mesh swing. g holds its points on our body in the bind pose, offsets lead from the file's space to each mesh bone. */
    static Mesh hang(Garments.Body body, SwingKind kind, String[] names, float[][] offsets, float[] raw, float[] g, float[] weights, int[] bones) {
        Mesh out = new Mesh();
        int count = names.length;
        int[] toBody = new int[count];
        double[][] toBind = new double[count][];
        boolean[] back = new boolean[count];
        for (int s = 0; s < count; s++) {
            int b = toBody[s] = names[s] == null ? -1 : body.indexOf(names[s]);
            if (b < 0 || body.binds[b] == null || offsets[s] == null) continue;
            Affine.multiply(body.binds[b], offsets[s], toBind[s] = new double[12]);
            back[s] = kind.cut.hangsOn.contains(body.bones[b]);
        }
        SwingRig laid = SwingRig.sheet(g, bones, weights, back, kind);
        out.left = laid.moved == 0 ? "nothing of it hangs free" : count + laid.newBones() > MOST_BONES ? "it has " + count + " bones already" : null;
        if (out.left != null) return out;
        Swing.Rig rig = laid.rig;
        double[] home = toBind[rig.carriers[0]];
        int any = toBody[rig.carriers[0]];
        for (int i = 0; i < rig.carriers.length; i++) rig.carriers[i] = rig.shares[i] > 0 ? toBody[rig.carriers[i]] : any;
        for (int i = 0; i < rig.reach.length; i++) rig.reach[i] *= kind.cut.reach;
        out.positions = raw.clone();
        out.weights = weights.clone();
        out.bones = bones.clone();
        double[] blend = new double[12], inv = new double[12];
        for (int v = 0; v < laid.swings.length; v++) {
            if (!laid.swings[v] || !blend(laid, v, toBind, home, blend)) continue;
            Affine.invert(blend, 0, inv);
            Affine.apply(inv, 0, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], out.positions, v * 3);
            for (int k = v * 4; k < v * 4 + 4; k++) {
                out.bones[k] = Math.max(0, laid.bones[k]);
                out.weights[k] = laid.shares[k];
            }
        }
        out.piece = new SwingPiece(body, kind, laid, home);
        return out;
    }

    private static boolean blend(SwingRig laid, int v, double[][] toBind, double[] home, double[] out) {
        java.util.Arrays.fill(out, 0);
        for (int k = v * 4; k < v * 4 + 4; k++) {
            if (laid.shares[k] <= 0) continue;
            int b = laid.bones[k];
            double[] m = b >= toBind.length ? home : b < 0 ? null : toBind[b];
            if (m == null) return false;
            for (int e = 0; e < 12; e++) out[e] += laid.shares[k] * m[e];
        }
        return Affine.wellConditioned(out, 0, 1e3);
    }

    void nameBones(Map<? super String, ? super Integer> names, int first) {
        for (int k = 0; k < newBones; k++) names.put(k == 0 ? FIRST : MORE + number + "_" + k, first + k);
        byNumber.put(number, this);
    }

    static boolean none() {
        return byNumber.isEmpty();
    }

    static int firstBone(SkinningData mesh) {
        HashMap<String, Integer> names = mesh.boneIndices;
        Integer first = names == null ? null : names.get(FIRST);
        return first == null ? -1 : first;
    }

    static SwingPiece of(SkinningData mesh) {
        for (String name : mesh.boneIndices.keySet()) {
            if (name.startsWith(MORE)) return byNumber.get(Integer.parseInt(name.substring(MORE.length(), name.indexOf('_', MORE.length()))));
        }
        return null;
    }

    /** Writes a swung place of new bone k into the game's matrix, taller or smaller with the wearer. */
    void write(float[] swung, int k, double height, Matrix4f out) {
        double[] m = new double[12];
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 4; c++) {
                double sum = c == 3 ? swung[k * 12 + r * 4 + 3] : 0;
                for (int e = 0; e < 3; e++) sum += swung[k * 12 + r * 4 + e] * toBind[e * 4 + c];
                m[r * 4 + c] = sum * height;
            }
        }
        out.m00 = (float) m[0];
        out.m01 = (float) m[1];
        out.m02 = (float) m[2];
        out.m03 = (float) m[3];
        out.m10 = (float) m[4];
        out.m11 = (float) m[5];
        out.m12 = (float) m[6];
        out.m13 = (float) m[7];
        out.m20 = (float) m[8];
        out.m21 = (float) m[9];
        out.m22 = (float) m[10];
        out.m23 = (float) m[11];
        out.m30 = out.m31 = out.m32 = 0;
        out.m33 = 1;
    }
}
