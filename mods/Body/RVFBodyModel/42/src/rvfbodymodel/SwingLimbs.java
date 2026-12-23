package rvfbodymodel;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/** What swinging cloth may not pass through: rounded cones measured on the skin of one of our bodies. All our bodies share the game's joints. */
final class SwingLimbs {
    private static final float MM = 1 / 1840f;
    private static final float THICKEST = 115 * MM, NEAR_LIMB = 120 * MM, UNDER_A_SKIRT = 78 * MM, BEHIND_A_HEM = 120 * MM, OVER_A_SLEEVE = 52 * MM, SHALLOW_FOLD = 30 * MM, DEEPEST_FOLD = 65 * MM;

    private final Garments.Body body;
    private final List<Swing.Limb> limbs = new ArrayList<>();
    private final double room;

    private SwingLimbs(Garments.Body body, double room) {
        this.body = body;
        this.room = room;
    }

    /** Armour makes the trunk thicker, but hardly the arms and shins. Deep folds need more room behind the body, or what is worn below shows in them. */
    static Swing.Limb[] of(Garments.Body body, SwingKind kind, double folds) {
        boolean cloak = kind.cut == SwingKind.Cut.CLOAK;
        double deep = cloak ? Math.max(0, Math.min(folds, DEEPEST_FOLD) - SHALLOW_FOLD) : kind.cut == SwingKind.Cut.HAIR ? Math.min(folds, DEEPEST_FOLD) : 0;
        SwingLimbs s = new SwingLimbs(body, kind.room + deep);
        double skirt = cloak ? UNDER_A_SKIRT + deep : kind.room, sleeve = Math.min(kind.room, OVER_A_SLEEVE);
        s.trunk("Bip01_Pelvis", 930, 75).room = Math.max(skirt, kind.room + deep);
        s.trunk("Bip01_Spine", 1110, 60);
        s.trunk("Bip01_Spine1", 1270, 65);
        s.trunk("Bip01_Spine1", 1390, 75);
        s.hollowOfTheBack(-60);
        s.hollowOfTheBack(60);
        for (String side : new String[] {"L", "R"}) {
            String b = "Bip01_" + side + "_";
            s.limb(b + "Thigh", b + "Calf").room = skirt;
            s.limb(b + "Calf", b + "Foot").room = cloak ? BEHIND_A_HEM + deep : sleeve;
            s.limb(b + "UpperArm", b + "Forearm").room = sleeve;
            s.limb(b + "Forearm", b + "Hand").room = sleeve;
            double[] ankle = s.joint(b + "Foot");
            s.add(b + "Foot", ankle, new double[] {ankle[0], ankle[1] - 55 * MM, ankle[2] - 100 * MM}, 38 * MM, 30 * MM).room = sleeve;
        }
        double shoulders = s.backmost(1425, 100, 14, 14) - 52 * MM;
        s.add("Bip01_Spine1", at(-105, 1425, shoulders), at(105, 1425, shoulders), 52 * MM, 52 * MM);
        s.add("Bip01_Spine1", at(0, 1400, s.backmost(1400, 20, 14, 14) - 70 * MM), at(0, 1470, s.backmost(1470, 20, 14, 14) - 62 * MM), 70 * MM, 62 * MM);
        s.add("Bip01_Neck", at(0, 1470, s.backmost(1480, 0, 12, 25) - 52 * MM), at(0, 1560, s.backmost(1560, 0, 12, 25) - 52 * MM), 52 * MM, 52 * MM);
        s.add(Garments.HEAD, at(0, 1650, s.backmost(1650, 0, 12, 25) - 78 * MM), at(0, 1690, s.backmost(1690, 0, 12, 25) - 78 * MM), 78 * MM, 78 * MM);
        return s.limbs.toArray(new Swing.Limb[0]);
    }

    /** Hair lies as close to the neck and the shoulders as it was combed, never closer. */
    static void asCombed(Swing.Limb[] limbs, double[] rest) {
        for (Swing.Limb l : limbs) for (int i = 0; i < rest.length; i += 3) l.room = Math.min(l.room, gap(l, rest, i));
    }

    /** Every point of a cloak may lie as close to the trunk as it was sewn, so standing still it falls the way it was cut. */
    static void asSewn(Swing.Limb[] limbs, double[] rest) {
        for (Swing.Limb l : limbs) {
            if (!l.trunk) continue;
            l.sewn = new double[rest.length / 3];
            for (int i = 0; i < l.sewn.length; i++) l.sewn[i] = Math.min(l.room, gap(l, rest, i * 3));
        }
    }

