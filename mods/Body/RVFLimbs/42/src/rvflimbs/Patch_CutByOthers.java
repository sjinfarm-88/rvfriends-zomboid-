package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.ItemVisual;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstanceTextureCreator", methodName = "addClothingItem")
public class Patch_CutByOthers {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) ModelInstance model, @Patch.Argument(1) ItemVisual piece, @Patch.Argument(2) ClothingItem clothing,
            @Patch.Argument(value = 3, readOnly = false) CharacterMask mask, @Patch.Argument(value = 4, readOnly = false) String folder) {
        Overlay cut = Overlay.next(model, piece, clothing, mask, folder);
        if (cut == null) return;
        mask = cut.mask;
        folder = cut.folder;
    }
}
