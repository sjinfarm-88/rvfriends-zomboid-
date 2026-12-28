package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "applyBoneReParenting")
public class Patch_Grip {
    @Patch.OnExit
    public static void exit(@Patch.This AnimationPlayer skeleton) {
        Grip.pose(skeleton);
    }
}
