package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.visual.ItemVisual;

@Patch(className = "zombie.core.skinnedmodel.visual.ItemVisual", methodName = "getClothingItemCombinedMask")
public class Patch_LimbMask {
    @Patch.OnEnter
    public static void enter(@Patch.This ItemVisual item, @Patch.Argument(value = 0, readOnly = false) CharacterMask mask) {
        mask = Cuts.maskFor(item, mask);
    }
}
