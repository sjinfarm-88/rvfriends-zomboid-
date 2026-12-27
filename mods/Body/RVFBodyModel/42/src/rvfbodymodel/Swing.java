package rvfbodymodel;

import java.util.Arrays;

/** A hanging sheet or tail that swings: a grid of points hung from the body, solved in small steps, read back as bones. Lengths in body units, y up. */
final class Swing {
    static final double METRE = 1 / 1.84, GRAVITY = 9.81 * METRE, STEP = 1 / 240.0;
    private static final double LONGEST = 0.1, JUMP = 1, SPEED_LIMIT = 14 * METRE, FLOOR = 0.004, UNSEEN = 1, FASTEST_TURN = Math.toRadians(500), FASTEST_WAY = 10 * METRE;
    private static final int SWEEPS = 3, FIRST_REST = 360, REST = 60, FITS = 4;

    /** What one piece is made of. Points are row by row, row 0 hangs on the body. */
    static final class Rig {
        int columns, rows, every;
        int[] boneRows;
        boolean bundled;
        /** In the mesh, and the same points as the body carries them at rest, which differs on a build that widens its bones. */
        double[] rest, worn;
        int[] carriers;
        double[] shares;
        double[] reach;
        /** How far the mesh reaches in from each point towards the body, and out from it. */
        double[] inward, outward, innermost, outermost;

        int boneRowAbove(double row) {
            int r = 0;
            while (r + 2 < boneRows.length && boneRows[r + 1] <= row) r++;
            return r;
        }

        /** 0 on this row with bones, 1 on the next. */
        double pastBoneRow(int r, double row) {
            return (row - boneRows[r]) / (boneRows[r + 1] - boneRows[r]);
        }
    }

    /** A rounded cone between two places on the body; room is the least that cloth keeps from it, for the clothes worn there; sewn, where set, is each point's own. */
    static final class Limb {
        int boneA, boneB;
        double[] a, b;
        double ra, rb, room;
        boolean trunk;
        double[] sewn;
    }

    static final class Feel {
        double air = 0.65, carried = 0.35, turned = 0.65, damping = 0.6, spread = 0.96, across = 0.6, slant = 0.25, fold = 0.08, friction = 0.35;
        double weight = 1;
        /** Keeps every point this part of its own distance from where the piece hangs: a tied bundle of hair does not crumple. */
        double bundle;
        /** Calms the movement against the wearer, where damping calms it against the ground and so works like wind. */
        double inner;
    }

    final Rig rig;
    final Limb[] limbs;
    final Feel feel;
    final int count;
    private final double[] now, before, goal, goalLast, limbNow, limbLast, limbAt, side, down, two, fromTop, wide, slantRight, slantLeft;
    private final double[] rootLast = new double[4], facing = new double[3], downward = new double[3], travel = new double[3], across = new double[3], miss = new double[3];
    private final double[] home, swung, shift, restFrame = new double[12], homeFrame = new double[12];
    private final double[] rootNow = new double[4], rootAt = new double[4];
    /** The clothes a head of hair lies on, for hair alone. */
    private HairBed bed;
    private boolean started;
    private double lastStep = STEP;

    Swing(Rig rig, Limb[] limbs, Feel feel) {
        this.rig = rig;
        this.limbs = limbs;
        this.feel = feel;
        count = rig.columns * rig.rows;
        now = new double[count * 3];
        before = new double[count * 3];
        goal = new double[count * 3];
        goalLast = new double[count * 3];
        limbNow = new double[limbs.length * 6];
        limbLast = new double[limbs.length * 6];
        limbAt = new double[limbs.length * 7];
        home = new double[count * 3];
        swung = new double[boneColumns() * boneRows() * 12];
        shift = new double[boneColumns() * boneRows() * 4];
        side = lengths(1, 0);
        down = lengths(0, 1);
        two = lengths(0, 2);
        fromTop = new double[count];
        for (int i = 0; i < count; i++) fromTop[i] = distance(rig.worn, i * 3, i % rig.columns * 3);
        wide = lengths(2, 0);
        slantRight = lengths(1, 1);
        slantLeft = slants();
    }

    void liesOn(HairBed bed) {
        this.bed = bed;
    }

    private int at(int column, int row) {
        return (row * rig.columns + column) * 3;
    }

