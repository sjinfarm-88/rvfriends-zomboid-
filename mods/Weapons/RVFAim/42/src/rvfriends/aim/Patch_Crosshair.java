package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.core.View", methodName = "crosshairSnapshot")
public class Patch_Crosshair {
    @Patch.OnExit
    public static void exit() {
        Aim.crosshair();
    }
}
