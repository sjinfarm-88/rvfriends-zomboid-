package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.skinnedmodel.model.FileTask_LoadMesh", methodName = "loadX")
public class Patch_MeshLoadedX {
    @Patch.OnExit
    public static void exit(@Patch.This Object task, @Patch.Return Object scene) {
        GarmentLoad.loaded(task, scene);
    }
}