    private double[] slants() {
        double[] l = new double[count];
        for (int r = 0; r + 1 < rig.rows; r++) for (int c = 0; c + 1 < rig.columns; c++) l[r * rig.columns + c] = distance(rig.worn, at(c + 1, r), at(c, r + 1));
        return l;
    }

    /** Brings a stretched thread back to length without giving it speed. */
    private void shorten(int a, int b, double length) {
        double d = distance(now, a, b);
        if (d <= length) return;
        for (int e = 0; e < 3; e++) {
            double x = (now[a + e] - now[b + e]) * (1 - length / d);
            now[b + e] += x;
            before[b + e] += x;
        }
    }

    private double[] lengths(int dc, int dr) {
        double[] l = new double[count];
        for (int r = 0; r + dr < rig.rows; r++) {
            for (int c = 0; c + dc < rig.columns; c++) l[r * rig.columns + c] = distance(rig.worn, at(c, r), at(c + dc, r + dr));
        }
        return l;
    }

    private static double distance(double[] p, int a, int b) {
        double x = p[a] - p[b], y = p[a + 1] - p[b + 1], z = p[a + 2] - p[b + 2];
        return Math.sqrt(x * x + y * y + z * z);
    }

    static void apply(float[] m, int o, double x, double y, double z, double w, double[] out, int i) {
        out[i] += w * (m[o] * x + m[o + 1] * y + m[o + 2] * z + m[o + 3]);
        out[i + 1] += w * (m[o + 4] * x + m[o + 5] * y + m[o + 6] * z + m[o + 7]);
        out[i + 2] += w * (m[o + 8] * x + m[o + 9] * y + m[o + 10] * z + m[o + 11]);
    }

    /** The wearer went from the ground to a floor that travels, or back: the same cloth around the same body, told from the new place. */
    void seenFrom(double[] root) {
        for (double[] p : new double[][] {now, before, goalLast, limbLast}) {
            for (int i = 0; i < p.length; i += 3) {
                toBody(p, i, rootLast, p, i);
                toWorld(p, i, root);
            }
        }
        System.arraycopy(root, 0, rootLast, 0, 4);
    }

    /** The wearer is somewhere else altogether: the cloth hangs anew at the next step. */
    void elsewhere() {
        rootLast[0] = Double.POSITIVE_INFINITY;
    }

    private static void toBody(double[] p, int i, double[] root, double[] out, int o) {
        double s = Math.sin(-root[3]), c = Math.cos(-root[3]), x = p[i] - root[0], z = p[i + 2] - root[2];
        out[o] = c * x + s * z;
        out[o + 1] = p[i + 1] - root[1];
        out[o + 2] = -s * x + c * z;
    }

    private static void toWorld(double[] p, int i, double[] root) {
        double s = Math.sin(root[3]), c = Math.cos(root[3]), x = p[i], z = p[i + 2];
        p[i] = c * x + s * z + root[0];
        p[i + 1] += root[1];
        p[i + 2] = -s * x + c * z + root[2];
    }

    /** bones: rest place to posed place, 12 numbers each, by rows; root: x, y, z and turn of the whole body; wind may be null. */
    void step(float[] bones, double[] root, double[] wind, double dt) {
        pose(bones, root);
        System.arraycopy(root, 0, rootNow, 0, 4);
        boolean jumped = Math.hypot(root[0] - rootLast[0], root[2] - rootLast[2]) > Math.max(JUMP, 12 * dt);
        if (!started || jumped || dt > UNSEEN) {
            settle(root[1], started ? REST : FIRST_REST);
        } else if (dt > 0) {
            double part = Math.min(dt, LONGEST);
            int steps = (int) Math.ceil(part / STEP - 1e-6);
            snap(root, dt);
            carry(root, 1 - (1 - feel.carried) * part / dt);
            for (int e = 0; e < 3; e++) travel[e] = (root[e] - rootLast[e]) * (1 - feel.carried) * part / dt / steps;
            for (int s = 1; s <= steps; s++) solve((double) s / steps, wind, false, part / steps, rootLast[1] + (root[1] - rootLast[1]) * s / steps);
        }
        if (dt > 0 || jumped || !started) keep(root);
    }

