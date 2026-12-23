package rvfbodymodel;

import java.lang.ref.WeakReference;
import java.util.Collections;
import java.util.IdentityHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.WeakHashMap;
import org.lwjgl.util.vector.Matrix4f;
import zombie.GameTime;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.SkinningData;
import zombie.iso.IsoGridSquare;
import zombie.iso.weather.ClimateManager;
import zombie.vehicles.BaseVehicle;

/** Moves the swinging bones of everybody's cloaks and hair, once a frame, when the game asks for a mesh's bones. */
public final class Swinging {
    /** How lively cloth is. Off: it hangs from its bones as if it were stiff. Heavier cloth falls back sooner after a heel has kicked it up. */
    enum Liveliness {
        OFF(0, 0, 0, 0, 0, 1),
        CALM(0.35, 0.65, 0.85, 1.6, 0.5, 2.5),
        NATURAL(0.65, 0.35, 0.65, 0.6, 1, 1.5),
        LIVELY(1.1, 0.1, 0.4, 0.25, 1.5, 1);

        final double air, carried, turned, damping, wind, weight;

        Liveliness(double air, double carried, double turned, double damping, double wind, double weight) {
            this.air = air;
            this.carried = carried;
            this.turned = turned;
            this.damping = damping;
            this.wind = wind;
            this.weight = weight;
        }

        /** A tail of hair is thin and heavy: hardly any air, and it settles sooner. A plait is rope: the air of a run barely lifts it. */
        void set(Swing.Feel feel, SwingKind.Cut cut) {
            boolean tail = cut.isTail(), plait = cut == SwingKind.Cut.PLAIT, hair = cut == SwingKind.Cut.HAIR;
            feel.air = tail ? air * 0.11 : hair ? air * 0.3 : air;
            feel.carried = tail ? carried * 0.86 : carried;
            feel.turned = tail ? turned * 0.62 : turned;
            feel.damping = plait ? damping * 0.6 : tail ? damping * 2.5 : hair ? damping * 0.5 : damping;
            feel.inner = hair ? damping * 10 : plait ? damping * 2 : 0;
            feel.weight = tail || hair ? 1 : weight;
            feel.fold = cut.fold;
            feel.bundle = cut.bundle;
            feel.spread = tail ? 1 : 0.96;
        }
    }

    private static final long SAME_FRAME_NANOS = 4_000_000L, TAKEN_OFF_NANOS = 300_000_000L;
    private static final double TILE = 1.5, STOREY = 2.4494896, WIND_AT_THE_BODY = 0.35, STRONGEST_WIND = 6;

    private static final Map<AnimationPlayer, Wearer> wearers = Collections.synchronizedMap(new WeakHashMap<>());
    private static final Map<SkinningData, SwingPiece> pieces = Collections.synchronizedMap(new WeakHashMap<>());
    private static volatile Liveliness liveliness = Liveliness.CALM;
    private static volatile boolean broken;

    private Swinging() {
    }

    /** off, calm, natural or lively; anything else changes nothing. Says what is set now. */
    public static String choose(String word) {
        for (Liveliness l : Liveliness.values()) if (l.name().equalsIgnoreCase(word)) liveliness = l;
        return liveliness.name().toLowerCase(Locale.ROOT);
    }

    public static void note(AnimationPlayer skeleton, IsoGameCharacter chr) {
        if (SwingPiece.none() || skeleton == null || chr == null) return;
        Wearer w = wearers.get(skeleton);
        if (w != null && w.chr.get() != chr) w.chr = new WeakReference<>(chr);
    }

    public static void forget(AnimationPlayer skeleton) {
        if (!SwingPiece.none() && skeleton != null) wearers.remove(skeleton);
    }

