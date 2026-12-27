package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.textures.TextureID;

@Patch(className = "zombie.core.textures.TextureID", methodName = "destroy")
public class Patch_GonePicture {
    @Patch.OnEnter
    public static void enter(@Patch.This TextureID picture) {
        SmallerCopies.gone(picture.getID());
    }
}
