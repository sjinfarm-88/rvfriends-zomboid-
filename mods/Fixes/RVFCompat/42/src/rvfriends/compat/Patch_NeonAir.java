package rvfriends.compat;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.render.VolumePass", methodName = "air")
public class Patch_NeonAir {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(1) Object frame) {
        NeonLamps.beforeAir(frame);
    }

    @Patch.OnExit(onThrowable = Throwable.class)
    public static void exit(@Patch.Argument(1) Object frame) {
        NeonLamps.afterAir(frame);
    }
}
