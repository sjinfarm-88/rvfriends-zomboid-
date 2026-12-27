package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.gunplay.Gunplay", methodName = "reticle")
public class Patch_Ring {
    @Patch.OnExit
    public static void exit(@Patch.Return(readOnly = false) boolean hidden) {
        hidden = Aim.ringHidden(hidden);
    }
}
