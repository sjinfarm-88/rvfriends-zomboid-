package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.render.ModelDraws", methodName = "add")
public class Patch_DrawAdded {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(value = 7, readOnly = false) int flags) {
        flags = DrivingView.drawAdded(flags);
    }
}
