package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "addMaskingModel")
public class Patch_HeldItem {
    @Patch.OnEnter
    public static void enter() {
        Masks.enterHeld();
    }

    @Patch.OnExit(onThrowable = Throwable.class)
    public static void exit() {
        Masks.exit();
    }
}
