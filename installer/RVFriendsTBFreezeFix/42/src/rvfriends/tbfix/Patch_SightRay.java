package rvfriends.tbfix;

import me.zed_0xff.zombie_buddy.Patch;

// Recoil & ADS can publish a sight origin about 1e15 m away. The shot (AimProvider.solve) ignores a
// sight 1.5 m or more from the eye; the per-frame crosshair check did not, and froze. See Guard.
@Patch(className = "vtb.aiming.AdsSightBridge", methodName = "ray")
public class Patch_SightRay {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) Object out, @Patch.Return(readOnly = false) boolean sightsUp) {
        if (sightsUp && !Guard.plausibleSight(out)) sightsUp = false;
    }
}
