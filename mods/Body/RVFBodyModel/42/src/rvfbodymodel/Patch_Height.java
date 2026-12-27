package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "updateModelTransformsInternal")
public class Patch_Height {
    @Patch.OnExit
    public static void exit(@Patch.This AnimationPlayer skeleton) {
        Heights.apply(skeleton);
        HeadLift.apply(skeleton);
    }
}
