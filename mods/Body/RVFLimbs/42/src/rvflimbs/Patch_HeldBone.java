package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.ModelManager.ModelSlot;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "newStaticInstance")
public class Patch_HeldBone {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) ModelSlot slot, @Patch.Argument(value = 3, readOnly = false) String boneName) {
        if (slot != null) boneName = Held.bone(slot.model, boneName);
    }
}
