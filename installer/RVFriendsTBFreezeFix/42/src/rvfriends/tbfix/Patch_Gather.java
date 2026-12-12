package rvfriends.tbfix;

import me.zed_0xff.zombie_buddy.Patch;
import vtb.V3;

/**
 * Part 2 of the freeze fix: vtb.collision.ProjectileCollision.gather(V3 a, V3 b, IsoGameCharacter[], int, int)
 * can no longer loop forever, whoever calls it. See Guard.segment.
 */
@Patch(className = "vtb.collision.ProjectileCollision", methodName = "gather")
public class Patch_Gather {
    /** @return true to skip gather(): there is nobody to gather along this segment */
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.Argument(value = 0, readOnly = false) V3 a,
                                @Patch.Argument(value = 1, readOnly = false) V3 b,
                                @Patch.This Object collision) {
        int verdict = Guard.segment(a, b);
        if (verdict == Guard.OK) return false;
        if (verdict == Guard.SKIP) {
            Guard.clearCandidates(collision);
            return true;
        }
        a = Guard.clamp(a);
        b = Guard.clamp(b);
        return false;
    }
}
