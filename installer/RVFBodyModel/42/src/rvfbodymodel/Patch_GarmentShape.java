package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.model.SkinningData;

@Patch(className = "zombie.core.skinnedmodel.model.jassimp.ProcessedAiScene", methodName = "applyToMesh")
public class Patch_GarmentShape {
    @Patch.OnEnter
    public static void enter(@Patch.This Object scene, @Patch.Argument(0) ModelMesh mesh, @Patch.Argument(3) SkinningData skinnedTo) {
        GarmentLoad.apply(scene, mesh, skinnedTo);
    }
}
