package rvfriends.aim;

/** Finds the iron sights of a gun from its triangles alone. Lengths are the model's own, the barrel runs along y. */
final class GunShape {
    /** The points a sight line runs through, and which way is up. Says why instead when there is no sure answer. */
    static final class Sights {
        final double[] rear, front;
        final double up;
        final String kind, problem;

        private Sights(double[] rear, double[] front, double up, String kind, String problem) {
            this.rear = rear;
            this.front = front;
            this.up = up;
            this.kind = kind;
            this.problem = problem;
        }

        static Sights found(double[] rear, double[] front, double up, String kind) {
            return new Sights(rear, front, up, kind, null);
        }

        static Sights none(String problem) {
            return new Sights(null, null, 0, null, problem);
        }

        boolean usable() {
            return problem == null;
        }
    }

    private static final double SLICE = 0.001, FRONT_REACH = 0.012, FRONT_CELL = 0.0002;
    private static final int FRONT_ACROSS = 121, FRONT_DOWN = 150;
    private static final double WIDEST_POST = 0.0056;
    private static final double VIEW_CELL = 0.0005, VIEW_HALF = 0.06, VIEW_LOW = -0.06;
    private static final int VIEW_ACROSS = (int) Math.round(2 * VIEW_HALF / VIEW_CELL) + 1, VIEW_UP = 360;
    private static final double SMALLEST_HOLE = 0.0004, LARGEST_HOLE = 0.009;
    private static final double SHORTEST_LINE = 0.04;

    private final double[] at;
    private final int triangles;
    private final double muzzleX, muzzleY, muzzleZ, forward;
    private double up;
    private double lowY = Double.POSITIVE_INFINITY, highY = Double.NEGATIVE_INFINITY;

    /** @param corners nine numbers a triangle
     *  @param opticHeight z of the point an optic hangs from, or NaN */
    static Sights measure(float[] corners, double muzzleX, double muzzleY, double muzzleZ, double opticHeight) {
        if (corners.length < 90) return Sights.none("its model is empty");
        return new GunShape(corners, muzzleX, muzzleY, muzzleZ).find(opticHeight);
    }

    private GunShape(float[] corners, double muzzleX, double muzzleY, double muzzleZ) {
        triangles = corners.length / 9;
        at = new double[triangles * 9];
        double middle = 0;
        for (int i = 1; i < at.length; i += 3) middle += corners[i];
        middle /= triangles * 3;
        forward = muzzleY >= middle ? 1 : -1;
        this.muzzleX = muzzleX;
        this.muzzleY = muzzleY * forward;
        this.muzzleZ = muzzleZ;
        for (int i = 0; i < at.length; i += 3) {
            at[i] = corners[i];
            at[i + 1] = corners[i + 1] * forward;
            at[i + 2] = corners[i + 2];
            lowY = Math.min(lowY, at[i + 1]);
            highY = Math.max(highY, at[i + 1]);
        }
    }

    private Sights find(double opticHeight) {
        double low = Double.POSITIVE_INFINITY, high = Double.NEGATIVE_INFINITY;
        for (int i = 2; i < at.length; i += 3) {
            low = Math.min(low, at[i]);
            high = Math.max(high, at[i]);
        }
        double above = high - muzzleZ, below = muzzleZ - low;
        if (below > 1.4 * above) up = 1;
        else if (above > 1.4 * below) up = -1;
        else return Sights.none("neither side of the barrel is clearly the grip's");
        double optic = opticHeight - muzzleZ;
        if (Math.abs(optic) > 0.003 && optic * up < 0) return Sights.none("its grip and its optic mount are on the same side");
        if (muzzleY < lowY + 0.75 * (highY - lowY)) return Sights.none("its muzzle isn't at one end");
        if (up < 0) for (int i = 2; i < at.length; i += 3) at[i] = -at[i];
        double[] tip = frontTip();
        if (tip == null) return Sights.none("no narrow front sight stands on the middle line");
        return rear(tip);
    }

    private double[] frontTip() {
        double from = lowY + 0.45 * (muzzleY - lowY), to = muzzleY + 0.01;
        int slices = (int) Math.ceil((to - from) / SLICE) + 1;
        double[] tops = new double[slices];
        java.util.Arrays.fill(tops, Double.NEGATIVE_INFINITY);
        double[] cut = new double[4];
        for (int t = 0; t < triangles; t++) {
            if (!cutAcross(t, muzzleX + 0.00003, cut)) continue;
            double y0 = Math.min(cut[0], cut[2]), y1 = Math.max(cut[0], cut[2]);
            int first = Math.max(0, (int) Math.floor((y0 - from) / SLICE));
            int last = Math.min(slices - 1, (int) Math.floor((y1 - from) / SLICE));
            for (int s = first; s <= last; s++) {
                double y = Math.max(y0, Math.min(y1, from + (s + 0.5) * SLICE));
                double z = y1 - y0 < 1e-9 ? Math.max(cut[1], cut[3])
                    : cut[1] + (cut[3] - cut[1]) * (y - cut[0]) / (cut[2] - cut[0]);
                tops[s] = Math.max(tops[s], z);
            }
        }
        int highest = 0;
        for (int s = 1; s < slices; s++) if (tops[s] > tops[highest]) highest = s;
        if (tops[highest] == Double.NEGATIVE_INFINITY) return null;
        return postNear(from + (highest + 0.5) * SLICE, tops[highest]);
    }

