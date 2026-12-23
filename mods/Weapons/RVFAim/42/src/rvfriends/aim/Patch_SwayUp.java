package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.gunplay.Gunplay", methodName = "swayUp")
public class Patch_SwayUp {
    @Patch.OnExit
    public static void exit(@Patch.Return(readOnly = false) double tangent) {
        tangent = Aim.swayUp(tangent);
    }
}
