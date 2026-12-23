package rvfriends.heldfix;

import me.zed_0xff.zombie_buddy.Patch;

/** See Patch_SetPrimaryHand. */
@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "setSecondaryHandModelName")
public class Patch_SetSecondaryHand {
    @Patch.OnEnter
    public static void enter(@Patch.This Object self) {
        HeldItems.wantsHands(self);
    }
}
