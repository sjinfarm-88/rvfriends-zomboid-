package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisuals;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstanceTextureCreator", methodName = "init")
public class Patch_SkinDressed {
    @Patch.OnExit
    public static void exit(@Patch.This Object creator, @Patch.AllArguments Object[] given) {
        if (given.length == 3 && given[0] instanceof HumanVisual look && given[1] instanceof ItemVisuals worn) SkinCuts.dressed(creator, look, worn);
    }
}
