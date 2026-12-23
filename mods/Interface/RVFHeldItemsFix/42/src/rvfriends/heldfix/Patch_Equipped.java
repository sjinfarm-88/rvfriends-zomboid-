package rvfriends.heldfix;

import me.zed_0xff.zombie_buddy.Patch;

// For the inventory character only: HeldItems draws the hands on entry, the method's own hand step is
// skipped for them, and its names are put back on exit. Belt, holster and back items stay with it.
@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "DoCharacterModelEquipped")
public class Patch_Equipped {
    @Patch.OnEnter
    public static void enter(@Patch.This Object self) {
        HeldItems.before(self);
    }

    @Patch.OnExit
    public static void exit(@Patch.This Object self) {
        HeldItems.after(self);
    }
}
