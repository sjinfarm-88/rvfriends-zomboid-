package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;

/** Forced by ZombieBuddy: it matches an array parameter only when the advice declares it as Object. */
@Patch(className = "viewpoint.render.CameraClear", methodName = "frame")
public class Patch_ClearFrame {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) boolean on, @Patch.Argument(1) boolean models, @Patch.Argument(3) Object eye,
            @Patch.Argument(4) float chestX, @Patch.Argument(5) float chestY, @Patch.Argument(6) float chestZ) {
        DrivingView.clearFrame(on, models, (float[]) eye, chestX, chestY, chestZ);
    }
}
