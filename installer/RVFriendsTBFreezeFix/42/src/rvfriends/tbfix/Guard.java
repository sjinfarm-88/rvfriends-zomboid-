package rvfriends.tbfix;

import java.lang.reflect.Field;

import vtb.BallisticsUnits;
import vtb.V3;
import zombie.characters.IsoPlayer;
import zombie.iso.IsoChunkMap;

/**
 * The checks behind the two patches. Both are the fix from true-ballistics-1.4.8-freeze-fix.patch, moved out of
 * True Ballistics' jar so that a Steam update of True Ballistics no longer removes it.
 *
 * Everything here fails open: if a check cannot be made (a True Ballistics or game update changed something),
 * True Ballistics runs exactly as its author shipped it and one line is written to the log.
 */
public final class Guard {
    static final String TAG = "[RVFriendsTBFreezeFix] ";

    /** A raised sight is within arm's reach of the eye; AimProvider.solve applies the same limit to the shot. */
    static final double SIGHT_REACH = 1.5;
    /** Eye height above the feet, as in CrosshairOverride and AimProvider. */
    static final double EYE = 1.55, SNEAK_EYE = 1.15;
    /** Longest segment gather() is asked to walk, m: far beyond any loaded area. */
    static final double MAX_SEGMENT_M = 4096.0;

    public static final int OK = 0, SKIP = 1, CLAMP = 2;

    private static final long LOG_EVERY = 5_000_000_000L;
    private static long sightLogAt, gatherLogAt;
    private static long sightRejected, gatherSkipped, gatherClamped;
    private static boolean sightFailed, gatherFailed, clearFailed;
    private static Field candidateCount;

    /**
     * Part 1, vtb.aiming.AdsSightBridge.ray exit: false when the sight ray the ADS mod published cannot be a
     * raised sight (not finite, or 1.5 m or more from the player's eye). True Ballistics then uses Viewpoint's own
     * view ray, which is what it already does whenever ray() returns false.
     */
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

    /** Distance from the eye of a player standing at (px, py, level pz) to the sight origin (x, y, u metres). */
    static double sightDistance(double x, double y, double u, double px, double py, double pz, boolean sneaking) {
        double eyeU = BallisticsUnits.levelsToMeters(pz) + (sneaking ? SNEAK_EYE : EYE);
        return Math.hypot(Math.hypot(x - px, y - py), u - eyeU);
    }

    /**
     * Part 2, vtb.collision.ProjectileCollision.gather entry.
     *
     * gather() turns the segment's heights into levels with a double-to-int cast. A segment far above the map
     * saturates both at Integer.MAX_VALUE, "z <= zHi" is then true for every z, and the loop never ends; a very
     * long segment does the same to its sample counter. Outside the world's levels, or along a segment that is
     * not a finite line of 4096 m at most, there is nobody to gather.
     *
     * @return OK: run gather as it is. SKIP: nothing to gather. CLAMP: run it with the heights limited to the
     *         world's levels (see clamp).
     */
    public static int segment(V3 a, V3 b) {
        try {
            int zLo = BallisticsUnits.levelOf(Math.min(a.u, b.u));
            int zHi = BallisticsUnits.levelOf(Math.max(a.u, b.u));
            int verdict;
            if (zLo > IsoChunkMap.TOP_LEVEL || zHi < IsoChunkMap.BOTTOM_LEVEL) {
                verdict = SKIP;
            } else if (!(Math.hypot(b.x - a.x, b.y - a.y) <= MAX_SEGMENT_M)) {
                verdict = SKIP; // NaN, infinite or absurdly long: not a shot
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

    /**
     * A copy of p whose height lies inside the world's levels. gather() reads the height only to pick the
     * levels it looks through, so the middle of the lowest or highest level stands for anything beyond it.
     */
    public static V3 clamp(V3 p) {
        double lo = BallisticsUnits.levelsToMeters(IsoChunkMap.BOTTOM_LEVEL + 0.5);
        double hi = BallisticsUnits.levelsToMeters(IsoChunkMap.TOP_LEVEL + 0.5);
        // a NaN height stays as it is: gather() reads it as level 0, as the rebuilt jar did
        return new V3(p.x, p.y, p.u < lo ? lo : (p.u > hi ? hi : p.u));
    }

    /**
     * gather() starts by emptying its candidate list. When it is skipped, that still has to happen: the list is
     * normally empty already, but not after an error in the middle of an earlier sweep.
     */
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
