package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstanceTextureCreator", methodName = "init")
public class Patch_LimbWearer {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) Object looks) {
        Cuts.dressing(looks);
    }

    @Patch.OnExit(onThrowable = Throwable.class)
    public static void exit() {
        Cuts.dressing(null);
    }
}
