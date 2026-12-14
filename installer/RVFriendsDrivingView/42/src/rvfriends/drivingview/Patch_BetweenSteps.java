package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.render.RenderClock", methodName = "place")
public class Patch_BetweenSteps {
    @Patch.OnExit
    public static void exit(@Patch.Return float shareOfStep) {
        DrivingView.betweenSteps(shareOfStep);
    }
}