    /** Hangs the cloth where its bones hold it, without any swing. */
    void still(float[] bones, double[] root) {
        pose(bones, root);
        System.arraycopy(root, 0, rootNow, 0, 4);
        System.arraycopy(goal, 0, now, 0, now.length);
        if (onClothes(1, 0)) for (int k = 0; k < SWEEPS; k++) for (int i = rig.columns; i < count; i++) bed.lift(now, i);
        System.arraycopy(now, 0, before, 0, now.length);
        keep(root);
    }

    private void keep(double[] root) {
        System.arraycopy(goal, 0, goalLast, 0, goal.length);
        System.arraycopy(limbNow, 0, limbLast, 0, limbNow.length);
        System.arraycopy(root, 0, rootLast, 0, 4);
        started = true;
    }

    private void settle(double floor, int steps) {
        System.arraycopy(goal, 0, now, 0, now.length);
        System.arraycopy(goal, 0, goalLast, 0, goal.length);
        System.arraycopy(limbNow, 0, limbLast, 0, limbNow.length);
        System.arraycopy(now, 0, before, 0, now.length);
        for (int s = 0; s < steps; s++) solve(1, null, true, STEP, floor);
    }

    private void pose(float[] bones, double[] root) {
        Arrays.fill(goal, 0);
        for (int i = 0; i < count; i++) {
            for (int k = 0; k < 4; k++) {
                double w = rig.shares[i * 4 + k];
                if (w > 0) apply(bones, rig.carriers[i * 4 + k] * 12, rig.rest[i * 3], rig.rest[i * 3 + 1], rig.rest[i * 3 + 2], w, goal, i * 3);
            }
            toWorld(goal, i * 3, root);
        }
        Arrays.fill(limbNow, 0);
        for (int i = 0; i < limbs.length; i++) {
            Limb l = limbs[i];
            apply(bones, l.boneA * 12, l.a[0], l.a[1], l.a[2], 1, limbNow, i * 6);
            apply(bones, l.boneB * 12, l.b[0], l.b[1], l.b[2], 1, limbNow, i * 6 + 3);
            toWorld(limbNow, i * 6, root);
            toWorld(limbNow, i * 6 + 3, root);
        }
    }

    /** Nobody turns or travels faster than this: the game sets a wearer down facing another way within one frame, and the cloth goes along with what is beyond. */
    private void snap(double[] root, double dt) {
        double turn = Math.IEEEremainder(root[3] - rootLast[3], 2 * Math.PI), x = root[0] - rootLast[0], z = root[2] - rootLast[2], way = Math.hypot(x, z);
        double tooFar = Math.abs(turn) - FASTEST_TURN * dt, tooWide = way - FASTEST_WAY * dt;
        if (tooFar <= 0 && tooWide <= 0) return;
        System.arraycopy(rootLast, 0, rootAt, 0, 4);
        if (tooFar > 0) rootAt[3] += Math.signum(turn) * tooFar;
        if (tooWide > 0) {
            rootAt[0] += x * tooWide / way;
            rootAt[2] += z * tooWide / way;
        }
        seenFrom(rootAt);
    }

    /** Takes part of the body's own travel and turn along, so a sudden start or turn does not whip the cloth. */
    private void carry(double[] root, double share) {
        double turn = Math.IEEEremainder(root[3] - rootLast[3], 2 * Math.PI) * feel.turned, s = Math.sin(turn), c = Math.cos(turn);
        carry(now, root, s, c, share);
        carry(before, root, s, c, share);
    }

    private void carry(double[] p, double[] root, double s, double c, double share) {
        for (int i = 0; i < p.length; i += 3) {
            double x = p[i] - rootLast[0], z = p[i + 2] - rootLast[2];
            p[i] = rootLast[0] + c * x + s * z + share * (root[0] - rootLast[0]);
            p[i + 1] += share * (root[1] - rootLast[1]);
            p[i + 2] = rootLast[2] - s * x + c * z + share * (root[2] - rootLast[2]);
        }
    }

