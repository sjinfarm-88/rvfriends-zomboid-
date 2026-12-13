package rvfriends.tbfix;

import java.lang.reflect.Field;

import vtb.BallisticsUnits;
import vtb.V3;
import zombie.characters.IsoPlayer;
import zombie.iso.IsoChunkMap;

// Both checks fail open: if one cannot be made, True Ballistics runs as shipped and one line is logged.
public final class Guard {
    static final String TAG = "[RVFriendsTBFreezeFix] ";

    static final double SIGHT_REACH = 1.5;
    static final double EYE = 1.55, SNEAK_EYE = 1.15;
    static final double MAX_SEGMENT_M = 4096.0;

    public static final int OK = 0, SKIP = 1, CLAMP = 2;

    private static final long LOG_EVERY = 5_000_000_000L;
    private static long sightLogAt, gatherLogAt;
    private static long sightRejected, gatherSkipped, gatherClamped;
    private static boolean sightFailed, gatherFailed, clearFailed;
    private static Field candidateCount;

    public static boolean plausibleSight(Object out) {
        try {
            if (!(out instanceof double[] s) || s.length < 6) return true;
            boolean finite = true;
            for (int i = 0; i < 6; i++) finite &= Double.isFinite(s[i]);
            double dist = Double.NaN;
            if (finite) {
                IsoPlayer p = IsoPlayer.players[0];
                if (p == null) return true;
                dist = sightDistance(s[0], s[1], s[2], p.getX(), p.getY(), p.getZ(), p.isSneaking());
                if (dist < SIGHT_REACH) return true;
            }
            sightRejected++;
            long now = System.nanoTime();
            if (sightLogAt == 0 || now - sightLogAt >= LOG_EVERY) {
                sightLogAt = now;
                System.out.println(TAG + "ignored an impossible ADS sight position ("
                    + (finite ? String.format("%.3g m from the eye", dist) : "not a finite number")
                    + "); True Ballistics uses the normal view instead. " + sightRejected + " so far.");
            }
            return false;
        } catch (Throwable t) {
            if (!sightFailed) {
                sightFailed = true;
                System.out.println(TAG + "sight check unavailable, True Ballistics runs unchanged: " + t);
            }
            return true;
        }
    }

    static double sightDistance(double x, double y, double u, double px, double py, double pz, boolean sneaking) {
        double eyeU = BallisticsUnits.levelsToMeters(pz) + (sneaking ? SNEAK_EYE : EYE);
        return Math.hypot(Math.hypot(x - px, y - py), u - eyeU);
    }

    // gather() casts heights to int levels and its sample count to int: far outside the map, or along a
    // very long segment, its loops never end. !(length <= max) is written that way to catch NaN too.
    public static int segment(V3 a, V3 b) {
        try {
            int zLo = BallisticsUnits.levelOf(Math.min(a.u, b.u));
            int zHi = BallisticsUnits.levelOf(Math.max(a.u, b.u));
            int verdict;
            if (zLo > IsoChunkMap.TOP_LEVEL || zHi < IsoChunkMap.BOTTOM_LEVEL) {
                verdict = SKIP;
            } else if (!(Math.hypot(b.x - a.x, b.y - a.y) <= MAX_SEGMENT_M)) {
                verdict = SKIP;
            } else if (zLo < IsoChunkMap.BOTTOM_LEVEL || zHi > IsoChunkMap.TOP_LEVEL) {
                verdict = CLAMP;
            } else {
                return OK;
            }
            if (verdict == SKIP) gatherSkipped++;
            else gatherClamped++;
            long now = System.nanoTime();
            if (gatherLogAt == 0 || now - gatherLogAt >= LOG_EVERY) {
                gatherLogAt = now;
                System.out.println(TAG + "kept True Ballistics from walking an impossible path (from " + a + " to " + b
                    + "). Skipped " + gatherSkipped + ", limited " + gatherClamped + " so far.");
            }
            return verdict;
        } catch (Throwable t) {
            if (!gatherFailed) {
                gatherFailed = true;
                System.out.println(TAG + "path check unavailable, True Ballistics runs unchanged: " + t);
            }
            return OK;
        }
    }

    public static V3 clamp(V3 p) {
        double lo = BallisticsUnits.levelsToMeters(IsoChunkMap.BOTTOM_LEVEL + 0.5);
        double hi = BallisticsUnits.levelsToMeters(IsoChunkMap.TOP_LEVEL + 0.5);
        // a NaN height stays as it is: gather() reads it as level 0
        return new V3(p.x, p.y, p.u < lo ? lo : (p.u > hi ? hi : p.u));
    }

    // gather() begins by emptying its candidate list; a skipped gather() must still do that
    public static void clearCandidates(Object collision) {
        if (clearFailed || collision == null) return;
        try {
            Field f = candidateCount;
            if (f == null) {
                f = collision.getClass().getDeclaredField("candidateCount");
                f.setAccessible(true);
                candidateCount = f;
            }
            f.setInt(collision, 0);
        } catch (Throwable t) {
            clearFailed = true;
            System.out.println(TAG + "could not empty the candidate list of a skipped sweep: " + t);
        }
    }

    private Guard() {}
}
