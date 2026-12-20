package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.platform.GlProgram;

@Patch(className = "viewpoint.render.CameraClear", methodName = "apply")
public class Patch_ClearApplied {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) GlProgram program) {
        DrivingView.clearApplied(program);
    }
}
