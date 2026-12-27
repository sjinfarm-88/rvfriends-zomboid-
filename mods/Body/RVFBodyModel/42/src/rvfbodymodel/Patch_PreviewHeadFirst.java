package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "populateCharacterModelSlot")
public class Patch_PreviewHeadFirst {
    @Patch.OnExit
    public static void exit(@Patch.This AnimatedModel preview) {
        HeadFirst.in(preview);
    }
}