    private void solve(double part, double[] wind, boolean calm, double dt, double floor) {
        int w = rig.columns;
        double keep = Math.exp(-(calm ? 20 : feel.damping) * dt) * dt / lastStep, with = calm ? 0 : 1 - Math.exp(-feel.inner * dt), limit = SPEED_LIMIT * dt;
        lastStep = dt;
        double[] n = facing;
        for (int i = w * 3; i < now.length; i += 3) {
            normal(i / 3, n);
            double vx = (now[i] - before[i]) * keep, vy = (now[i + 1] - before[i + 1]) * keep, vz = (now[i + 2] - before[i + 2]) * keep;
            vx += (travel[0] - vx) * with;
            vy += (travel[1] - vy) * with;
            vz += (travel[2] - vz) * with;
            double fast = Math.sqrt(vx * vx + vy * vy + vz * vz);
            if (fast > limit) {
                vx *= limit / fast;
                vy *= limit / fast;
                vz *= limit / fast;
            }
            double rx = vx / dt, ry = vy / dt, rz = vz / dt;
            if (wind != null) {
                rx -= wind[0];
                ry -= wind[1];
                rz -= wind[2];
            }
            double through = rx * n[0] + ry * n[1] + rz * n[2];
            double drag = -Math.signum(through) * Math.min(Math.abs(through), feel.air / METRE * through * through * dt) * dt;
            before[i] = now[i];
            before[i + 1] = now[i + 1];
            before[i + 2] = now[i + 2];
            now[i] += vx + drag * n[0];
            now[i + 1] += vy + drag * n[1] - GRAVITY * feel.weight * dt * dt;
            now[i + 2] += vz + drag * n[2];
        }
        for (int i = 0; i < w * 3; i++) {
            before[i] = now[i];
            now[i] = goalLast[i] + (goal[i] - goalLast[i]) * part;
        }
        for (int k = 0; k < SWEEPS; k++) {
            for (int r = 1; r < rig.rows; r++) for (int c = 0; c + 1 < w; c++) pull(at(c, r), at(c + 1, r), side[r * w + c], feel.across, 0.5, 0.5);
            for (int r = 0; r + 1 < rig.rows; r++) {
                double top = r == 0 ? 0 : 0.5;
                for (int c = 0; c + 1 < w; c++) {
                    pull(at(c, r), at(c + 1, r + 1), slantRight[r * w + c], feel.slant, top, 1 - top);
                    pull(at(c + 1, r), at(c, r + 1), slantLeft[r * w + c], feel.slant, top, 1 - top);
                }
                for (int c = 0; c < w; c++) pull(at(c, r), at(c, r + 1), down[r * w + c], 1, top, 1 - top);
            }
            for (int r = 0; r + 2 < rig.rows; r++) for (int c = 0; c < w; c++) push(at(c, r), at(c, r + 2), two[r * w + c], feel.fold, r == 0 ? 0 : 0.5);
            if (feel.bundle > 0) for (int r = 3; r < rig.rows; r++) for (int c = 0; c < w; c++) push(at(c, 0), at(c, r), fromTop[r * w + c] * feel.bundle, feel.fold, 0);
            for (int r = 1; r < rig.rows; r++) for (int c = 0; c + 2 < w; c++) push(at(c, r), at(c + 2, r), wide[r * w + c] * feel.spread, feel.fold, 0.5);
        }
        for (int r = 0; r + 1 < rig.rows; r++) for (int c = 0; c < w; c++) shorten(at(c, r), at(c, r + 1), down[r * w + c] * 1.01);
        limbsAt(part);
        boolean clothed = onClothes(part, dt);
        for (int i = w * 3; i < now.length; i += 3) {
            outside(i);
            if (clothed && layOnClothes(i)) rub(i);
            double ground = floor + FLOOR;
            if (now[i + 1] < ground + Math.max(rig.innermost[i / 3], rig.outermost[i / 3])) now[i + 1] = Math.max(now[i + 1], ground + foldsBelow(i / 3));
            near(i, part);
        }
    }

    /** How far the folds hang below a point as the sheet lies now: nothing upright, their whole depth flat on the ground. */
    private double foldsBelow(int i) {
        normal(i, facing);
        return facing[1] < 0 ? -facing[1] * rig.innermost[i] : facing[1] * rig.outermost[i];
    }

    private boolean layOnClothes(int i) {
        System.arraycopy(now, i, miss, 0, 3);
        boolean lifted = bed.lift(now, i / 3);
        if (lifted && rig.bundled) for (int e = 0; e < 3; e++) before[i + e] += now[i + e] - miss[e];
        return lifted;
    }

