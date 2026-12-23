package rvfriends.normals;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.platform.Shaders", methodName = "read")
public class Patch_ShaderRead {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) String file, @Patch.Return(readOnly = false) String source) {
        source = Hooks.shaderSource(file, source);
    }
}
