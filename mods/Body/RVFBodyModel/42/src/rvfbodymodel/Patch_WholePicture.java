package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.textures.ImageData;
import zombie.core.textures.TextureID;

/** The game's option for texture size starts at 256 points. That is enough for its own bodies, but it leaves nothing of ours. */
@Patch(className = "zombie.core.textures.TextureID", methodName = "limitMaxSize")
public class Patch_WholePicture {
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.This TextureID picture) {
        return SmallerCopies.ours(picture);
    }

    @Patch.OnExit
    public static void exit(@Patch.Argument(0) ImageData whole, @Patch.Return(readOnly = false) ImageData limited) {
        if (limited == null) limited = whole;
    }
}
