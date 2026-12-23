package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "getAnimationPlayer")
public class Patch_PreviewPlayer {
    @Patch.OnExit
    public static void exit(@Patch.This AnimatedModel self, @Patch.Return AnimationPlayer skeleton) {
        Heights.follow(self, skeleton);
    }
}
