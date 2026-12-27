package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.visual.BaseVisual;
import zombie.iso.objects.IsoDeadBody;

@Patch(className = "zombie.iso.objects.IsoDeadBody", methodName = "getVisual")
public class Patch_FallenLooks {
    @Patch.OnExit
    public static void exit(@Patch.This IsoDeadBody dead, @Patch.Return BaseVisual looks) {
        Fallen.dress(dead, looks);
    }
}
