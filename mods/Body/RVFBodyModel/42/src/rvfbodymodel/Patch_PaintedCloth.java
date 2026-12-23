package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;
import zombie.core.textures.Texture;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstanceTextureCreator", methodName = "applyItemTexture")
public class Patch_PaintedCloth {
    @Patch.OnEnter
    public static void enter(@Patch.This ModelInstanceTextureCreator creator, @Patch.Argument(0) Object item, @Patch.Argument(value = 1, readOnly = false) Texture picture) {
        picture = PaintedCloth.cleaned(creator, item, GameSkin.leftOut(creator, item, picture));
    }
}