    public static void pose(AnimationPlayer skeleton, SkinningData mesh, Matrix4f[] bones) {
        if (broken || SwingPiece.none() || mesh == null || bones == null) return;
        int first = SwingPiece.firstBone(mesh);
        try {
            BackSheet sheet = BackSheet.of(mesh);
            Wearer already = sheet == null ? null : wearers.get(skeleton);
            if (already != null) already.wears(sheet);
            if (first < 0) return;
            SwingPiece piece = pieces.computeIfAbsent(mesh, SwingPiece::of);
            if (piece == null || first + piece.newBones > bones.length) return;
            Wearer w = wearers.computeIfAbsent(skeleton, s -> new Wearer());
            synchronized (w) {
                Cloth cloth = w.cloths.computeIfAbsent(piece, Cloth::new);
                double height = Heights.of(skeleton);
                cloth.advance(skeleton, w.chr.get(), height, w);
                for (int k = 0; k < piece.newBones; k++) piece.write(cloth.swung, k, height, bones[first + k]);
            }
        } catch (RuntimeException | LinkageError e) {
            broken = true;
            System.out.println("[RVFBodyModel] cloth no longer swings this session: " + e);
        }
    }

    /** How many swinging bones of a mesh carry hair, which goes with the head when a player sees with their own eyes. */
    static int hairBones(SkinningData mesh) {
        if (SwingPiece.none() || mesh == null || SwingPiece.firstBone(mesh) < 0) return 0;
        SwingPiece piece = pieces.computeIfAbsent(mesh, SwingPiece::of);
        return piece != null && piece.kind.cut != SwingKind.Cut.CLOAK ? piece.newBones : 0;
    }

    private static final class Wearer {
        final Map<SwingPiece, Cloth> cloths = new IdentityHashMap<>();
        WeakReference<IsoGameCharacter> chr = new WeakReference<>(null);
        private final Map<BackSheet, Long> worn = new IdentityHashMap<>();
        private final BackSheet all = new BackSheet();

        synchronized void wears(BackSheet sheet) {
            worn.put(sheet, System.nanoTime());
        }

        boolean hasLongHair() {
            for (Cloth c : cloths.values()) if (c.bed != null) return true;
            return false;
        }

        /** What the hair lies on: every garment drawn until just before the hair was last drawn. */
        BackSheet clothes(long lastDrawn) {
            worn.values().removeIf(seen -> seen < lastDrawn - TAKEN_OFF_NANOS);
            all.clear();
            for (BackSheet sheet : worn.keySet()) all.outermost(sheet);
            return all;
        }

        Drape cloak(long lastDrawn) {
            for (Cloth c : cloths.values()) if (c.hanging != null && c.at >= lastDrawn - TAKEN_OFF_NANOS) return c.hanging;
            return null;
        }
    }

    private static final class Cloth {
        final SwingPiece piece;
        final Swing swing;
        final float[] posed, swung;
        final HairBed bed;
        /** A cloak as it hangs now, for the hair above it. */
        Drape hanging;
        final double[] root = new double[4], wind = new double[3], aboard = new double[3];
        long at;
        boolean drawn, walked;
        WeakReference<BaseVehicle> coach = new WeakReference<>(null);

        Cloth(SwingPiece piece) {
            this.piece = piece;
            swing = new Swing(piece.rig, piece.limbs, new Swing.Feel());
            posed = new float[piece.bodyBones.length * 12];
            swung = new float[piece.newBones * 12];
            bed = piece.bed();
            swing.liesOn(bed);
        }

        void advance(AnimationPlayer skeleton, IsoGameCharacter chr, double height, Wearer wearer) {
            long now = System.nanoTime();
            if (drawn && now - at < SAME_FRAME_NANOS) return;
            double passed = drawn ? (now - at) * 1e-9 : 0;
            if (!place(chr, skeleton, height)) chr = null;
            bones(skeleton, height);
            if (bed != null) bed.frame(wearer.clothes(drawn ? at : now), wearer.cloak(drawn ? at : now), posed);
            Liveliness lively = liveliness;
            if (lively == Liveliness.OFF) {
                swing.still(posed, root);
            } else {
                lively.set(swing.feel, piece.kind.cut);
                swing.step(posed, root, coach.get() == null && wind(chr, now, lively) ? wind : null, frame(chr, passed));
            }
            swing.read(root, swung);
            for (float f : swung) {
                if (Float.isFinite(f)) continue;
                swing.still(posed, root);
                swing.read(root, swung);
                break;
            }
            if (piece.kind.cut == SwingKind.Cut.CLOAK && wearer.hasLongHair()) hang();
            at = now;
            drawn = true;
        }

