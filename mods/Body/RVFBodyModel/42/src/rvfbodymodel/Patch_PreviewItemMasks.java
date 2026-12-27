package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.population.ClothingItem;

@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "addClothingItem")
public class Patch_PreviewItemMasks {
    @Patch.OnEnter
    public static void enter(@Patch.This AnimatedModel preview, @Patch.Argument(1) ClothingItem item) {
        Masks.enter(item, preview);
    }

    @Patch.OnExit(onThrowable = Throwable.class)
    public static void exit() {
        Masks.exit();
    }
}
