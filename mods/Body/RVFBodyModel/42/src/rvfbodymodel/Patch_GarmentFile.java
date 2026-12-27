package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.skinnedmodel.model.FileTask_LoadMesh", methodName = "getRawFileName")
public class Patch_GarmentFile {
    @Patch.OnExit
    public static void exit(@Patch.Return(readOnly = false) String name) {
        name = Garments.fileName(name);
    }
}