    private double[] postNear(double y, double top) {
        boolean[] solid = new boolean[FRONT_ACROSS * FRONT_DOWN];
        double left = muzzleX - (FRONT_ACROSS / 2) * FRONT_CELL, floor = top - (FRONT_DOWN - 5) * FRONT_CELL;
        double[] slab = new double[27];
        for (int t = 0; t < triangles; t++) {
            int corners = between(t, y - FRONT_REACH, y + FRONT_REACH, slab);
            for (int c = 2; c < corners; c++) {
                fill(solid, null, FRONT_ACROSS, FRONT_DOWN, 0,
                    (slab[0] - left) / FRONT_CELL, (slab[2] - floor) / FRONT_CELL,
                    (slab[3 * c - 3] - left) / FRONT_CELL, (slab[3 * c - 1] - floor) / FRONT_CELL,
                    (slab[3 * c] - left) / FRONT_CELL, (slab[3 * c + 2] - floor) / FRONT_CELL);
            }
        }
        int middle = FRONT_ACROSS / 2;
        int row = FRONT_DOWN - 1;
        while (row >= 0 && !solid[row * FRONT_ACROSS + middle]) row--;
        int bottom = row;
        while (bottom >= 0 && solid[bottom * FRONT_ACROSS + middle]) bottom--;
        int beneath = bottom;
        while (beneath >= 0 && !solid[beneath * FRONT_ACROSS + middle]) beneath--;
        boolean hood = (row - bottom) * FRONT_CELL < 0.004 && bottom >= 0 && beneath > 0 && bottom - beneath >= 4;
        if (hood) row = beneath;
        if (row < 4) return null;
        int look = (row - 3) * FRONT_ACROSS;
        int a = middle, b = middle;
        while (a > 0 && solid[look + a - 1]) a--;
        while (b < FRONT_ACROSS - 1 && solid[look + b + 1]) b++;
        if (!solid[look + middle] || (b - a + 1) * FRONT_CELL > WIDEST_POST) return null;
        double height = floor + (row + 1) * FRONT_CELL;
        double x = left + (a + b + 1) * 0.5 * FRONT_CELL;
        return tipPoint(x, y, height);
    }

    private double[] tipPoint(double x, double near, double height) {
        double[] cut = new double[4];
        double best = Double.NaN, bestZ = height;
        for (int t = 0; t < triangles; t++) {
            if (!cutAcross(t, x + 0.00003, cut)) continue;
            for (int e = 0; e < 4; e += 2) {
                if (Math.abs(cut[e] - near) > FRONT_REACH || Math.abs(cut[e + 1] - height) > 2 * FRONT_CELL) continue;
                boolean higher = Double.isNaN(best) || cut[e + 1] > bestZ + 0.00005;
                if (higher || cut[e + 1] > bestZ - 0.00005 && cut[e] < best) {
                    best = cut[e];
                    bestZ = Math.max(cut[e + 1], higher ? cut[e + 1] : bestZ);
                }
            }
        }
        return Double.isNaN(best) ? null : new double[] {x, best, bestZ};
    }

    /** Looks back from the front sight's tip: what the rear sight leaves open there is where the eye can be. */
    private Sights rear(double[] tip) {
        boolean[] shut = new boolean[VIEW_ACROSS * VIEW_UP];
        float[] nearestEye = new float[VIEW_ACROSS * VIEW_UP];
        java.util.Arrays.fill(nearestEye, Float.POSITIVE_INFINITY);
        double end = tip[1] - Math.max(0.02, 0.05 * (highY - lowY));
        double[] slab = new double[27];
        for (int t = 0; t < triangles; t++) {
            int corners = between(t, Double.NEGATIVE_INFINITY, end, slab);
            for (int c = 0; c < corners; c++) {
                double away = tip[1] - slab[3 * c + 1];
                slab[3 * c] = ((slab[3 * c] - tip[0]) / away + VIEW_HALF) / VIEW_CELL + 0.5;
                slab[3 * c + 2] = ((slab[3 * c + 2] - tip[2]) / away - VIEW_LOW) / VIEW_CELL;
            }
            for (int c = 2; c < corners; c++) {
                double y = Math.min(slab[1], Math.min(slab[3 * c - 2], slab[3 * c + 1]));
                fill(shut, nearestEye, VIEW_ACROSS, VIEW_UP, y, slab[0], slab[2], slab[3 * c - 3], slab[3 * c - 1],
                    slab[3 * c], slab[3 * c + 2]);
            }
        }
        Sights hole = hole(shut, nearestEye, tip);
        return hole != null ? hole : notch(shut, nearestEye, tip);
    }