    private void near(int i, double part) {
        double gx = goalLast[i] + (goal[i] - goalLast[i]) * part, gy = goalLast[i + 1] + (goal[i + 1] - goalLast[i + 1]) * part, gz = goalLast[i + 2] + (goal[i + 2] - goalLast[i + 2]) * part;
        double x = now[i] - gx, y = now[i + 1] - gy, z = now[i + 2] - gz, d = Math.sqrt(x * x + y * y + z * z), most = rig.reach[i / 3];
        if (d > most) {
            now[i] = gx + x * most / d;
            now[i + 1] = gy + y * most / d;
            now[i + 2] = gz + z * most / d;
        }
    }

    /** Every limb's start, direction and squared length at this part of the frame. */
    private void limbsAt(double part) {
        for (int k = 0; k < limbs.length; k++) {
            for (int e = 0; e < 6; e++) limbAt[k * 7 + e] = limbLast[k * 6 + e] + (limbNow[k * 6 + e] - limbLast[k * 6 + e]) * part;
            double all = 0;
            for (int e = 0; e < 3; e++) {
                double u = limbAt[k * 7 + e + 3] -= limbAt[k * 7 + e];
                all += u * u;
            }
            limbAt[k * 7 + 6] = Math.max(1e-9, all);
        }
    }

    private void outside(int i) {
        double[] q = limbAt;
        for (int k = 0, o = 0; k < limbs.length; k++, o += 7) {
            double x = now[i] - q[o], y = now[i + 1] - q[o + 1], z = now[i + 2] - q[o + 2];
            double t = Math.max(0, Math.min(1, (x * q[o + 3] + y * q[o + 4] + z * q[o + 5]) / q[o + 6]));
            x -= t * q[o + 3];
            y -= t * q[o + 4];
            z -= t * q[o + 5];
            double least = limbs[k].ra + (limbs[k].rb - limbs[k].ra) * t + (limbs[k].sewn == null ? limbs[k].room : limbs[k].sewn[i / 3]), square = x * x + y * y + z * z;
            if (square >= least * least || square < 1e-18) continue;
            double d = Math.sqrt(square), f = (least - d) / d;
            now[i] += x * f;
            now[i + 1] += y * f;
            now[i + 2] += z * f;
            rub(i);
        }
    }

    private void rub(int i) {
        for (int e = 0; e < 3; e++) before[i + e] += (now[i + e] - before[i + e]) * feel.friction * 0.1;
    }

    private boolean onClothes(double part, double dt) {
        if (bed == null || bed.isBare()) return false;
        for (int e = 0; e < 3; e++) rootAt[e] = part == 1 ? rootNow[e] : rootLast[e] + (rootNow[e] - rootLast[e]) * part;
        rootAt[3] = part == 1 ? rootNow[3] : rootLast[3] + Math.IEEEremainder(rootNow[3] - rootLast[3], 2 * Math.PI) * part;
        bed.at(part, rootAt, dt);
        return true;
    }

    private void pull(int a, int b, double length, double stiff, double wa, double wb) {
        double d = distance(now, a, b);
        if (d < 1e-9) return;
        move(a, b, (d - length) / d * stiff, wa, wb);
    }

    private void push(int a, int b, double length, double stiff, double wa) {
        double d = distance(now, a, b);
        if (d < 1e-9 || d > length) return;
        move(a, b, (d - length) / d * stiff, wa, 1 - wa);
    }

    private void move(int a, int b, double f, double wa, double wb) {
        for (int e = 0; e < 3; e++) {
            double x = (now[b + e] - now[a + e]) * f;
            now[a + e] += x * wa;
            now[b + e] -= x * wb;
        }
    }

    private void normal(int i, double[] n) {
        int c = i % rig.columns, r = i / rig.columns;
        cross(now, at(Math.max(0, c - 1), r), at(Math.min(rig.columns - 1, c + 1), r), at(c, Math.max(0, r - 1)), at(c, Math.min(rig.rows - 1, r + 1)), n, 0);
    }

