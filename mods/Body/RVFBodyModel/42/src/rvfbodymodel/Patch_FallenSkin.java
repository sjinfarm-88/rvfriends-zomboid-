package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.visual.HumanVisual;

/** Viewpoint lays blood over a dead body's skin itself and leaves a separate head clean. Without its layers it asks the game's painter, which knows our heads. */
@Patch(className = "viewpoint.models.LookBuilder", methodName = "build")
public class Patch_FallenSkin {
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.Argument(1) HumanVisual looks) {
        return Bodies.bodyOf(looks.getModel()) != null;
    }
}
