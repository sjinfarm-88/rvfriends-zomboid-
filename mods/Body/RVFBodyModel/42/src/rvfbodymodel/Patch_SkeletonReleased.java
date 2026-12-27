package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;

@Patch(className = "zombie.characters.IsoGameCharacter", methodName = "releaseAnimationPlayer")
public class Patch_SkeletonReleased {
    @Patch.OnEnter
    public static void enter(@Patch.This IsoGameCharacter self) {
        SkeletonSwap.enter(self);
    }

    @Patch.OnExit(onThrowable = Throwable.class)
    public static void exit(@Patch.This IsoGameCharacter self) {
        SkeletonSwap.leave(self);
    }
}
