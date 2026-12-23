package rvfriends.tbfix;

import me.zed_0xff.zombie_buddy.Patch;
import vtb.V3;

// gather(V3 a, V3 b, IsoGameCharacter[], int, int) can no longer loop for ever; see Guard.segment.
@Patch(className = "vtb.collision.ProjectileCollision", methodName = "gather")
public class Patch_Gather {
    // true skips gather(): nobody to gather along this segment. A changed a or b reaches gather() only.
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
