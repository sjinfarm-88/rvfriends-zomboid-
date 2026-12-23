package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Pattern;

public final class Garments {
    public static final String TAG = "#rvf.";
    private static final String ON_HEAD = "^";
    public static String dataDir;
    public static volatile boolean fileHookLive;
    public static volatile Boolean forced;

    static final int SAMPLE_K = 48;
    static final float SAMPLE_REACH = 0.12f;
    static final float WEIGHT_FLOOR = 0.05f;
    static final float HANG_NEAR = 0.022f;
    static final float HANG_FAR = 0.044f;
    static final float CLOUD_CELL = 0.012f;
    static final float SAMPLE_CELL = 0.03f;
    static final float BOX_MARGIN = 0.15f;
    static final double MAX_CONDITION = 1e4;
    static final String HEAD = "Bip01_Head";
    /** Set beside the hidden parts, which use the low 16 bits, and Hair.HAIR: made for this body, so it is not fitted. */
    static final int AS_MADE = 1 << 17;
    static final float WHOLE = 0.99f;
    private static final Set<String> SHOULDERS = Set.of(HEAD, "Bip01_Neck", "Bip01_Spine1", "Bip01_L_Clavicle", "Bip01_R_Clavicle", "Bip01_L_UpperArm", "Bip01_R_UpperArm");
    private static final Pattern LEG = Pattern.compile("Bip01_R_(Thigh|Calf|Foot|Toe).*");
    private static final String TOO_SLOW = "over the time limit";
    private static final String BROKEN = "a point in the file has no valid position";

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

    /** For a piece that has a shape of its own for the head that is worn. */
    static String tagOnHead(String meshName, String body, int hidden, String head) {
        if (!usable(meshName, body)) return meshName;
        return insert(meshName, text(body, hidden, null) + ON_HEAD + head.toLowerCase(Locale.ROOT));
    }

    public static String tagStatic(String meshName, String body, String bone, int hidden) {
        if (bone == null || !usable(meshName, body)) return meshName;
        Body b = load(body);
        if (b == null || b.bindOf(bone) == null) return meshName;
        return insert(meshName, text(body, hidden, bone));
    }

    /** The same mesh with a change made while it loads, or null when this body has no data for that change. */
    static String tagChanged(String meshName, String body, Change change) {
        File file = changeFile(body, change);
        if (meshName == null || !fileHookLive || file == null || !file.isFile()) return null;
        canonical.putIfAbsent(body.toLowerCase(Locale.ROOT), body);
        return insert(meshName, TAG + body.toLowerCase(Locale.ROOT) + change.text);
    }

    /** A body that ends where a limb is replaced, with or without another change. */
    static String tagCut(String meshName, String body, Change change, String cuts) {
        if (meshName == null || !fileHookLive) return null;
        canonical.putIfAbsent(body.toLowerCase(Locale.ROOT), body);
        return insert(meshName, TAG + body.toLowerCase(Locale.ROOT) + (change == null ? "" : change.text) + cuts);
    }

    /** The mesh with nothing to see in it. */
    static String tagGone(String meshName) {
        return fileHookLive ? insert(meshName, TAG + "any" + Change.GONE.text) : meshName;
    }

    static File changeFile(String body, Change change) {
        return beside(body, change.folder);
    }

