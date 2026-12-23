package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.visual.HumanVisual;

@Patch(className = "zombie.core.skinnedmodel.visual.HumanVisual", methodName = "getSkinTexture")
public class Patch_SkinPicture {
    @Patch.OnExit
    public static void exit(@Patch.This HumanVisual visual, @Patch.Return(readOnly = false) String skin) {
        skin = Bodies.skinFor(visual, skin);
    }
}
