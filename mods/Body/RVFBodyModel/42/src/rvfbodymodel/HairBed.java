package rvfbodymodel;

/** Keeps long hair outside of the clothes its wearer has on: every point looks up, in the bind pose of the trunk, how far cloth stands out below it. */
final class HairBed {
    private static final double LEAST = 3 / 1840.0, FOLLOW_A_SECOND = 60, FOLLOWS_WITHIN = 150 / 1840.0;

    private final Trunk trunk;
    private final double[] reachesIn, lastHeight;
    private final double[] before = new double[Trunk.NUMBERS], next = new double[Trunk.NUMBERS], ways = new double[Trunk.NUMBERS], way = new double[12], place = new double[3], top = new double[3], move = new double[3];
    private final double[] placeLast;
    private final Combed combed;
    private double sin, cos, x, y, z;
    private BackSheet clothes;
    private Drape cloak;
    private boolean posed, cloaked;

    /** skin: hair that is combed onto the back lies no higher on clothes than it does on this; null for a tail, which lies on them with its whole thickness and does not follow the cloak. */
    HairBed(Trunk trunk, BackSheet skin, Swing.Rig rig) {
        this.trunk = trunk;
        combed = skin == null ? null : new Combed(rig);
        reachesIn = rig.inward.clone();
        lastHeight = new double[reachesIn.length];
        placeLast = new double[reachesIn.length * 3];
        for (int i = 0; i < reachesIn.length; i++) {
            lastHeight[i] = rig.rest[i * 3 + 1];
            reachesIn[i] = Math.max(LEAST, skin == null ? reachesIn[i] : Math.min(reachesIn[i], skin.gap(rig.rest[i * 3], lastHeight[i], rig.rest[i * 3 + 2])));
        }
    }

    /** Once a frame: the clothes and the swinging cloak, or null for none, and how the body stands now. */
    void frame(BackSheet clothes, Drape cloak, float[] bones) {
        this.clothes = clothes;
        this.cloak = cloak;
        System.arraycopy(next, 0, before, 0, next.length);
        trunk.back(bones, next);
        if (!posed) System.arraycopy(next, 0, before, 0, next.length);
        posed = true;
    }

    boolean isBare() {
        return clothes == null || !posed;
    }

    void at(double part, double[] root, double step) {
        for (int e = 0; e < ways.length; e++) ways[e] = before[e] + (next[e] - before[e]) * part;
        if (cloak != null) cloak.at(part, cloaked ? 1 - Math.exp(-FOLLOW_A_SECOND * step) : 0);
        cloaked = cloak != null;
        x = root[0];
        y = root[1];
        z = root[2];
        sin = Math.sin(root[3]);
        cos = Math.cos(root[3]);
    }

    boolean lift(double[] p, int i) {
        boolean lifted = false;
        if (combed != null) {
            find(p, combed.top(i));
            System.arraycopy(place, 0, top, 0, 3);
        }
        find(p, i);
        if (combed != null && combed.hold(place, top, i, move)) shift(p, i);
        if (clothes.lift(place[0], place[1], place[2], reachesIn[i], move)) lifted = shift(p, i);
        if (cloak == null) return lifted;
        cloak.nearest(place);
        if (combed != null && cloak.takeAlong(place, placeLast, i * 3, reachesIn[i], FOLLOWS_WITHIN, move)) shift(p, i);
        if (cloak.lift(place, reachesIn[i], move)) lifted = shift(p, i);
        System.arraycopy(place, 0, placeLast, i * 3, 3);
        return lifted;
    }

    private void find(double[] p, int i) {
        double wx = p[i * 3] - x, wz = p[i * 3 + 2] - z, bx = cos * wx - sin * wz, by = p[i * 3 + 1] - y, bz = sin * wx + cos * wz;
        trunk.blend(ways, lastHeight[i], way);
        for (int e = 0; e < 3; e++) place[e] = way[e * 4] * bx + way[e * 4 + 1] * by + way[e * 4 + 2] * bz + way[e * 4 + 3];
        lastHeight[i] = place[1];
    }

    private boolean shift(double[] p, int i) {
        double ox = way[0] * move[0] + way[4] * move[1] + way[8] * move[2], oz = way[2] * move[0] + way[6] * move[1] + way[10] * move[2];
        p[i * 3] += cos * ox + sin * oz;
        p[i * 3 + 1] += way[1] * move[0] + way[5] * move[1] + way[9] * move[2];
        p[i * 3 + 2] += cos * oz - sin * ox;
        for (int e = 0; e < 3; e++) place[e] += move[e];
        return true;
    }
}
