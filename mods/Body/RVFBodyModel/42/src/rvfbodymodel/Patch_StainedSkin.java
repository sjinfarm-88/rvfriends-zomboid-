package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characterTextures.CharacterSmartTexture;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstanceTextureCreator", methodName = "createFullCharacterTexture")
public class Patch_StainedSkin {
    @Patch.OnEnter
    public static void enter(@Patch.This ModelInstanceTextureCreator creator) {
        Stains.beforeSkin(creator);
    }

    @Patch.OnExit
    public static void exit(@Patch.This ModelInstanceTextureCreator creator, @Patch.Return CharacterSmartTexture skin) {
        Stains.afterSkin(creator, skin);
    }
}
