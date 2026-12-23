package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.SkinningData;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "getSkinTransforms")
public class Patch_Swing {
    @Patch.OnExit
    public static void exit(@Patch.This AnimationPlayer skeleton, @Patch.Argument(0) SkinningData mesh, @Patch.Return Matrix4f[] bones) {
        Swinging.pose(skeleton, mesh, bones);
    }
}