    private Sights hole(boolean[] shut, float[] nearestEye, double[] tip) {
        int middle = VIEW_ACROSS / 2;
        int row = VIEW_UP - 1;
        while (row >= 0 && !shut[row * VIEW_ACROSS + middle]) row--;
        while (row >= 0) {
            while (row >= 0 && shut[row * VIEW_ACROSS + middle]) row--;
            if (row <= 0) return null;
            Sights found = holeAt(row * VIEW_ACROSS + middle, shut, nearestEye, tip);
            if (found != null) return found;
            while (row >= 0 && !shut[row * VIEW_ACROSS + middle]) row--;
        }
        return null;
    }

    private Sights holeAt(int start, boolean[] shut, float[] nearestEye, double[] tip) {
        boolean[] seen = new boolean[shut.length];
        int[] queue = new int[shut.length];
        int filled = 1, done = 0;
        queue[0] = start;
        seen[start] = true;
        double sumX = 0, sumZ = 0, rim = 0;
        int minX = VIEW_ACROSS, maxX = 0, minZ = VIEW_UP, maxZ = 0, rims = 0;
        while (done < filled) {
            int cell = queue[done++], x = cell % VIEW_ACROSS, z = cell / VIEW_ACROSS;
            if (x == 0 || z == 0 || x == VIEW_ACROSS - 1 || z == VIEW_UP - 1) return null;
            sumX += x;
            sumZ += z;
            minX = Math.min(minX, x);
            maxX = Math.max(maxX, x);
            minZ = Math.min(minZ, z);
            maxZ = Math.max(maxZ, z);
            for (int d = 0; d < 4; d++) {
                int next = d == 0 ? cell - 1 : d == 1 ? cell + 1 : d == 2 ? cell - VIEW_ACROSS : cell + VIEW_ACROSS;
                if (shut[next]) {
                    rim += nearestEye[next];
                    rims++;
                } else if (!seen[next]) {
                    seen[next] = true;
                    queue[filled++] = next;
                }
            }
        }
        double away = tip[1] - rim / rims;
        double radius = Math.sqrt(filled / Math.PI) * VIEW_CELL * away;
        double x = (sumX / filled - VIEW_ACROSS / 2) * VIEW_CELL, z = (sumZ / filled + 0.5) * VIEW_CELL + VIEW_LOW;
        int wide = maxX - minX + 1, tall = maxZ - minZ + 1;
        boolean round = wide <= 1.7 * tall && tall <= 1.7 * wide;
        if (!round || radius < SMALLEST_HOLE || radius > LARGEST_HOLE || Math.abs(x * away) > 0.3 * radius) return null;
        return line(tip, away, x, z, "aperture");
    }

    private Sights notch(boolean[] shut, float[] nearestEye, double[] tip) {
        int[] tops = new int[VIEW_ACROSS];
        for (int x = 0; x < VIEW_ACROSS; x++) {
            int row = VIEW_UP - 1;
            while (row >= 0 && !shut[row * VIEW_ACROSS + x]) row--;
            tops[x] = row;
        }
        int middle = VIEW_ACROSS / 2, floor = tops[middle];
        if (floor < 0) return Sights.none("nothing stands behind its front sight");
        int left = middle, right = middle;
        while (left > 0 && tops[left] <= floor + 2) left--;
        while (right < VIEW_ACROSS - 1 && tops[right] <= floor + 2) right++;
        int width = right - left - 1;
        int leftTop = 0, rightTop = 0;
        for (int i = 0; i <= Math.max(3, width / 2); i++) {
            leftTop = Math.max(leftTop, tops[Math.max(0, left - i)]);
            rightTop = Math.max(rightTop, tops[Math.min(VIEW_ACROSS - 1, right + i)]);
        }
        int level = Math.min(leftTop, rightTop), depth = level - floor;
        if (depth < 0.25 * width || depth < 4) return Sights.none("its rear sight has no notch or hole to look through");
        if (Math.abs(leftTop - rightTop) > 0.35 * depth) return Sights.none("its rear sight's posts aren't level");
        if (Math.abs((left + right) * 0.5 - middle) > 0.3 * width) return Sights.none("its rear notch isn't in the middle");
        double y = 0;
        int counted = 0;
        for (int row = floor + 3; row <= level; row++) {
            for (int side = 0; side < 2; side++) {
                float eye = nearestEye[row * VIEW_ACROSS + (side == 0 ? left : right)];
                if (eye == Float.POSITIVE_INFINITY) continue;
                y += eye;
                counted++;
            }
        }
        if (counted == 0) return Sights.none("its rear sight's posts can't be placed");
        return line(tip, tip[1] - y / counted, ((left + right) * 0.5 - middle) * VIEW_CELL,
            (level + 1) * VIEW_CELL + VIEW_LOW, "notch");
    }