    /** A body's file in one of the other folders of our data. */
    static File beside(String body, String folder) {
        File conform = fileFor(canonical.getOrDefault(body.toLowerCase(Locale.ROOT), body));
        return conform == null ? null : new File(new File(conform.getParentFile().getParentFile(), folder), conform.getName());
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

    /** What is done to a mesh of our own while it loads. */
    enum Change {
        EARS_FOLDED("~ears", "ears"),
        HEAD_LEFT_OUT("~nohead", "heads"),
        ON_THE_NECK("~neck", "heads"),
        GONE("~gone", null);

        final String text;
        final String folder;

        Change(String text, String folder) {
            this.text = text;
            this.folder = folder;
        }
    }

    static final class Tag {
        final String body;
        final int hidden;
        final String bone;
        final Change change;
        final String cuts;
        /** Our separate head, only for a piece with a shape of its own for heads. */
        String head;

        Tag(String body, int hidden, String bone, Change change, String cuts) {
            this.body = body;
            this.hidden = hidden;
            this.bone = bone;
            this.change = change;
            this.cuts = cuts;
        }

        /** Changed as the tag says, not fitted. */
        boolean ownMesh() {
            return change != null || !cuts.equals(Cuts.NONE);
        }
    }

    static Tag parse(String path) {
        int at = path == null ? -1 : path.indexOf(TAG);
        if (at < 0) return null;
        int end = path.indexOf('|', at);
        String s = path.substring(at + TAG.length(), end < 0 ? path.length() : end);
        String bone = null, cuts = Cuts.NONE, head = null;
        int hidden = 0, c = s.indexOf(Cuts.TAG);
        if (c >= 0) {
            cuts = s.substring(c);
            s = s.substring(0, c);
        }
        int w = s.indexOf(ON_HEAD);
        if (w >= 0) {
            head = s.substring(w + 1);
            s = s.substring(0, w);
        }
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
        Change change = null;
        for (Change known : Change.values()) if (s.endsWith(known.text)) change = known;
        if (change != null) s = s.substring(0, s.length() - change.text.length());
        if (s.isEmpty()) return null;
        Tag tag = new Tag(s, hidden, bone, change, cuts);
        tag.head = head;
        return tag;
    }

    /** True for clothes that are fitted to one of our bodies while they load. */
    static boolean fits(String path) {
        Tag tag = parse(path);
        return tag != null && !tag.ownMesh() && tag.bone == null;
    }

    static final class Result {
        float[] positions;
        /** The same points on our body in the bind pose, only for a garment with bone weights of its own. */
        float[] onOurBody;
        float[] weights;
        int[] bones;
        float[][] offsets;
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
        return fitSkinned(body, hidden, raw, blendWeights, blendBones, offsets, skeleton, parents, elements, null, deadline);
    }

    /** snug: how a piece of armour is drawn in towards our body, or null. */
    static Result fitSkinned(Body body, int hidden, float[] raw, float[] blendWeights, int[] blendBones, float[][] offsets,
                             String[] skeleton, int[] parents, int[] elements, Snug snug, long deadline) {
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
        if ((hidden & AS_MADE) != 0) {
            r.onOurBody = onBody(body, raw, blend, ok, r);
            r.positions = r.onOurBody == null ? null : raw;
            return r;
        }
        if (onlyOnTheHead(body, ok, profile)) return fitHard(body.forStatics(), hidden, raw, blend, ok, profile, elements, deadline);
        float[] p = onBody(body, raw, blend, ok, r);
        if (p == null) return r;
        boolean hair = (hidden & Hair.HAIR) != 0;
        float[] g = follow(body, p, ok, profile, !hair, deadline);
        if (g == null) return Result.skip(TOO_SLOW);
        if (hair) Hair.hang(body, p, g, profile);
        for (int v = 0; v < n; v++) {
            if (!ok[v] || share[v] >= 1f) continue;
            for (int k = v * 3; k < v * 3 + 3; k++) g[k] = p[k] + share[v] * (g[k] - p[k]);
        }
        int[] first = Clearance.copiesOf(raw, ok);
        together(p, g, first);
        FingerParts.keepWhole(body, p, g, ok, profile, elements, first);
        Neighbours neighbours = Neighbours.of(body, p, ok, profile, first, deadline);
        if (neighbours == null) return Result.skip(TOO_SLOW);
        neighbours.keepShape(p, g);
        float[] kept = FingerParts.keepGloves(body, hidden, p, g, ok, profile);
        GarmentRig rig = new GarmentRig(body, direct, profile, offsets, toBody, used);
        float[] weights = blendWeights.clone();
        int[] bones = blendBones.clone();
        float[][] newOffsets = new float[ns][];
        int changed = hair ? 0 : SkinWeights.apply(body, g, direct, profile, weights, bones, rig, neighbours, kept, used, blend, newOffsets, deadline);
        if (changed < 0) return Result.skip(TOO_SLOW);
        double[] stand = rig.hang(body, ok, profile, blend);
        if ((hidden & Shoulders.UPPER_BODY) != 0) {
            Shoulders.rest(body, g, ok, share, stand);
            neighbours.keepShape(p, g);
        }
        if (!hair) StandOff.restore(body, p, g, ok, profile, share, neighbours);
        if (snug != null && !snug.draw(body, p, g, ok, profile, share, neighbours, deadline)) return Result.skip(TOO_SLOW);
        if (!Clearance.run(body, hidden, raw, p, g, ok, share, stand, elements, onFingers(body, ok, profile),
            onShoulders(body, ok, profile), neighbours, deadline)) return Result.skip(TOO_SLOW);
        if (changed > 0) {
            r.weights = weights;
            r.bones = bones;
            r.offsets = newOffsets;
        }
        r.onOurBody = g;
        r.positions = solve(raw, blend, ok, g);
        return r.positions == null ? Result.skip(BROKEN) : r;
    }

    /** Neck pieces, shoulder plates and scarves: hardly any of them lies below the chest. */
    private static boolean onShoulders(Body body, boolean[] ok, float[] profile) {
        if (mostlyHead(body, ok, profile)) return false;
        int nb = body.bones.length, points = 0;
        double there = 0;
        for (int v = 0; v < ok.length; v++) {
            if (!ok[v]) continue;
            points++;
            for (int b = 0; b < nb; b++) if (SHOULDERS.contains(body.bones[b])) there += profile[v * nb + b];
        }
        return there > 0.95 * points;
    }

    private static boolean mostlyHead(Body body, boolean[] ok, float[] profile) {
        int head = body.indexOf(HEAD), nb = body.bones.length, points = 0;
        double on = 0;
        for (int v = 0; v < ok.length; v++) if (ok[v]) { on += profile[v * nb + head]; points++; }
        return on > 0.5 * points;
    }

    private static boolean[] onFingers(Body body, boolean[] ok, float[] profile) {
        boolean[] out = new boolean[ok.length];
        for (int v = 0; v < out.length; v++) out[v] = FingerParts.onFingers(body, profile, v) > 0.25;
        return out;
    }

    /** Points that touch in the file share the mean of their moves, so a hood stays on its cloak. */
    private static void together(float[] p, float[] g, int[] first) {
        int n = first.length;
        double[] sum = new double[n * 3];
        int[] count = new int[n];
        for (int v = 0; v < n; v++) {
            count[first[v]]++;
            for (int k = 0; k < 3; k++) sum[first[v] * 3 + k] += g[v * 3 + k] - p[v * 3 + k];
        }
        for (int v = 0; v < n; v++) {
            if (count[first[v]] < 2) continue;
            for (int k = 0; k < 3; k++) g[v * 3 + k] = (float) (p[v * 3 + k] + sum[first[v] * 3 + k] / count[first[v]]);
        }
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
        return fitHard(body.forStatics(), hidden, raw, blend, ok, profile, elements, deadline);
    }

    /** Hair, beards and masks that hang on the head bone alone keep their shape and their weights, like hats. */
    private static boolean onlyOnTheHead(Body body, boolean[] ok, float[] profile) {
        int head = body.indexOf(HEAD), nb = body.bones.length;
        if (head < 0) return false;
        for (int v = 0; v < ok.length; v++) if (!ok[v] || profile[v * nb + head] < WHOLE) return false;
        return ok.length > 0;
    }

    private static Result fitHard(Body body, int hidden, float[] raw, double[] blend, boolean[] ok, float[] profile, int[] elements, long deadline) {
        Result r = new Result();
        float[] p = onBody(body, raw, blend, ok, r);
        if (p == null) return r;
        float[] g = follow(body, p, ok, profile, false, deadline);
        if (g == null || !HardItem.fit(body, hidden, raw, p, g, elements, deadline)) return Result.skip(TOO_SLOW);
        r.positions = solve(raw, blend, ok, g);
        return r.positions == null ? Result.skip(BROKEN) : r;
    }

    /** Where the garment sits on the game's body in the bind pose, or null with the reason to leave it alone in r. */
    private static float[] onBody(Body body, float[] raw, double[] blend, boolean[] ok, Result r) {
        float[] p = raw.clone();
        int inBox = 0;
        for (int v = 0; v < ok.length; v++) {
            if (!ok[v]) continue;
            Affine.apply(blend, v * 12, raw[v * 3], raw[v * 3 + 1], raw[v * 3 + 2], p, v * 3);
            if (!finite(p, v)) {
                r.skipped = BROKEN;
                return null;
            }
            r.fitted++;
            if (body.inBox(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], BOX_MARGIN)) inBox++;
        }
        if (r.fitted == 0) r.skipped = "no vertex is weighted to our body's bones";
        else if (inBox * 2 < r.fitted) r.skipped = "most of it lies away from the body (" + inBox + " of " + r.fitted + " vertices near it)";
        return r.skipped == null ? p : null;
    }

