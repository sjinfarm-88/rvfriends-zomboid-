package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.ModelManager.ModelSlot;

@Patch(className = "zombie.core.skinnedmodel.population.PopTemplateManager", methodName = "populateCharacterModelSlot")
public class Patch_HeadFirst {
    @Patch.OnExit
    public static void exit(@Patch.Argument(1) ModelSlot slot) {
        HeadFirst.in(slot);
    }
}
