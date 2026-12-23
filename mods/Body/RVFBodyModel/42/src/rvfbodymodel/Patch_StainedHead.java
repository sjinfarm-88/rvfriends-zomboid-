package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstanceTextureCreator", methodName = "render")
public class Patch_StainedHead {
    @Patch.OnExit
    public static void exit(@Patch.This ModelInstanceTextureCreator creator) {
        Stains.afterAll(creator);
    }
}
