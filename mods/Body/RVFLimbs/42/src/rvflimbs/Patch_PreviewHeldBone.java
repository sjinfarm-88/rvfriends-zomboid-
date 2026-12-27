package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "addStatic")
public class Patch_PreviewHeldBone {
    @Patch.OnEnter
    public static void enter(@Patch.This AnimatedModel self, @Patch.Argument(value = 2, readOnly = false) String boneName) {
        boneName = Held.bone(self.getModelInstance(), boneName);
    }
}
