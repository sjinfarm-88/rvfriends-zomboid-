package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.render.ModelDraws;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.SkinningData;

/** Viewpoint hides the head bones of the player whose eyes it uses; hair that swings has bones of its own, which have to go the same way. */
@Patch(className = "viewpoint.models.ModelCapture", methodName = "collapse")
public class Patch_SwingUnseen {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) ModelDraws draws, @Patch.Argument(1) int palette, @Patch.Argument(3) SkinningData mesh,
                            @Patch.Argument(4) AnimationPlayer skeleton) {
        SwingUnseen.hide(draws, palette, mesh, skeleton);
    }
}
