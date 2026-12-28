package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.core.Frame;

/** Forced by ZombieBuddy: it matches an array parameter only when the advice declares it as Object. */
@Patch(className = "viewpoint.input.ClaimedCamera", methodName = "view")
public class Patch_ClaimDrawn {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) Frame frame, @Patch.Argument(1) Object eye,
            @Patch.Argument(2) Object direction, @Patch.Return boolean claimed) {
        if (claimed) DrivingView.claimDrawn(frame, (float[]) eye, (float[]) direction);
    }
}
