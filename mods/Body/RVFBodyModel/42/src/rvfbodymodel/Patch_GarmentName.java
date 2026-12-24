package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "newAdditionalModelInstance")
public class Patch_GarmentName {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(value = 0, readOnly = false) String meshName, @Patch.Argument(value = 1, readOnly = false) String texture,
                             @Patch.Argument(3) AnimationPlayer animPlayer) {
        texture = Bodies.picture(meshName, texture, animPlayer);
        meshName = Bodies.garment(meshName, animPlayer);
    }
}
