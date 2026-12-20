package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "addStatic")
public class Patch_PreviewStatic {
    @Patch.OnEnter
    public static void enter(@Patch.This AnimatedModel self, @Patch.Argument(value = 0, readOnly = false) String meshName,
                             @Patch.Argument(2) String boneName) {
        meshName = Bodies.previewStatic(self, meshName, boneName);
    }
}