    private Sights line(double[] tip, double away, double slopeX, double slopeZ, String kind) {
        if (away < SHORTEST_LINE) return Sights.none("its sights are too close together");
        if (Math.abs(slopeZ) > 0.055 || Math.abs(slopeX) > 0.02) return Sights.none("its sights don't line up with its barrel");
        double[] rear = {tip[0] + slopeX * away, (tip[1] - away) * forward, (tip[2] + slopeZ * away) * up};
        return Sights.found(rear, new double[] {tip[0], tip[1] * forward, tip[2] * up}, up, kind);
    }

    /** Where triangle t crosses the plane x: two points as y, z, y, z. */
    private boolean cutAcross(int t, double x, double[] out) {
        int found = 0;
        for (int e = 0; e < 3 && found < 2; e++) {
            int a = t * 9 + e * 3, b = t * 9 + (e + 1) % 3 * 3;
            double ax = at[a] - x, bx = at[b] - x;
            if (ax < 0 == bx < 0) continue;
            double s = ax / (ax - bx);
            out[2 * found] = at[a + 1] + (at[b + 1] - at[a + 1]) * s;
            out[2 * found + 1] = at[a + 2] + (at[b + 2] - at[a + 2]) * s;
            found++;
        }
        return found == 2;
    }

    /** The part of triangle t with y between two planes, as a convex polygon. */
    private int between(int t, double from, double to, double[] out) {
        double[] other = new double[27];
        int count = 3;
        System.arraycopy(at, t * 9, out, 0, 9);
        for (int plane = 0; plane < 2; plane++) {
            double limit = plane == 0 ? from : to, side = plane == 0 ? 1 : -1;
            if (Double.isInfinite(limit)) continue;
            int kept = 0;
            for (int c = 0; c < count; c++) {
                int a = c * 3, b = (c + 1) % count * 3;
                double da = (out[a + 1] - limit) * side, db = (out[b + 1] - limit) * side;
                if (da >= 0) System.arraycopy(out, a, other, 3 * kept++, 3);
                if (da >= 0 == db >= 0) continue;
                double s = da / (da - db);
                for (int k = 0; k < 3; k++) other[3 * kept + k] = out[a + k] + (out[b + k] - out[a + k]) * s;
                kept++;
            }
            count = kept;
            System.arraycopy(other, 0, out, 0, count * 3);
        }
        return count;
    }

    private static void fill(boolean[] cells, float[] least, int across, int rows, double value,
            double ax, double az, double bx, double bz, double cx, double cz) {
        double low = Math.min(az, Math.min(bz, cz)), high = Math.max(az, Math.max(bz, cz));
        int first = Math.max(0, (int) Math.floor(low)), last = Math.min(rows - 1, (int) Math.floor(high));
        for (int row = first; row <= last; row++) {
            double z0 = Math.max(low, row), z1 = Math.min(high, row + 1);
            double left = Double.POSITIVE_INFINITY, right = Double.NEGATIVE_INFINITY;
            for (int e = 0; e < 3; e++) {
                double px = e == 0 ? ax : e == 1 ? bx : cx, pz = e == 0 ? az : e == 1 ? bz : cz;
                double qx = e == 0 ? bx : e == 1 ? cx : ax, qz = e == 0 ? bz : e == 1 ? cz : az;
                double s0 = 0, s1 = 1;
                if (pz == qz) {
                    if (pz < z0 || pz > z1) continue;
                } else {
                    double u = (z0 - pz) / (qz - pz), w = (z1 - pz) / (qz - pz);
                    s0 = Math.max(0, Math.min(u, w));
                    s1 = Math.min(1, Math.max(u, w));
                    if (s0 > s1) continue;
                }
                double x0 = px + (qx - px) * s0, x1 = px + (qx - px) * s1;
                left = Math.min(left, Math.min(x0, x1));
                right = Math.max(right, Math.max(x0, x1));
            }
            int a = Math.max(0, (int) Math.floor(left)), b = Math.min(across - 1, (int) Math.floor(right));
            for (int x = a; x <= b; x++) {
                int cell = row * across + x;
                cells[cell] = true;
                if (least != null && value < least[cell]) least[cell] = (float) value;
            }
        }
    }
}