        private void hang() {
            if (hanging == null) hanging = new Drape(piece.rig);
            double[] ways = new double[Trunk.NUMBERS];
            piece.trunk.back(posed, ways);
            swing.drawOn(hanging, piece.trunk, ways);
        }

        /** Where the whole body stands and which way it faces, aboard our coach seen from inside it; false for somebody who only moves within a seat or a picture. */
        private boolean place(IsoGameCharacter chr, AnimationPlayer skeleton, double height) {
            boolean walks = chr != null && !chr.isSeatedInVehicle();
            BaseVehicle carries = walks ? Carried.by(chr, aboard) : null;
            double x = 0, y = 0, turned = 0;
            if (walks) {
                x = carries == null ? chr.getX() : aboard[0];
                y = carries == null ? chr.getY() : aboard[1];
                turned = skeleton.getRenderedAngle() + Math.PI - (carries == null ? 0 : aboard[2]);
            }
            root[0] = x / TILE / height;
            root[1] = walks ? chr.getZ() * STOREY / TILE / height : 0;
            root[2] = -y / TILE / height;
            root[3] = turned;
            if (walks != walked) swing.elsewhere();
            else if (carries != coach.get()) swing.seenFrom(root);
            if (carries != coach.get()) coach = new WeakReference<>(carries);
            walked = walks;
            return walks;
        }

        private void bones(AnimationPlayer skeleton, double height) {
            for (int b = 0; b < piece.bodyBones.length; b++) {
                if (piece.bodyBones[b] == null) continue;
                int i = skeleton.getSkinningBoneIndex(piece.bodyBones[b], -1);
                if (i < 0) throw new IllegalStateException("no " + piece.bodyBones[b]);
                Matrix4f m = skeleton.getModelTransformAt(i);
                float[] back = piece.fromBind[b];
                float s = (float) (1 / height);
                row(m.m00 * s, m.m01 * s, m.m02 * s, m.m03 * s, back, b * 12);
                row(m.m10 * s, m.m11 * s, m.m12 * s, m.m13 * s, back, b * 12 + 4);
                row(m.m20 * s, m.m21 * s, m.m22 * s, m.m23 * s, back, b * 12 + 8);
            }
        }

        private void row(float x, float y, float z, float w, float[] back, int o) {
            for (int c = 0; c < 4; c++) posed[o + c] = x * back[c] + y * back[4 + c] + z * back[8 + c] + (c == 3 ? w : 0);
        }

        /** The game's own time for this frame, which is what the wearer moved by. After a pause in drawing, the time that really went by. */
        private static double frame(IsoGameCharacter chr, double passed) {
            GameTime time = GameTime.getInstance();
            if (chr != null && GameTime.isGamePaused()) return 0;
            double real = time.getRealworldSecondsSinceLastUpdate();
            return passed > 2.5 * real + 0.004 ? passed : chr == null ? real : time.getTimeDelta();
        }

        private boolean wind(IsoGameCharacter chr, long now, Liveliness lively) {
            IsoGridSquare square = chr == null ? null : chr.getCurrentSquare();
            ClimateManager climate = square == null || !square.isOutside() || square.haveRoof ? null : ClimateManager.getInstance();
            if (climate == null) return false;
            double speed = Math.min(STRONGEST_WIND, climate.getWindspeedKph() / 3.6 * WIND_AT_THE_BODY) * lively.wind * Swing.METRE;
            double t = now * 1e-9 % 10_000, gust = 0.6 + 0.4 * Math.sin(t * 1.7) * Math.sin(t * 0.63 + 1) + 0.25 * Math.sin(t * 4.1 + 2), angle = climate.getWindAngleRadians();
            wind[0] = speed * gust * Math.cos(angle);
            wind[2] = -speed * gust * Math.sin(angle);
            return speed > 0;
        }
    }
}
