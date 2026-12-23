package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.visual.HumanVisual;

@Patch(className = "zombie.core.skinnedmodel.visual.HumanVisual", methodName = "getModel")
public class Patch_VisualModel {
    @Patch.OnExit
    public static void exit(@Patch.This HumanVisual visual, @Patch.Return(readOnly = false) Model model) {
        model = Bodies.withEars(model, visual);
    }
}
