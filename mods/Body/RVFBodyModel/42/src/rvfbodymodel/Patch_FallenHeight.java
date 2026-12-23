package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.visual.BaseVisual;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "setModelData")
public class Patch_FallenHeight {
    @Patch.OnExit
    public static void exit(@Patch.This AnimatedModel model, @Patch.Argument(0) BaseVisual looks) {
        Fallen.stretch(model, looks);
    }
}