    private static double gap(Swing.Limb l, double[] rest, int i) {
        double all = 0, along = 0, square = 0;
        for (int e = 0; e < 3; e++) {
            double u = l.b[e] - l.a[e];
            all += u * u;
            along += u * (rest[i + e] - l.a[e]);
        }
        double t = Math.max(0, Math.min(1, along / Math.max(all, 1e-9)));
        for (int e = 0; e < 3; e++) square += Math.pow(rest[i + e] - l.a[e] - t * (l.b[e] - l.a[e]), 2);
        return Math.sqrt(square) - l.ra - (l.rb - l.ra) * t;
    }

    private static double[] at(double x, double y, double z) {
        return new double[] {x * MM, y * MM, z};
    }

    private Swing.Limb add(String bone, double[] a, double[] b, double ra, double rb) {
        Swing.Limb l = new Swing.Limb();
        l.boneA = l.boneB = body.indexOf(bone);
        l.a = a;
        l.b = b;
        l.ra = ra;
        l.rb = rb;
        l.room = room;
        l.trunk = !bone.startsWith("Bip01_L_") && !bone.startsWith("Bip01_R_");
        limbs.add(l);
        return l;
    }

    private double[] joint(String bone) {
        float[] m = body.bindOf(bone);
        if (m == null) throw new IllegalStateException("no " + bone + " on " + body.id);
        return new double[] {m[3], m[7], m[11]};
    }

    private double backmost(double y, double x, double tall, double wide) {
        return edge(y, x, tall, wide, 1);
    }

    /** The skin's largest (way 1) or smallest (way -1) z in a patch, all in millimetres. */
    private double edge(double y, double x, double tall, double wide, int way) {
        double best = -Double.MAX_VALUE;
        for (int i = 0; i < body.cloud.length; i += 6) {
            if (Math.abs(body.cloud[i + 1] - y * MM) < tall * MM && Math.abs(body.cloud[i] - x * MM) < wide * MM) best = Math.max(best, way * body.cloud[i + 2]);
        }
        if (best == -Double.MAX_VALUE) throw new IllegalStateException("no skin at " + x + ", " + y + " on " + body.id);
        return way * best;
    }

    private Swing.Limb trunk(String bone, double y, double half) {
        double most = edge(y, half, 25, 25, 1), r = Math.min((most - edge(y, half, 25, 25, -1)) / 2, THICKEST);
        return add(bone, at(-half, y, most - r), at(half, y, most - r), r, r);
    }

    /** Clothes go straight over the small of the back. */
    private void hollowOfTheBack(double x) {
        double low = edge(930, 75, 25, 25, 1) - THICKEST, high = edge(1270, 65, 25, 25, 1) - THICKEST;
        add("Bip01_Pelvis", at(x, 930, low), at(x, 1270, high), THICKEST, THICKEST).boneB = body.indexOf("Bip01_Spine1");
    }

    private Swing.Limb limb(String from, String to) {
        double[] a = joint(from), b = joint(to), u = new double[3];
        double length = Math.sqrt(Math.pow(b[0] - a[0], 2) + Math.pow(b[1] - a[1], 2) + Math.pow(b[2] - a[2], 2));
        for (int e = 0; e < 3; e++) u[e] = (b[e] - a[e]) / length;
        return add(from, a, b, girth(a, u, length, 0.15), girth(a, u, length, 0.9));
    }

    private double girth(double[] a, double[] u, double length, double part) {
        double[] found = new double[body.cloud.length / 6];
        int n = 0;
        for (int i = 0; i < body.cloud.length; i += 6) {
            double x = body.cloud[i] - a[0], y = body.cloud[i + 1] - a[1], z = body.cloud[i + 2] - a[2], t = x * u[0] + y * u[1] + z * u[2];
            if (Math.abs(t / length - part) >= 0.05) continue;
            double d = Math.sqrt(Math.max(0, x * x + y * y + z * z - t * t));
            if (d < NEAR_LIMB) found[n++] = d;
        }
        if (n == 0) return 0.02;
        Arrays.sort(found, 0, n);
        return found[(int) Math.round(0.85 * (n - 1))];
    }
}
