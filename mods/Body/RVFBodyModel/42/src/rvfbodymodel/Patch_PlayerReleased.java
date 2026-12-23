package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "onReleased")
public class Patch_PlayerReleased {
    @Patch.OnEnter
    public static void enter(@Patch.This AnimationPlayer skeleton) {
        Heights.forget(skeleton);
        Swinging.forget(skeleton);
    }
}
