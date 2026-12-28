package rvfriends.normals;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.render.PackData;

@Patch(className = "viewpoint.render.PackArt", methodName = "upload")
public class Patch_WallPicturePlaced {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) PackData picture, @Patch.Argument(1) int page, @Patch.Argument(2) Object corner) {
        Hooks.wallPicturePlaced(picture, page, corner);
    }
}