    private static boolean finite(float[] p, int v) {
        return Float.isFinite(p[v * 3]) && Float.isFinite(p[v * 3 + 1]) && Float.isFinite(p[v * 3 + 2]);
    }

    /** Back to the file's own space, or null when a point has no valid position. */
    private static float[] solve(float[] raw, double[] blend, boolean[] ok, float[] g) {
        float[] out = raw.clone();
        double[] inv = new double[12];
        for (int v = 0; v < out.length / 3; v++) {
            if (!ok[v]) continue;
            Affine.invert(blend, v * 12, inv);
            Affine.apply(inv, 0, g[v * 3], g[v * 3 + 1], g[v * 3 + 2], out, v * 3);
            if (!finite(out, v)) return null;
        }
        return out;
    }

    /** Cloth moves with the skin it lies on. Cloth that hangs well clear of the skin goes with both legs, so a skirt's halves stay together. */
    static float[] follow(Body body, float[] p, boolean[] ok, float[] profile, boolean cloth, long deadline) {
        int n = p.length / 3, nb = body.bones.length;
        double[] pooled = new double[nb];
        float[] out = p.clone();
        int[] idx = new int[SAMPLE_K];
        float[] dist = new float[SAMPLE_K];
        for (int v = 0; v < n; v++) {
            if ((v & 255) == 0 && WorkClock.now() > deadline) return null;
            if (!ok[v]) continue;
            int found = body.sampleGrid.nearest(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], SAMPLE_K, SAMPLE_REACH, idx, dist);
            if (found == 0) continue;
            double gl = 0;
            for (int b = 0; b < nb; b++) gl += profile[v * nb + b] * profile[v * nb + b];
            gl = Math.sqrt(gl) + 1e-9;
            double hanging = cloth ? Math.min(1.0, (dist[0] - HANG_NEAR) / (HANG_FAR - HANG_NEAR)) : 0, pl = 0;
            if (hanging > 0) {
                Arrays.fill(pooled, 0);
                for (int b = 0; b < nb; b++) pooled[body.eitherLeg[b]] += profile[v * nb + b];
                for (int b = 0; b < nb; b++) pl += pooled[b] * pooled[b];
                pl = Math.sqrt(pl) + 1e-9;
            }
            double sw = 0, dx = 0, dy = 0, dz = 0;
            for (int j = 0; j < found; j++) {
                int s = idx[j];
                double d = dist[j];
                double w = 1.0 / (d * d + 1e-6);
                double dot = 0;
                for (int k = 0; k < 4; k++) dot += body.sampleWeights[s * 4 + k] * profile[v * nb + (body.sampleBones[s * 4 + k] & 0xff)];
                double sim = dot / (gl * (body.sampleWeightLength[s] + 1e-9));
                if (hanging > 0) {
                    double both = 0;
                    for (int k = 0; k < 4; k++) both += body.sampleWeights[s * 4 + k] * pooled[body.eitherLeg[body.sampleBones[s * 4 + k] & 0xff]];
                    sim = (1 - hanging) * sim + hanging * both / (pl * (body.samplePooledLength[s] + 1e-9));
                }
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

    static final class Body {
        final String id;
        final String[] bones;
        final Map<String, Integer> boneIndex = new HashMap<>();
        final float[] samples;
        final byte[] sampleBones;
        final float[] sampleWeights;
        final float[] sampleWeightLength;
        final float[] samplePooledLength;
        /** Each bone's own number; a right leg bone has its left twin's. */
        final int[] eitherLeg;
        final byte[] targetBones;
        final float[] targetWeights;
        final float[] cloud;
        final short[] cloudBits;
        final byte[] cloudBones;
        final float[] cloudWeights;
        final float[][] binds;
        final float[] gameSkin;
        final double[][] stand;
        final PointGrid sampleGrid;
        final PointGrid cloudGrid;
        final float[] box = new float[6];
        private volatile Body forStatics;
        private float[] standing;
        private PointGrid standingGrid;
        private float[] gameStanding;
        private PointGrid gameStandingGrid;

        Body(String id, String[] bones, float[] samples, byte[] sampleBones, float[] sampleWeights, byte[] targetBones,
             float[] targetWeights, float[] cloud, short[] cloudBits, byte[] cloudBones, float[] cloudWeights, float[][] binds,
             float[] gameSkin, double[][] stand, PointGrid sampleGrid) {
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
            this.gameSkin = gameSkin;
            this.stand = stand;
            int ns = samples.length / 6;
            eitherLeg = new int[bones.length];
            for (int b = 0; b < bones.length; b++) {
                int twin = LEG.matcher(bones[b]).matches() ? indexOf(bones[b].replace("_R_", "_L_")) : -1;
                eitherLeg[b] = twin < 0 ? b : twin;
            }
            sampleWeightLength = new float[ns];
            samplePooledLength = new float[ns];
            for (int s = 0; s < ns; s++) {
                double l = 0, both = 0;
                for (int k = 0; k < 4; k++) {
                    float w = sampleWeights[s * 4 + k];
                    l += w * w;
                    for (int j = 0; j < 4; j++) {
                        if (eitherLeg[sampleBones[s * 4 + k] & 0xff] == eitherLeg[sampleBones[s * 4 + j] & 0xff]) both += w * sampleWeights[s * 4 + j];
                    }
                }
                sampleWeightLength[s] = (float) Math.sqrt(l);
                samplePooledLength[s] = (float) Math.sqrt(both);
            }
            this.sampleGrid = sampleGrid != null ? sampleGrid : new PointGrid(samples, 6, SAMPLE_CELL);
            this.cloudGrid = new PointGrid(cloud, 6, CLOUD_CELL);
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

        float[] bindOf(String bone) {
            int i = indexOf(bone);
            return i < 0 ? null : binds[i];
        }

        boolean inBox(float x, float y, float z, float margin) {
            return x >= box[0] - margin && y >= box[1] - margin && z >= box[2] - margin
                && x <= box[3] + margin && y <= box[4] + margin && z <= box[5] + margin;
        }

        /** Our skin points and normals in the standing pose. */
        synchronized float[] standing() {
            if (standing == null) standing = moved(cloud, stand, cloudBones, cloudWeights);
            return standing;
        }

        /** The same for the game's own skin. */
        synchronized float[] gameStanding() {
            if (gameStanding == null) gameStanding = moved(gameSkin, stand, sampleBones, sampleWeights);
            return gameStanding;
        }

        synchronized PointGrid gameStandingGrid() {
            if (gameStandingGrid == null) gameStandingGrid = new PointGrid(gameStanding(), 6, SAMPLE_CELL);
            return gameStandingGrid;
        }

        synchronized PointGrid standingGrid() {
            if (standingGrid == null) standingGrid = new PointGrid(standing(), 6, CLOUD_CELL);
            return standingGrid;
        }

        private float[] moved(float[] from, double[][] perBone, byte[] skinBones, float[] skinWeights) {
            float[] out = from.clone();
            double[] m = new double[12], inv = new double[12];
            for (int c = 0; c < from.length / 6; c++) {
                Affine.blend(perBone, skinBones, skinWeights, c * 4, m);
                Affine.apply(m, 0, from[c * 6], from[c * 6 + 1], from[c * 6 + 2], out, c * 6);
                Affine.invert(m, 0, inv);
                double[] n = new double[3];
                for (int k = 0; k < 3; k++) for (int r = 0; r < 3; r++) n[k] += inv[r * 4 + k] * from[c * 6 + 3 + r];
                double len = Math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]) + 1e-12;
                for (int k = 0; k < 3; k++) out[c * 6 + 3 + k] = (float) (n[k] / len);
            }
            return out;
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
            float[] c2 = moved(cloud, scale, cloudBones, cloudWeights);
            return new Body(id, bones, s2, sampleBones, sampleWeights, targetBones, targetWeights, c2, cloudBits, cloudBones, cloudWeights,
                binds, gameSkin, stand, sampleGrid);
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
        if (!"RVFC".equals(new String(magic, StandardCharsets.US_ASCII)) || in.getInt() != 4) {
            throw new IOException("not a version 4 fitting file");
        }
        String[] bones = new String[in.getInt()];
        for (int i = 0; i < bones.length; i++) bones[i] = string(in);
        double[][] stand = new double[bones.length][12];
        for (double[] m : stand) for (int e = 0; e < 12; e++) m[e] = in.getFloat();
        int ns = in.getInt();
        float[] samples = floats(in, ns * 6);
        float[] normals = floats(in, ns * 3);
        float[] gameSkin = new float[ns * 6];
        for (int i = 0; i < ns; i++) {
            System.arraycopy(samples, i * 6, gameSkin, i * 6, 3);
            System.arraycopy(normals, i * 3, gameSkin, i * 6 + 3, 3);
        }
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
            binds, gameSkin, stand, null);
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
