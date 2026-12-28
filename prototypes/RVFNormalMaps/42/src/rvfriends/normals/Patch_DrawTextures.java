package rvfriends.normals;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.render.DrawSources", methodName = "find")
public class Patch_DrawTextures {
    @Patch.OnExit
    public static void exit(@Patch.This Object sources, @Patch.Argument(0) Object draws) {
        Hooks.texturesFound(sources, draws);
    }
}
