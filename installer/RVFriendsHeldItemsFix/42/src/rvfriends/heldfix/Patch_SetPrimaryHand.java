package rvfriends.heldfix;

import me.zed_0xff.zombie_buddy.Patch;

/** Notes that a caller wants held items on this AnimatedModel (Viewpoint Interface's ModelMirror sets both hands on every copy). */
@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "setPrimaryHandModelName")
public class Patch_SetPrimaryHand {
    @Patch.OnEnter
    public static void enter(@Patch.This Object self) {
        HeldItems.wantsHands(self);
    }
}
