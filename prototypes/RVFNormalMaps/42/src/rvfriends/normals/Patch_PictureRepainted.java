package rvfriends.normals;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.textures.Texture;

@Patch(className = "zombie.core.textures.TextureCombiner", methodName = "combine")
public class Patch_PictureRepainted {
    @Patch.OnExit
    public static void exit(@Patch.Return Texture picture) {
        Hooks.pictureRepainted(picture);
    }
}
