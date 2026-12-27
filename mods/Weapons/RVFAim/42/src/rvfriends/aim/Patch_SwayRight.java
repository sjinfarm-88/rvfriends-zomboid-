package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.gunplay.Gunplay", methodName = "swayRight")
public class Patch_SwayRight {
    @Patch.OnExit
    public static void exit(@Patch.Return(readOnly = false) double tangent) {
        tangent = Aim.swayRight(tangent);
    }
}
