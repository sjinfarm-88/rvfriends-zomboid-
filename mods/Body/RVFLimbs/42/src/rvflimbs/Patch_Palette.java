package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel.AnimatedModelInstanceRenderData;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel$AnimatedModelInstanceRenderData", methodName = "initMatrixPalette")
public class Patch_Palette {
    @Patch.OnExit
    public static void exit(@Patch.This AnimatedModelInstanceRenderData drawn) {
        Pairs.fold(drawn.modelInstance, drawn.matrixPalette);
    }
}
