package rvfriends.tbfix;

import me.zed_0xff.zombie_buddy.Patch;

/**
 * Part 1 of the freeze fix. True Ballistics asks vtb.aiming.AdsSightBridge.ray(double[7]) for the line the
 * raised sights look along (origin x, y, u; direction x, y, u; zero). Recoil &amp; ADS can publish an origin about
 * 1e15 m away when its recoil springs run away on slow frames. The shot (AimProvider.solve) already ignores a
 * sight 1.5 m or more from the eye; the per-frame crosshair check (CrosshairOverride.frame) does not, and froze
 * the game. Here ray() itself reports "no sight" for such data, so every caller falls back to Viewpoint's ray.
 */
@Patch(className = "vtb.aiming.AdsSightBridge", methodName = "ray")
public class Patch_SightRay {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) Object out, @Patch.Return(readOnly = false) boolean sightsUp) {
        if (sightsUp && !Guard.plausibleSight(out)) sightsUp = false;
    }
}
