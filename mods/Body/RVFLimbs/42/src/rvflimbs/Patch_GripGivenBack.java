package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "updateMultiTrackBoneTransforms")
public class Patch_GripGivenBack {
    @Patch.OnEnter
    public static void enter(@Patch.This AnimationPlayer skeleton) {
        Grip.giveBack(skeleton);
    }
}