    static void cross(double[] p, int a, int b, int c, int d, double[] n, int o) {
        double ux = p[b] - p[a], uy = p[b + 1] - p[a + 1], uz = p[b + 2] - p[a + 2], vx = p[d] - p[c], vy = p[d + 1] - p[c + 1], vz = p[d + 2] - p[c + 2];
        n[o] = uy * vz - uz * vy;
        n[o + 1] = uz * vx - ux * vz;
        n[o + 2] = ux * vy - uy * vx;
        double l = Math.sqrt(n[o] * n[o] + n[o + 1] * n[o + 1] + n[o + 2] * n[o + 2]);
        if (l > 1e-12) for (int e = o; e < o + 3; e++) n[e] /= l;
    }

    int boneColumns() {
        return (rig.columns - 1) / rig.every + 1;
    }

    int boneRows() {
        return rig.boneRows.length;
    }

    /** How grid point (c, r) sits in the given points, as an axis frame: down, across and out, then the place. */
    private void frame(double[] p, int c, int r, double[] f) {
        int o = at(c, r), reach = rig.bundled ? rig.columns : 1, along = rig.bundled ? rig.columns / 2 : c;
        int above = at(along, Math.max(0, r - 1)), below = at(along, Math.min(rig.rows - 1, r + 1));
        int left = at(Math.max(0, c - reach), r), right = at(Math.min(rig.columns - 1, c + reach), r);
        for (int e = 0; e < 3; e++) {
            downward[e] = p[below + e] - p[above + e];
            across[e] = p[right + e] - p[left + e];
        }
        unit(downward);
        squareTo(downward, across);
        for (int e = 0; e < 3; e++) {
            f[e * 4] = downward[e];
            f[e * 4 + 1] = across[e];
            f[e * 4 + 3] = p[o + e];
        }
        f[2] = downward[1] * across[2] - downward[2] * across[1];
        f[6] = downward[2] * across[0] - downward[0] * across[2];
        f[10] = downward[0] * across[1] - downward[1] * across[0];
    }

    private static void unit(double[] v) {
        double l = Math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
        if (l > 1e-12) for (int e = 0; e < 3; e++) v[e] /= l;
    }

    /** Rest place to swung place in the body's own space, 12 numbers per bone. */
    void read(double[] root, float[] out) {
        for (int i = 0; i < home.length; i += 3) toBody(now, i, root, home, i);
        if (rig.bundled) untwist();
        for (int r = 0, o = 0; r < boneRows(); r++) {
            for (int k = 0; k < boneColumns(); k++, o += 12) {
                frame(rig.rest, k * rig.every, rig.boneRows[r], restFrame);
                frame(home, k * rig.every, rig.boneRows[r], homeFrame);
                between(restFrame, homeFrame, swung, o);
            }
        }
        for (int n = 0; n < FITS; n++) closer();
        for (int i = 0; i < out.length; i++) out[i] = (float) swung[i];
    }

    /** A tail is a rope: its sides keep their place round the middle and turn no further than it bends, however the three threads have wound round each other. */
    private void untwist() {
        int middle = rig.columns / 2;
        double[] flank = new double[3], off = new double[3];
        for (int e = 0; e < 3; e++) flank[e] = home[at(rig.columns - 1, 0) + e] - home[at(0, 0) + e];
        for (int r = 1; r < rig.rows; r++) {
            frame(rig.rest, middle, r, restFrame);
            int m = at(middle, r), above = at(middle, r - 1), below = at(middle, Math.min(rig.rows - 1, r + 1));
            for (int e = 0; e < 3; e++) downward[e] = home[below + e] - home[above + e];
            unit(downward);
            squareTo(downward, flank);
            for (int c = 0; c < rig.columns; c++) {
                if (c == middle) continue;
                int o = at(c, r);
                Arrays.fill(off, 0);
                for (int e = 0; e < 3; e++) for (int axis = 0; axis < 3; axis++) off[axis] += restFrame[e * 4 + axis] * (rig.rest[o + e] - rig.rest[m + e]);
                for (int e = 0; e < 3; e++) {
                    double out = downward[(e + 1) % 3] * flank[(e + 2) % 3] - downward[(e + 2) % 3] * flank[(e + 1) % 3];
                    home[o + e] = home[m + e] + off[0] * downward[e] + off[1] * flank[e] + off[2] * out;
                }
            }
        }
    }

