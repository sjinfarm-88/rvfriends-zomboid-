package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.camera.AddonLayers", methodName = "fov")
public class Patch_Zoom {
    @Patch.OnExit
    public static void exit(@Patch.Return(readOnly = false) float radians) {
        radians = Aim.fieldOfView(radians);
    }
}
