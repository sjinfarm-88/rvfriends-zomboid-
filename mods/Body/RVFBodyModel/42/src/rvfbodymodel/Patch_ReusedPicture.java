package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.textures.Texture;

@Patch(className = "zombie.core.textures.TextureCombiner", methodName = "combine")
public class Patch_ReusedPicture {
    @Patch.OnExit
    public static void exit(@Patch.Return Texture made) {
        SmallerCopies.forget(made);
    }
}