    private static void squareTo(double[] along, double[] v) {
        double slant = along[0] * v[0] + along[1] * v[1] + along[2] * v[2];
        for (int e = 0; e < 3; e++) v[e] -= slant * along[e];
        unit(v);
    }

    private static void between(double[] a, double[] b, double[] out, int o) {
        for (int i = 0; i < 3; i++) {
            double t = b[i * 4 + 3];
            for (int j = 0; j < 3; j++) {
                double m = b[i * 4] * a[j * 4] + b[i * 4 + 1] * a[j * 4 + 1] + b[i * 4 + 2] * a[j * 4 + 2];
                out[o + i * 4 + j] = m;
                t -= m * a[j * 4 + 3];
            }
            out[o + i * 4 + 3] = t;
        }
    }

    /** Shifts the bones so that the mesh they carry also passes through the points between them. The hung row stays where the body holds it. */
    private void closer() {
        int wide = boneColumns();
        Arrays.fill(shift, 0);
        for (int i = 0; i < count; i++) {
            int c = i % rig.columns, r = i / rig.columns, bc = Math.min(c / rig.every, wide - 2), br = rig.boneRowAbove(r);
            double fc = (double) c / rig.every - bc, fr = rig.pastBoneRow(br, r);
            for (int e = 0; e < 3; e++) miss[e] = home[i * 3 + e];
            for (int k = 0; k < 4; k++) {
                double w = (k % 2 == 0 ? 1 - fc : fc) * (k < 2 ? 1 - fr : fr);
                int o = ((br + k / 2) * wide + bc + k % 2) * 12;
                for (int e = 0; e < 3; e++) miss[e] -= w * (swung[o + e * 4] * rig.rest[i * 3] + swung[o + e * 4 + 1] * rig.rest[i * 3 + 1] + swung[o + e * 4 + 2] * rig.rest[i * 3 + 2] + swung[o + e * 4 + 3]);
            }
            for (int k = 0; k < 4; k++) {
                double w = (k % 2 == 0 ? 1 - fc : fc) * (k < 2 ? 1 - fr : fr);
                int b = ((br + k / 2) * wide + bc + k % 2) * 4;
                for (int e = 0; e < 3; e++) shift[b + e] += w * miss[e];
                shift[b + 3] += w;
            }
        }
        for (int b = wide; b < shift.length / 4; b++) for (int e = 0; e < 3; e++) swung[b * 12 + e * 4 + 3] += shift[b * 4 + e] / shift[b * 4 + 3];
    }

    /** Where the swung bones carry what lies this far outside of a grid point. */
    private void carried(int i, double out, double[] place) {
        int c = i % rig.columns, r = i / rig.columns, wide = boneColumns(), bc = Math.min(c / rig.every, wide - 2), br = rig.boneRowAbove(r);
        double fc = (double) c / rig.every - bc, fr = rig.pastBoneRow(br, r), x = rig.rest[i * 3], y = rig.rest[i * 3 + 1], z = rig.rest[i * 3 + 2] + out;
        Arrays.fill(place, 0);
        for (int k = 0; k < 4; k++) {
            double w = (k % 2 == 0 ? 1 - fc : fc) * (k < 2 ? 1 - fr : fr);
            int o = ((br + k / 2) * wide + bc + k % 2) * 12;
            for (int e = 0; e < 3; e++) place[e] += w * (swung[o + e * 4] * x + swung[o + e * 4 + 1] * y + swung[o + e * 4 + 2] * z + swung[o + e * 4 + 3]);
        }
    }

    double[] points() {
        return now;
    }

    /** Draws the outside of the sheet as it hangs, as seen from the bind pose of the trunk. After read. */
    void drawOn(Drape drape, Trunk trunk, double[] ways) {
        double[] p = new double[count * 3], way = new double[12], outside = new double[3];
        for (int i = 0; i < count; i++) {
            carried(i, rig.outward[i], outside);
            p[i * 3 + 1] = rig.rest[i * 3 + 1];
            for (int k = 0; k < 2; k++) {
                trunk.blend(ways, p[i * 3 + 1], way);
                for (int e = 0; e < 3; e++) p[i * 3 + e] = way[e * 4] * outside[0] + way[e * 4 + 1] * outside[1] + way[e * 4 + 2] * outside[2] + way[e * 4 + 3];
            }
        }
        drape.draw(p, rig.columns);
    }
}
