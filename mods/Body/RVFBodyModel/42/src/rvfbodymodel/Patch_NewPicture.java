package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.textures.TextureID;

@Patch(className = "zombie.core.textures.TextureID", methodName = "generateHwId")
public class Patch_NewPicture {
    @Patch.OnExit
    public static void exit(@Patch.This TextureID picture) {
        SmallerCopies.loaded(picture);
    }
}
