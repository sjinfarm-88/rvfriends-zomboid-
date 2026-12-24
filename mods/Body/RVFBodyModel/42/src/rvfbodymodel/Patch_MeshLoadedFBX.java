package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.skinnedmodel.model.FileTask_LoadMesh", methodName = "loadFBX")
public class Patch_MeshLoadedFBX {
    @Patch.OnExit
    public static void exit(@Patch.This Object task, @Patch.Return Object scene) {
        GarmentLoad.loaded(task, scene);
    }
}
