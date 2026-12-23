package rvfriends.normals;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.render.PackArt", methodName = "texture")
public class Patch_WallPageUsed {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) int page, @Patch.Return int texture) {
        Hooks.wallPageUsed(page, texture);
    }
}
