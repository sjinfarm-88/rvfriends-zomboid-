package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.SkinningData;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "getSkinTransforms")
public class Patch_Girth {
    @Patch.OnExit
    public static void exit(@Patch.This AnimationPlayer player, @Patch.Argument(0) SkinningData skinnedTo,
                            @Patch.Return Matrix4f[] out) {
        Girth.apply(player, skinnedTo, out);
    }
}
