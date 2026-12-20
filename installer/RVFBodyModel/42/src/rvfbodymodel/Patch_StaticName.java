package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.ModelManager.ModelSlot;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "newStaticInstance")
public class Patch_StaticName {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) ModelSlot slot, @Patch.Argument(value = 1, readOnly = false) String meshName,
                             @Patch.Argument(3) String boneName) {
        if (slot == null || slot.model == null || slot.model.animPlayer == null) return;
        String body = Bodies.bodyOf(slot.model.animPlayer.getModel());
        if (body != null) meshName = Garments.tagStatic(meshName, body, boneName);
    }
}
