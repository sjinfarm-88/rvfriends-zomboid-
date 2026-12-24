package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.population.ClothingItem;

@Patch(className = "zombie.core.skinnedmodel.population.PopTemplateManager", methodName = "addClothingItem")
public class Patch_ItemMasks {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) IsoGameCharacter wearer, @Patch.Argument(3) ClothingItem item) {
        Masks.enter(item, wearer);
    }

    @Patch.OnExit(onThrowable = Throwable.class)
    public static void exit() {
        Masks.exit();
    }
}
