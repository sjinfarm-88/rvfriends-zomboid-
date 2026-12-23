package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.DeadBodyAtlas;

@Patch(className = "zombie.core.skinnedmodel.DeadBodyAtlas", methodName = "getBodyKey")
public class Patch_FallenPicture {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) DeadBodyAtlas.BodyParams dead, @Patch.Return(readOnly = false) String name) {
        name = Fallen.pictureName(name, dead.baseVisual);
    }
}
